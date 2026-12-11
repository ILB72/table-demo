-- Customers can watch a date; managers announce confirmed openings manually.
create table public.reservation_watches (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  store_id integer not null references public.wait_stores(id) on delete cascade,
  visit_date date not null,
  people integer not null check (people between 1 and 8),
  active boolean not null default true,
  created_at timestamptz not null default now()
);
create unique index reservation_watch_one_active
  on public.reservation_watches(owner_id, store_id, visit_date) where active;
create index reservation_watch_match
  on public.reservation_watches(store_id, visit_date, people) where active;

create table public.reservation_openings (
  id uuid primary key default gen_random_uuid(),
  store_id integer not null references public.wait_stores(id) on delete cascade,
  visit_date date not null,
  visit_time time without time zone not null,
  seats integer not null check (seats between 1 and 8),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  unique(store_id, visit_date, visit_time, seats)
);

create table public.reservation_alerts (
  id uuid primary key default gen_random_uuid(),
  opening_id uuid not null references public.reservation_openings(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  unique(owner_id, opening_id)
);
create index reservation_alerts_owner_created
  on public.reservation_alerts(owner_id, created_at desc);

alter table public.reservation_watches enable row level security;
alter table public.reservation_openings enable row level security;
alter table public.reservation_alerts enable row level security;
revoke all on public.reservation_watches, public.reservation_openings,
  public.reservation_alerts from public, anon, authenticated;

create function public.reservation_watch(
  p_store integer, p_date date, p_people integer
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := auth.uid();
  w public.reservation_watches%rowtype;
  seoul_today date := (now() at time zone 'Asia/Seoul')::date;
begin
  if u is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    raise exception '로그인 후 빈자리 알림을 신청해 주세요';
  end if;
  if p_store is null or p_date is null or p_people is null
     or p_people not between 1 and 8
     or p_date < seoul_today or p_date > seoul_today + 90 then
    raise exception '날짜와 인원을 확인해 주세요';
  end if;
  if not exists(select 1 from public.wait_stores where id = p_store) then
    raise exception '매장을 찾을 수 없습니다';
  end if;

  select * into w from public.reservation_watches
  where owner_id = u and store_id = p_store and visit_date = p_date and active;
  if found then
    if w.people <> p_people then raise exception '이미 이 날짜의 알림을 신청했습니다'; end if;
    return jsonb_build_object('id', w.id, 'active', true);
  end if;

  insert into public.reservation_watches(owner_id, store_id, visit_date, people)
  values (u, p_store, p_date, p_people)
  returning * into w;
  return jsonb_build_object('id', w.id, 'active', true);
exception when unique_violation then
  raise exception '이미 이 날짜의 알림을 신청했습니다';
end
$$;

create function public.reservation_watch_mine()
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', w.id,
    'store_id', w.store_id,
    'store_name', s.name,
    'visit_date', w.visit_date::text,
    'people', w.people,
    'created_at', w.created_at
  ) order by w.visit_date, w.created_at), '[]'::jsonb)
  from public.reservation_watches w
  join public.wait_stores s on s.id = w.store_id
  where w.owner_id = auth.uid() and w.active;
$$;

create function public.reservation_watch_cancel(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.reservation_watches
  set active = false
  where id = p_id and owner_id = auth.uid() and active;
  if not found then raise exception '취소할 알림 신청을 찾을 수 없습니다'; end if;
end
$$;

create function public.reservation_alerts_mine()
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', a.id,
    'store_id', o.store_id,
    'store_name', s.name,
    'visit_date', o.visit_date::text,
    'visit_time', to_char(o.visit_time, 'HH24:MI'),
    'seats', o.seats,
    'created_at', a.created_at,
    'read', a.read_at is not null
  ) order by a.created_at desc), '[]'::jsonb)
  from public.reservation_alerts a
  join public.reservation_openings o on o.id = a.opening_id
  join public.wait_stores s on s.id = o.store_id
  where a.owner_id = auth.uid();
$$;

create function public.reservation_alert_mark_read(p_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.reservation_alerts
  set read_at = coalesce(read_at, now())
  where id = p_id and owner_id = auth.uid();
$$;

create function public.reservation_announce_opening(
  p_store integer, p_date date, p_time time without time zone, p_seats integer
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := auth.uid();
  s public.wait_stores%rowtype;
  v_opening_id uuid;
  notified integer := 0;
  seoul_now timestamp := now() at time zone 'Asia/Seoul';
begin
  if u is null or not exists(select 1 from public.wait_managers
                             where store_id = p_store and user_id = u) then
    raise exception '매장 관리자 권한이 없습니다';
  end if;
  select * into s from public.wait_stores where id = p_store for update;
  if not found then raise exception '매장을 찾을 수 없습니다'; end if;
  if p_date is null or p_time is null or p_seats is null
     or p_seats not between 1 and 8
     or p_date < seoul_now::date or p_date > seoul_now::date + 90
     or p_time < s.visit_open_time or p_time >= s.visit_close_time
     or mod(extract(epoch from (p_time - s.visit_open_time))::integer,
            s.visit_slot_minutes * 60) <> 0
     or (p_date = seoul_now::date and p_time <= seoul_now::time) then
    raise exception '매장 운영 시간 안에서 날짜·시간·좌석 수를 선택해 주세요';
  end if;

  insert into public.reservation_openings(store_id, visit_date, visit_time, seats, created_by)
  values (p_store, p_date, p_time, p_seats, u)
  on conflict (store_id, visit_date, visit_time, seats)
  do update set created_at = now()
  returning id into v_opening_id;

  insert into public.reservation_alerts(opening_id, owner_id)
  select v_opening_id, w.owner_id
  from public.reservation_watches w
  where w.store_id = p_store and w.visit_date = p_date
    and w.people <= p_seats and w.active
  on conflict (owner_id, opening_id) do nothing;
  get diagnostics notified = row_count;

  update public.reservation_watches w
  set active = false
  where w.store_id = p_store and w.visit_date = p_date
    and w.people <= p_seats and w.active
    and exists(select 1 from public.reservation_alerts a
               where a.opening_id = v_opening_id and a.owner_id = w.owner_id);

  return jsonb_build_object('opening_id', v_opening_id, 'notified_count', notified);
end
$$;

revoke execute on function public.reservation_watch(integer, date, integer),
  public.reservation_watch_mine(), public.reservation_watch_cancel(uuid),
  public.reservation_alerts_mine(), public.reservation_alert_mark_read(uuid),
  public.reservation_announce_opening(integer, date, time without time zone, integer)
  from public, anon, authenticated;
grant execute on function public.reservation_watch(integer, date, integer),
  public.reservation_watch_mine(), public.reservation_watch_cancel(uuid),
  public.reservation_alerts_mine(), public.reservation_alert_mark_read(uuid),
  public.reservation_announce_opening(integer, date, time without time zone, integer)
  to authenticated;

notify pgrst, 'reload schema';
