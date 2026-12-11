-- Customer-facing visit details managed by each restaurant.
alter table public.wait_stores
  add column visit_address text not null default '',
  add column transit_guide text not null default '',
  add column parking_guide text not null default '',
  add column seating_guide text not null default '',
  add column reservation_policy text not null default '예약 요청은 매장 확인 후 확정됩니다.',
  add column info_updated_at timestamptz;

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
    'visit_slot_minutes', s.visit_slot_minutes,
    'visit_address', s.visit_address,
    'transit_guide', s.transit_guide,
    'parking_guide', s.parking_guide,
    'seating_guide', s.seating_guide,
    'reservation_policy', s.reservation_policy,
    'info_updated_at', s.info_updated_at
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
    'visit_slot_minutes', s.visit_slot_minutes,
    'visit_address', s.visit_address,
    'transit_guide', s.transit_guide,
    'parking_guide', s.parking_guide,
    'seating_guide', s.seating_guide,
    'reservation_policy', s.reservation_policy
  ) order by s.id), '[]'::jsonb)
  from public.wait_stores s
  join public.wait_managers m on m.store_id = s.id
  where m.user_id = auth.uid();
$$;

create function public.wait_manager_update_visit_info(
  p_store integer,
  p_address text,
  p_transit text,
  p_parking text,
  p_seating text,
  p_policy text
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
  if p_address is null or char_length(p_address) > 200
     or p_transit is null or char_length(p_transit) > 500
     or p_parking is null or char_length(p_parking) > 500
     or p_seating is null or char_length(p_seating) > 500
     or p_policy is null or char_length(p_policy) > 1000 then
    raise exception '매장 안내 입력값을 확인해 주세요';
  end if;

  update public.wait_stores
  set visit_address = btrim(p_address),
      transit_guide = btrim(p_transit),
      parking_guide = btrim(p_parking),
      seating_guide = btrim(p_seating),
      reservation_policy = btrim(p_policy),
      info_updated_at = now()
  where id = p_store;
end
$$;

revoke execute on function public.wait_manager_update_visit_info(integer, text, text, text, text, text)
  from public, anon, authenticated;
grant execute on function public.wait_manager_update_visit_info(integer, text, text, text, text, text)
  to authenticated;

notify pgrst, 'reload schema';
