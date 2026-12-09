-- Demo visit requests: manager approval is required; no seat is guaranteed.
create table public.visit_requests (
 id uuid primary key default gen_random_uuid(),
 request_id uuid not null, store_id integer not null references public.wait_stores(id),
 owner_id uuid not null references auth.users(id), people integer not null check (people between 1 and 8),
 status text not null default 'pending' check (status in ('pending','accepted','declined','cancelled')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(owner_id, request_id)
);
alter table public.visit_requests enable row level security;
revoke all on public.visit_requests from public,anon,authenticated;
create unique index visit_one_pending on public.visit_requests(store_id,owner_id) where status='pending';
create index visit_store_status on public.visit_requests(store_id,status,created_at);
create function public.visit_request(p_store integer,p_people integer,p_request uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); s public.wait_stores%rowtype; v public.visit_requests%rowtype;
begin
 if u is null or p_people is null or p_people not between 1 and 8 or p_request is null then raise exception '입력값을 확인해 주세요'; end if;
 select * into s from public.wait_stores where id=p_store for update;
 if not found then raise exception '매장을 찾을 수 없습니다'; end if;
 select * into v from public.visit_requests where owner_id=u and request_id=p_request;
 if found then
  if v.store_id<>p_store or v.people<>p_people then raise exception '이미 사용한 요청입니다'; end if;
  return jsonb_build_object('id',v.id,'status',v.status);
 end if;
 if not s.accepting or s.remote_open or exists(select 1 from public.wait_tickets where store_id=p_store and status='waiting') then raise exception '현재 방문 신청을 받을 수 없습니다. 매장 상태를 다시 확인해 주세요'; end if;
 if exists(select 1 from public.visit_requests where store_id=p_store and owner_id=u and status='pending') then raise exception '이미 답변을 기다리는 방문 신청이 있습니다'; end if;
 insert into public.visit_requests(request_id,store_id,owner_id,people) values(p_request,p_store,u,p_people) returning * into v;
 return jsonb_build_object('id',v.id,'status',v.status);
end $$;
create function public.visit_mine() returns jsonb language sql security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',v.id,'store_name',s.name,'people',v.people,'status',v.status,'created_at',v.created_at) order by v.created_at desc),'[]'::jsonb)
 from public.visit_requests v join public.wait_stores s on s.id=v.store_id where v.owner_id=auth.uid();
$$;
create function public.visit_cancel(p_id uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 update public.visit_requests set status='cancelled',updated_at=now() where id=p_id and owner_id=auth.uid() and status='pending';
 if not found then raise exception '취소할 수 없는 방문 신청입니다'; end if;
end $$;
create function public.visit_manager_list(p_store integer) returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or not exists(select 1 from public.wait_managers where user_id=auth.uid() and store_id=p_store) then raise exception '매장 관리자 권한이 없습니다'; end if;
 return (select coalesce(jsonb_agg(jsonb_build_object('id',id,'people',people,'status',status,'created_at',created_at) order by created_at),'[]'::jsonb) from public.visit_requests where store_id=p_store and status='pending');
end $$;
create function public.visit_manager_action(p_store integer,p_id uuid,p_action text) returns void language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or not exists(select 1 from public.wait_managers where user_id=auth.uid() and store_id=p_store) then raise exception '매장 관리자 권한이 없습니다'; end if;
 if p_action is null or p_action not in ('accept','decline') then raise exception '잘못된 요청입니다'; end if;
 update public.visit_requests set status=case when p_action='accept' then 'accepted' else 'declined' end,updated_at=now() where id=p_id and store_id=p_store and status='pending';
 if not found then raise exception '이미 처리된 방문 신청입니다'; end if;
end $$;
revoke execute on function public.visit_request(integer,integer,uuid),public.visit_mine(),public.visit_cancel(uuid),public.visit_manager_list(integer),public.visit_manager_action(integer,uuid,text) from public,anon,authenticated;
grant execute on function public.visit_request(integer,integer,uuid),public.visit_mine(),public.visit_cancel(uuid),public.visit_manager_list(integer),public.visit_manager_action(integer,uuid,text) to authenticated;
