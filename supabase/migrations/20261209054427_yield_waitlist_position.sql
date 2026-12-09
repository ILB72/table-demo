-- Fairly yield exactly one active queue place to the immediately following party.
-- Every queue mutation takes the store row lock before reading the next position.
alter table public.wait_stores
  add column if not exists avg_party_minutes integer not null default 8
  check (avg_party_minutes between 3 and 60);

create or replace function public.wait_store_summary(p_store integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare result jsonb;
begin
  select jsonb_build_object(
    'id', s.id,
    'name', s.name,
    'accepting', s.accepting,
    'remote_open', s.remote_open,
    'waiting_count', (select count(*) from public.wait_tickets t where t.store_id = s.id and t.status = 'waiting'),
    'avg_party_minutes', s.avg_party_minutes
  )
  into result
  from public.wait_stores s
  where s.id = p_store;

  if result is null then raise exception '매장을 찾을 수 없습니다'; end if;
  return result;
end $$;

create or replace function public.wait_my_tickets()
returns jsonb language sql security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', t.id,
    'store_id', t.store_id,
    'store_name', s.name,
    'number', t.number,
    'people', t.people,
    'channel', t.channel,
    'status', t.status,
    'postpone_count', t.postpone_count,
    'created_at', t.created_at,
    'ahead', (select count(*) from public.wait_tickets q where q.store_id = t.store_id and q.status = 'waiting' and q.position < t.position),
    'can_yield', (t.status = 'waiting' and exists(select 1 from public.wait_tickets q where q.store_id = t.store_id and q.status = 'waiting' and q.position > t.position)),
    'eta_low_minutes', floor((select count(*) from public.wait_tickets q where q.store_id = t.store_id and q.status = 'waiting' and q.position < t.position) * s.avg_party_minutes * 0.7)::integer,
    'eta_high_minutes', ceil((select count(*) from public.wait_tickets q where q.store_id = t.store_id and q.status = 'waiting' and q.position < t.position) * s.avg_party_minutes * 1.3)::integer
  ) order by t.created_at desc), '[]'::jsonb)
  from public.wait_tickets t
  join public.wait_stores s on s.id = t.store_id
  where t.owner_id = auth.uid();
$$;

create or replace function public.wait_my_action(p_ticket uuid, p_action text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  t public.wait_tickets%rowtype;
  following public.wait_tickets%rowtype;
  sid integer;
  u uuid := auth.uid();
begin
  if u is null or p_action is null or p_action not in ('cancel', 'postpone', 'yield') then
    raise exception '잘못된 요청입니다';
  end if;

  select store_id into sid
  from public.wait_tickets
  where id = p_ticket and owner_id = u;
  if sid is null then raise exception '대기표를 찾을 수 없습니다'; end if;

  -- Serialize join, call, cancel and yield decisions for this store.
  perform 1 from public.wait_stores where id = sid for update;
  select * into t from public.wait_tickets where id = p_ticket and owner_id = u for update;
  if t.status not in ('waiting', 'called') then raise exception '이미 종료된 대기입니다'; end if;

  if p_action = 'cancel' then
    update public.wait_tickets set status = 'cancelled', updated_at = now() where id = t.id;
  elsif p_action = 'postpone' then
    if t.status <> 'waiting' then raise exception '호출 후에는 미룰 수 없습니다'; end if;
    if t.postpone_count >= 3 then raise exception '미루기는 최대 3회까지 가능합니다'; end if;
    if not exists(select 1 from public.wait_tickets q where q.store_id = sid and q.status = 'waiting' and q.position > t.position) then
      raise exception '이미 마지막 순서입니다';
    end if;
    update public.wait_stores set next_position = next_position + 1 where id = sid returning next_position into t.position;
    update public.wait_tickets set position = t.position, postpone_count = postpone_count + 1, updated_at = now() where id = t.id;
  else
    if t.status <> 'waiting' then raise exception '호출된 뒤에는 순서를 양보할 수 없습니다'; end if;
    select * into following
    from public.wait_tickets q
    where q.store_id = sid and q.status = 'waiting' and q.position > t.position
    order by q.position, q.created_at, q.id
    limit 1
    for update;
    if not found then raise exception '양보할 다음 대기 팀이 없습니다'; end if;

    update public.wait_tickets set position = following.position, updated_at = now() where id = t.id;
    update public.wait_tickets set position = t.position, updated_at = now() where id = following.id;
  end if;

  insert into public.wait_events(ticket_id, actor_id, action)
  values (t.id, u, p_action);
end $$;
