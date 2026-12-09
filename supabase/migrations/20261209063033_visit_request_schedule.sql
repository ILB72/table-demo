-- Capture the requested local visit slot. Manager acceptance confirms this slot.
alter table public.visit_requests
  add column requested_date date,
  add column requested_time time without time zone;

create index visit_pending_schedule
  on public.visit_requests(store_id, requested_date, requested_time)
  where status = 'pending';

drop function if exists public.visit_request(integer, integer, uuid);

create function public.visit_request(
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
  if u is null
     or p_people is null or p_people not between 1 and 8
     or p_request is null
     or p_visit_date is null or p_visit_time is null then
    raise exception '방문 인원, 날짜, 시간을 확인해 주세요';
  end if;

  if p_visit_date < seoul_now::date
     or p_visit_date > seoul_now::date + 90
     or p_visit_time < time '11:30'
     or p_visit_time > time '21:00'
     or extract(minute from p_visit_time)::integer not in (0, 30)
     or (p_visit_date = seoul_now::date and p_visit_time <= seoul_now::time) then
    raise exception '방문 희망 날짜와 시간을 다시 선택해 주세요';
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
  ) values (
    p_request, p_store, u, p_people, p_visit_date, p_visit_time
  ) returning * into v;

  return jsonb_build_object('id', v.id, 'status', v.status);
end
$$;

create or replace function public.visit_mine()
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select coalesce(
    jsonb_agg(jsonb_build_object(
      'id', v.id,
      'store_name', s.name,
      'people', v.people,
      'status', v.status,
      'visit_date', v.requested_date::text,
      'visit_time', to_char(v.requested_time, 'HH24:MI'),
      'created_at', v.created_at
    ) order by v.created_at desc),
    '[]'::jsonb
  )
  from public.visit_requests v
  join public.wait_stores s on s.id = v.store_id
  where v.owner_id = auth.uid();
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
                   where user_id = auth.uid() and store_id = p_store) then
    raise exception '매장 관리자 권한이 없습니다';
  end if;

  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'id', id,
      'people', people,
      'status', status,
      'visit_date', requested_date::text,
      'visit_time', to_char(requested_time, 'HH24:MI'),
      'created_at', created_at
    ) order by requested_date, requested_time, created_at), '[]'::jsonb)
    from public.visit_requests
    where store_id = p_store and status = 'pending'
  );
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

  select * into v from public.visit_requests
    where id = p_id and store_id = p_store and status = 'pending'
    for update;
  if not found then raise exception '이미 처리된 방문 신청입니다'; end if;

  if p_action = 'accept'
     and (v.requested_date is null or v.requested_time is null
          or v.requested_date < seoul_now::date
          or (v.requested_date = seoul_now::date
              and v.requested_time <= seoul_now::time)) then
    raise exception '방문 희망 일정이 없거나 이미 지났습니다. 새 신청이 필요합니다';
  end if;

  update public.visit_requests
    set status = case when p_action = 'accept' then 'accepted' else 'declined' end,
        updated_at = now()
    where id = p_id and store_id = p_store and status = 'pending';
end
$$;

revoke execute on function public.visit_request(integer, integer, uuid, date, time without time zone)
  from public, anon, authenticated;
grant execute on function public.visit_request(integer, integer, uuid, date, time without time zone)
  to authenticated;
