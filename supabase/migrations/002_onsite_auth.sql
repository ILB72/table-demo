create or replace function public.wait_join(p_store integer,p_people integer,p_channel text,p_request uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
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

