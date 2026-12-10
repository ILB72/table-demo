-- Customer data stays in an RLS-protected table; never expose app roles in user metadata.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  phone text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_display_name_length check (char_length(display_name) <= 80),
  constraint profiles_phone_length check (char_length(phone) <= 24)
);

alter table public.profiles enable row level security;
revoke all on public.profiles from public, anon;
grant select, insert, update on public.profiles to authenticated;
drop policy if exists profiles_read_own on public.profiles;
create policy profiles_read_own on public.profiles
  for select to authenticated using ((select auth.uid()) = id);
drop policy if exists profiles_insert_own on public.profiles;
create policy profiles_insert_own on public.profiles
  for insert to authenticated with check ((select auth.uid()) = id);
drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update to authenticated using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

create or replace function public.create_profile_for_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles(id, display_name, phone)
  values (
    new.id,
    left(coalesce(new.raw_user_meta_data ->> 'display_name', ''), 80),
    left(coalesce(new.raw_user_meta_data ->> 'phone', ''), 24)
  )
  on conflict (id) do nothing;
  return new;
end
$$;

drop trigger if exists on_auth_user_profile_created on auth.users;
create trigger on_auth_user_profile_created
  after insert on auth.users
  for each row execute procedure public.create_profile_for_new_auth_user();

insert into public.profiles(id, display_name, phone)
select id,
       left(coalesce(raw_user_meta_data ->> 'display_name', raw_user_meta_data ->> 'full_name', ''), 80),
       left(coalesce(raw_user_meta_data ->> 'phone', ''), 24)
from auth.users
on conflict (id) do nothing;

-- Reservations are a future date/time request and are independent of the walk-in queue.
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
    raise exception '예약 인원, 날짜, 시간을 확인해 주세요';
  end if;
  if exists(select 1 from auth.users where id = u and is_anonymous) then
    raise exception '예약 요청은 로그인 후 이용할 수 있습니다';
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
    raise exception '매장에서 설정한 예약 가능 시간 중에서 선택해 주세요';
  end if;
  if exists(select 1 from public.visit_requests
            where store_id = p_store and owner_id = u and status = 'pending') then
    raise exception '이 매장에서 답변을 기다리는 예약 요청이 있습니다';
  end if;

  insert into public.visit_requests(
    request_id, store_id, owner_id, people, requested_date, requested_time
  ) values (p_request, p_store, u, p_people, p_visit_date, p_visit_time)
  returning * into v;

  return jsonb_build_object('id', v.id, 'status', v.status);
end
$$;

create or replace function public.reservation_request(
  p_store integer,
  p_people integer,
  p_request uuid,
  p_visit_date date,
  p_visit_time time without time zone
) returns jsonb language sql security invoker set search_path = '' as $$
  select public.visit_request(p_store, p_people, p_request, p_visit_date, p_visit_time);
$$;

create or replace function public.visit_manager_list(p_store integer)
returns jsonb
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
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'id', v.id,
      'people', v.people,
      'status', v.status,
      'visit_date', v.requested_date::text,
      'visit_time', to_char(v.requested_time, 'HH24:MI'),
      'customer_name', coalesce(p.display_name, ''),
      'customer_phone', coalesce(p.phone, ''),
      'created_at', v.created_at
    ) order by v.requested_date, v.requested_time, v.created_at), '[]'::jsonb)
    from public.visit_requests v
    left join public.profiles p on p.id = v.owner_id
    where v.store_id = p_store and v.status = 'pending'
  );
end
$$;

create or replace function public.visit_cancel(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.visit_requests
  set status = 'cancelled', updated_at = now()
  where id = p_id
    and owner_id = auth.uid()
    and status in ('pending', 'accepted');
  if not found then raise exception '취소할 수 없는 예약입니다'; end if;
end
$$;

create or replace function public.reservation_mine()
returns jsonb language sql security invoker set search_path = '' as $$
  select public.visit_mine();
$$;

create or replace function public.reservation_cancel(p_id uuid)
returns void language sql security invoker set search_path = '' as $$
  select public.visit_cancel(p_id);
$$;

create or replace function public.reservation_manager_list(p_store integer)
returns jsonb language sql security invoker set search_path = '' as $$
  select public.visit_manager_list(p_store);
$$;

create or replace function public.reservation_manager_action(
  p_store integer, p_id uuid, p_action text
) returns void language sql security invoker set search_path = '' as $$
  select public.visit_manager_action(p_store, p_id, p_action);
$$;

revoke execute on function public.create_profile_for_new_auth_user() from public, anon, authenticated;
revoke execute on function public.reservation_request(integer, integer, uuid, date, time without time zone),
  public.reservation_mine(), public.reservation_cancel(uuid),
  public.reservation_manager_list(integer), public.reservation_manager_action(integer, uuid, text)
  from public, anon, authenticated;
grant execute on function public.reservation_request(integer, integer, uuid, date, time without time zone),
  public.reservation_mine(), public.reservation_cancel(uuid)
  to authenticated;
grant execute on function public.reservation_manager_list(integer),
  public.reservation_manager_action(integer, uuid, text)
  to authenticated;

notify pgrst, 'reload schema';
