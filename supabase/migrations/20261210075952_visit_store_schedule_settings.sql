-- Let each restaurant manage its own visit-request hours and interval.
alter table public.wait_stores
  add column visit_open_time time without time zone not null default time '11:30',
  add column visit_close_time time without time zone not null default time '21:30',
  add column visit_slot_minutes integer not null default 30,
  add constraint wait_stores_visit_hours_valid
    check (visit_open_time < visit_close_time),
  add constraint wait_stores_visit_slot_valid
    check (visit_slot_minutes in (15, 30, 60));

create or replace function public.wait_store_summary(p_store integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare result jsonb;
begin
  select jsonb_build_object(
    'id', s.id,
    'name', s.name,
    'accepting', s.accepting,
    'remote_open', s.remote_open,
    'waiting_count', (select count(*) from public.wait_tickets t
                     where t.store_id = s.id and t.status = 'waiting'),
    'avg_party_minutes', s.avg_party_minutes,
    'visit_open_time', to_char(s.visit_open_time, 'HH24:MI'),
    'visit_close_time', to_char(s.visit_close_time, 'HH24:MI'),
    'visit_slot_minutes', s.visit_slot_minutes
  ) into result
  from public.wait_stores s
  where s.id = p_store;

  if result is null then raise exception '매장을 찾을 수 없습니다'; end if;
  return result;
end
$$;

create or replace function public.wait_manager_stores()
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', s.id,
    'name', s.name,
    'accepting', s.accepting,
    'remote_open', s.remote_open,
    'visit_open_time', to_char(s.visit_open_time, 'HH24:MI'),
    'visit_close_time', to_char(s.visit_close_time, 'HH24:MI'),
    'visit_slot_minutes', s.visit_slot_minutes
  ) order by s.id), '[]'::jsonb)
  from public.wait_stores s
  join public.wait_managers m on m.store_id = s.id
  where m.user_id = auth.uid();
$$;

create function public.visit_manager_schedule(
  p_store integer,
  p_open_time time without time zone,
  p_close_time time without time zone,
  p_slot_minutes integer
) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null
     or not exists(select 1 from public.wait_managers
                   where store_id = p_store and user_id = auth.uid()) then
    raise exception '매장 관리자 권한이 없습니다';
  end if;
  if p_open_time is null or p_close_time is null
     or p_open_time >= p_close_time
     or p_slot_minutes is null or p_slot_minutes not in (15, 30, 60)
     or p_close_time - p_open_time < make_interval(mins => p_slot_minutes) then
    raise exception '방문 신청 시간 범위를 확인해 주세요';
  end if;

  update public.wait_stores
  set visit_open_time = p_open_time,
      visit_close_time = p_close_time,
      visit_slot_minutes = p_slot_minutes
  where id = p_store;
end
$$;

create or replace function public.visit_request(
  p_store integer,
  p_people integer,
  p_request uuid,
  p_visit_date date,
  p_visit_time time without time zone
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := auth.uid();
  s public.wait_stores%rowtype;
  v public.visit_requests%rowtype;
  seoul_now timestamp := now() at time zone 'Asia/Seoul';
begin
  if u is null or p_people is null or p_people not between 1 and 8
     or p_request is null or p_visit_date is null or p_visit_time is null then
    raise exception '방문 인원, 날짜, 시간을 확인해 주세요';
  end if;

  select * into s from public.wait_stores where id = p_store for update;
  if not found then raise exception '매장을 찾을 수 없습니다'; end if;

  select * into v from public.visit_requests
  where owner_id = u and request_id = p_request;
  if found then
    if v.store_id is distinct from p_store
       or v.people is distinct from p_people
       or v.requested_date is distinct from p_visit_date
       or v.requested_time is distinct from p_visit_time then
      raise exception '이미 사용한 요청입니다';
    end if;
    return jsonb_build_object('id', v.id, 'status', v.status);
  end if;

  if p_visit_date < seoul_now::date
     or p_visit_date > seoul_now::date + 90
     or p_visit_time < s.visit_open_time
     or p_visit_time >= s.visit_close_time
     or mod(extract(epoch from (p_visit_time - s.visit_open_time))::integer,
            s.visit_slot_minutes * 60) <> 0
     or (p_visit_date = seoul_now::date and p_visit_time <= seoul_now::time) then
    raise exception '매장에서 설정한 방문 가능 시간 중에서 선택해 주세요';
  end if;

  if not s.accepting or s.remote_open
     or exists(select 1 from public.wait_tickets
               where store_id = p_store and status = 'waiting') then
    raise exception '현재 방문 신청을 받을 수 없습니다. 매장 상태를 다시 확인해 주세요';
  end if;
  if exists(select 1 from public.visit_requests
            where store_id = p_store and owner_id = u and status = 'pending') then
    raise exception '이미 답변을 기다리는 방문 신청이 있습니다';
  end if;

  insert into public.visit_requests(
    request_id, store_id, owner_id, people, requested_date, requested_time
  ) values (p_request, p_store, u, p_people, p_visit_date, p_visit_time)
  returning * into v;

  return jsonb_build_object('id', v.id, 'status', v.status);
end
$$;

create or replace function public.visit_manager_action(
  p_store integer,
  p_id uuid,
  p_action text
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  seoul_now timestamp := now() at time zone 'Asia/Seoul';
  s public.wait_stores%rowtype;
  v public.visit_requests%rowtype;
begin
  if auth.uid() is null
     or not exists(select 1 from public.wait_managers
                   where user_id = auth.uid() and store_id = p_store) then
    raise exception '매장 관리자 권한이 없습니다';
  end if;
  if p_action is null or p_action not in ('accept', 'decline') then
    raise exception '잘못된 요청입니다';
  end if;

  select * into s from public.wait_stores where id = p_store for update;
  select * into v from public.visit_requests
    where id = p_id and store_id = p_store and status = 'pending'
    for update;
  if not found then raise exception '이미 처리된 방문 신청입니다'; end if;

  if p_action = 'accept'
     and (v.requested_date is null or v.requested_time is null
          or v.requested_date < seoul_now::date
          or (v.requested_date = seoul_now::date
              and v.requested_time <= seoul_now::time)
          or v.requested_time < s.visit_open_time
          or v.requested_time >= s.visit_close_time
          or mod(extract(epoch from (v.requested_time - s.visit_open_time))::integer,
                 s.visit_slot_minutes * 60) <> 0) then
    raise exception '방문 요청이 현재 매장 설정과 맞지 않거나 이미 지났습니다';
  end if;

  update public.visit_requests
  set status = case when p_action = 'accept' then 'accepted' else 'declined' end,
      updated_at = now()
  where id = p_id and store_id = p_store and status = 'pending';
end
$$;

revoke execute on function public.visit_manager_schedule(integer, time without time zone, time without time zone, integer)
  from public, anon, authenticated;
grant execute on function public.visit_manager_schedule(integer, time without time zone, time without time zone, integer)
  to authenticated;

notify pgrst, 'reload schema';
