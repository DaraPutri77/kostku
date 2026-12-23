-- Run once in the NEW KostKu Supabase project's SQL Editor.
-- No existing account or table is dropped. If a conflicting object exists,
-- the transaction fails instead of replacing it.
begin;

create schema if not exists kostku_private;
revoke all on schema kostku_private from public;
grant usage on schema kostku_private to authenticated;

create table public.kostku_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null check (char_length(full_name) between 3 and 100),
  role text not null check (role in ('tenant', 'owner', 'admin')),
  created_at timestamptz not null default now()
);

alter table public.kostku_profiles enable row level security;
revoke all on table public.kostku_profiles from public, anon, authenticated;
grant select on table public.kostku_profiles to authenticated;

create function kostku_private.create_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  chosen_name text := left(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', '')), 100);
begin
  if char_length(chosen_name) < 3 then
    chosen_name := 'Pengguna KostKu';
  end if;
  insert into public.kostku_profiles (id, full_name, role)
  values (
    new.id, chosen_name,
    case when new.raw_user_meta_data ->> 'role' = 'owner' then 'owner' else 'tenant' end
  );
  return new;
end;
$$;

revoke all on function kostku_private.create_profile() from public, anon, authenticated;

create trigger kostku_new_auth_user
after insert on auth.users
for each row execute function kostku_private.create_profile();

create function kostku_private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.kostku_profiles
    where id = (select auth.uid()) and role = 'admin'
  );
$$;

revoke all on function kostku_private.is_admin() from public, anon, authenticated;
grant execute on function kostku_private.is_admin() to authenticated;

create policy kostku_read_profile on public.kostku_profiles
for select to authenticated
using (id = (select auth.uid()) or (select kostku_private.is_admin()));

commit;

-- Verification only; no data created.
select tablename, rowsecurity
from pg_tables
where schemaname = 'public' and tablename = 'kostku_profiles';
