-- Anonymous Supabase identities can sign in as `authenticated`; keep profiles for
-- registered accounts only and enforce that distinction with the system JWT claim.
drop policy if exists profiles_read_own on public.profiles;
create policy profiles_read_own on public.profiles
  for select to authenticated using (
    (select auth.uid()) = id
    and coalesce((select auth.jwt() ->> 'is_anonymous')::boolean, false) = false
  );

drop policy if exists profiles_insert_own on public.profiles;
create policy profiles_insert_own on public.profiles
  for insert to authenticated with check (
    (select auth.uid()) = id
    and coalesce((select auth.jwt() ->> 'is_anonymous')::boolean, false) = false
  );

drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update to authenticated using (
    (select auth.uid()) = id
    and coalesce((select auth.jwt() ->> 'is_anonymous')::boolean, false) = false
  )
  with check (
    (select auth.uid()) = id
    and coalesce((select auth.jwt() ->> 'is_anonymous')::boolean, false) = false
  );

create or replace function public.create_profile_for_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.is_anonymous then return new; end if;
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

delete from public.profiles p
using auth.users u
where p.id = u.id and u.is_anonymous
  and p.display_name = '' and p.phone = '';

notify pgrst, 'reload schema';
