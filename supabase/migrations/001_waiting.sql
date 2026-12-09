-- Demo waiting queues. Run once in a fresh Supabase project.
-- No direct client access to queue rows: all reads and writes go through the RPCs below.
create table public.wait_stores (
  id integer primary key,
  name text not null,
  accepting boolean not null default true,
  remote_open boolean not null default true,
  next_number bigint not null default 0,
  next_position bigint not null default 0
);
create table public.wait_managers (
  store_id integer not null references public.wait_stores(id),
  user_id uuid not null references auth.users(id),
  primary key (store_id, user_id)
);
create table public.wait_tickets (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null,
  store_id integer not null references public.wait_stores(id),
  owner_id uuid not null references auth.users(id),
  number bigint not null,
  position bigint not null,
  people integer not null check (people between 1 and 8),
  channel text not null check (channel in ('remote','onsite')),
  status text not null default 'waiting' check (status in ('waiting','called','seated','cancelled')),
  postpone_count integer not null default 0 check (postpone_count between 0 and 3),
  calls integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (owner_id, request_id),
  unique (store_id, number)
);
create unique index wait_one_active_remote on public.wait_tickets(store_id, owner_id) where channel = 'remote' and status in ('waiting','called');
create index wait_queue_order on public.wait_tickets(store_id, position) where status = 'waiting';
create table public.wait_events (
  id bigint generated always as identity primary key,
  ticket_id uuid not null references public.wait_tickets(id),
  actor_id uuid not null references auth.users(id),
  action text not null,
  created_at timestamptz not null default now()
);
alter table public.wait_stores enable row level security;
alter table public.wait_managers enable row level security;
alter table public.wait_tickets enable row level security;
alter table public.wait_events enable row level security;
revoke all on public.wait_stores,public.wait_managers,public.wait_tickets,public.wait_events from public,anon,authenticated;
insert into public.wait_stores(id,name,remote_open) values (1,'온담',false),(2,'비아 세라',true),(3,'스시 하루',false),(4,'테이블 가든',true),(5,'화로연',false),(6,'모모 키친',false);

create function public.wait_store_summary(p_store integer) returns jsonb language plpgsql security definer set search_path = '' as $$
declare result jsonb;
begin
 select jsonb_build_object('id',s.id,'name',s.name,'accepting',s.accepting,'remote_open',s.remote_open,'waiting_count',(select count(*) from public.wait_tickets t where t.store_id=s.id and t.status='waiting')) into result from public.wait_stores s where s.id=p_store;
 if result is null then raise exception '매장을 찾을 수 없습니다'; end if;
 return result;
end $$;

create function public.wait_join(p_store integer,p_people integer,p_channel text,p_request uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
declare s public.wait_stores%rowtype; t public.wait_tickets%rowtype; u uuid:=auth.uid();
begin
 if u is null then raise exception '로그인이 필요합니다'; end if;
 if p_people is null or p_people not between 1 and 8 or p_channel is null or p_channel not in ('remote','onsite') or p_request is null then raise exception '입력값을 확인해 주세요'; end if;
 select * into s from public.wait_stores where id=p_store for update;
 if not found then raise exception '매장을 찾을 수 없습니다'; end if;
 select * into t from public.wait_tickets where owner_id=u and request_id=p_request;
 if found then
   if t.store_id<>p_store or t.people<>p_people or t.channel<>p_channel then raise exception '이미 사용한 접수 요청입니다'; end if;
   return jsonb_build_object('id',t.id,'number',t.number);
 end if;
 if not s.accepting or (p_channel='remote' and not s.remote_open) then raise exception '현재 접수가 마감되었습니다'; end if;
 if p_channel='onsite' and not exists(select 1 from public.wait_managers where store_id=p_store and user_id=u) then raise exception '현장 접수는 매장 관리자만 할 수 있습니다'; end if;
 if p_channel='remote' and exists(select 1 from public.wait_tickets where store_id=p_store and owner_id=u and channel='remote' and status in ('waiting','called')) then raise exception '이미 진행 중인 원격 대기가 있습니다'; end if;
 update public.wait_stores set next_number=next_number+1,next_position=next_position+1 where id=p_store returning * into s;
 insert into public.wait_tickets(request_id,store_id,owner_id,number,position,people,channel) values(p_request,p_store,u,s.next_number,s.next_position,p_people,p_channel) returning * into t;
 insert into public.wait_events(ticket_id,actor_id,action) values(t.id,u,'join');
 return jsonb_build_object('id',t.id,'number',t.number);
end $$;

create function public.wait_my_tickets() returns jsonb language sql security definer set search_path = '' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',t.id,'store_id',t.store_id,'store_name',s.name,'number',t.number,'people',t.people,'channel',t.channel,'status',t.status,'postpone_count',t.postpone_count,'created_at',t.created_at,'ahead',(select count(*) from public.wait_tickets q where q.store_id=t.store_id and q.status='waiting' and q.position<t.position)) order by t.created_at desc),'[]'::jsonb)
 from public.wait_tickets t join public.wait_stores s on s.id=t.store_id where t.owner_id=auth.uid();
$$;

create function public.wait_my_action(p_ticket uuid,p_action text) returns void language plpgsql security definer set search_path = '' as $$
declare t public.wait_tickets%rowtype; sid integer; u uuid:=auth.uid();
begin
 if u is null or p_action is null or p_action not in ('cancel','postpone') then raise exception '잘못된 요청입니다'; end if;
 select store_id into sid from public.wait_tickets where id=p_ticket and owner_id=u;
 if sid is null then raise exception '대기표를 찾을 수 없습니다'; end if;
 perform 1 from public.wait_stores where id=sid for update;
 select * into t from public.wait_tickets where id=p_ticket and owner_id=u for update;
 if t.status not in ('waiting','called') then raise exception '이미 종료된 대기입니다'; end if;
 if p_action='cancel' then update public.wait_tickets set status='cancelled',updated_at=now() where id=t.id;
 else
  if t.status<>'waiting' then raise exception '호출 후에는 미룰 수 없습니다'; end if;
  if t.postpone_count>=3 then raise exception '미루기는 최대 3회까지 가능합니다'; end if;
  if not exists(select 1 from public.wait_tickets q where q.store_id=sid and q.status='waiting' and q.position>t.position) then raise exception '이미 마지막 순서입니다'; end if;
  update public.wait_stores set next_position=next_position+1 where id=sid;
  update public.wait_tickets set position=(select next_position from public.wait_stores where id=sid),postpone_count=postpone_count+1,updated_at=now() where id=t.id;
 end if;
 insert into public.wait_events(ticket_id,actor_id,action) values(t.id,u,p_action);
end $$;

create function public.wait_manager_stores() returns jsonb language sql security definer set search_path = '' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'name',s.name,'accepting',s.accepting,'remote_open',s.remote_open) order by s.id),'[]'::jsonb) from public.wait_stores s join public.wait_managers m on m.store_id=s.id where m.user_id=auth.uid();
$$;
create function public.wait_manager_list(p_store integer) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
 if auth.uid() is null or not exists(select 1 from public.wait_managers where store_id=p_store and user_id=auth.uid()) then raise exception '매장 관리자 권한이 없습니다'; end if;
 return (select coalesce(jsonb_agg(jsonb_build_object('id',t.id,'number',t.number,'people',t.people,'channel',t.channel,'status',t.status,'calls',t.calls,'postpone_count',t.postpone_count,'created_at',t.created_at) order by case when t.status in ('waiting','called') then 0 else 1 end,t.position),'[]'::jsonb) from public.wait_tickets t where t.store_id=p_store and t.created_at>now()-interval '24 hours');
end $$;
create function public.wait_manager_action(p_store integer,p_ticket uuid,p_action text) returns void language plpgsql security definer set search_path = '' as $$
declare t public.wait_tickets%rowtype; u uuid:=auth.uid();
begin
 if u is null or not exists(select 1 from public.wait_managers where store_id=p_store and user_id=u) then raise exception '매장 관리자 권한이 없습니다'; end if;
 if p_action is null or p_action not in ('call','seat','cancel','restore') then raise exception '잘못된 요청입니다'; end if;
 perform 1 from public.wait_stores where id=p_store for update;
 select * into t from public.wait_tickets where id=p_ticket and store_id=p_store for update;
 if not found then raise exception '대기표를 찾을 수 없습니다'; end if;
 if p_action='call' and t.status in ('waiting','called') then update public.wait_tickets set status='called',calls=calls+1,updated_at=now() where id=t.id;
 elsif p_action='seat' and t.status in ('waiting','called') then update public.wait_tickets set status='seated',updated_at=now() where id=t.id;
 elsif p_action='cancel' and t.status in ('waiting','called') then update public.wait_tickets set status='cancelled',updated_at=now() where id=t.id;
 elsif p_action='restore' and t.status in ('cancelled','seated') then
   if t.channel='remote' and exists(select 1 from public.wait_tickets q where q.store_id=t.store_id and q.owner_id=t.owner_id and q.channel='remote' and q.status in ('waiting','called') and q.id<>t.id) then raise exception '이미 진행 중인 원격 대기가 있습니다'; end if;
   update public.wait_stores set next_position=next_position+1 where id=p_store;
   update public.wait_tickets set status='waiting',position=(select next_position from public.wait_stores where id=p_store),updated_at=now() where id=t.id;
 else raise exception '현재 상태에서는 처리할 수 없습니다'; end if;
 insert into public.wait_events(ticket_id,actor_id,action) values(t.id,u,p_action);
end $$;
create function public.wait_manager_settings(p_store integer,p_accepting boolean,p_remote_open boolean) returns void language plpgsql security definer set search_path = '' as $$
begin
 if auth.uid() is null or not exists(select 1 from public.wait_managers where store_id=p_store and user_id=auth.uid()) then raise exception '매장 관리자 권한이 없습니다'; end if;
 if p_accepting is null or p_remote_open is null then raise exception '설정값을 확인해 주세요'; end if;
 update public.wait_stores set accepting=p_accepting,remote_open=p_remote_open where id=p_store;
end $$;
revoke execute on function public.wait_store_summary(integer),public.wait_join(integer,integer,text,uuid),public.wait_my_tickets(),public.wait_my_action(uuid,text),public.wait_manager_stores(),public.wait_manager_list(integer),public.wait_manager_action(integer,uuid,text),public.wait_manager_settings(integer,boolean,boolean) from public,anon,authenticated;
grant execute on function public.wait_store_summary(integer) to anon,authenticated;
grant execute on function public.wait_join(integer,integer,text,uuid),public.wait_my_tickets(),public.wait_my_action(uuid,text),public.wait_manager_stores(),public.wait_manager_list(integer),public.wait_manager_action(integer,uuid,text),public.wait_manager_settings(integer,boolean,boolean) to authenticated;
