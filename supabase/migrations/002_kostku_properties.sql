-- T14: run ONCE in the SAME project as 001_kostku_profiles.
-- No existing account/property table is dropped. A conflicting object rolls back.
begin;

create table public.kostku_properties (
  id uuid primary key,
  catalog_id bigint generated always as identity unique,
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (btrim(name) <> ''),
  area text not null check (btrim(area) <> ''),
  address text not null check (btrim(address) <> ''),
  type text not null check (type in ('Putra','Putri','Campur')),
  monthly_price integer not null check (monthly_price between 1 and 1000000000),
  total_rooms integer not null check (total_rooms between 1 and 10000),
  available_rooms integer not null check (available_rooms between 0 and total_rooms),
  facilities text[] not null default '{}',
  rules text not null default '',
  latitude double precision check (latitude between -90 and 90),
  longitude double precision check (longitude between -180 and 180),
  accuracy double precision check (accuracy >= 0 and accuracy < 'Infinity'::float8),
  listed boolean not null default false,
  deleted boolean not null default false,
  photo_paths text[] not null default '{}',
  revision bigint not null default 1 check (revision > 0),
  last_operation uuid not null,
  updated_at timestamptz not null default now(),
  check ((latitude is null) = (longitude is null)),
  check (accuracy is null or latitude is not null),
  check (cardinality(photo_paths) <= 8),
  check (not listed or (not deleted and cardinality(photo_paths) between 1 and 8))
);
create index kostku_properties_owner on public.kostku_properties(owner_id);
create index kostku_properties_catalog on public.kostku_properties(updated_at desc) where listed and not deleted;
alter table public.kostku_properties enable row level security;
revoke all on public.kostku_properties from public, anon, authenticated;
grant select on public.kostku_properties to authenticated;
create policy kostku_property_read on public.kostku_properties for select to authenticated
using (owner_id = (select auth.uid()) or (listed and not deleted));

create function kostku_private.is_owner() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.kostku_profiles
    where id = (select auth.uid()) and role = 'owner');
$$;
revoke all on function kostku_private.is_owner() from public, anon, authenticated;
grant execute on function kostku_private.is_owner() to authenticated;

-- A private bucket. Only published property photos can be read by other accounts.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('kostku-property-photos','kostku-property-photos',false,2097152,
  array['application/octet-stream','image/jpeg','image/png','image/webp']);
create policy kostku_photo_read on storage.objects for select to authenticated
using (bucket_id = 'kostku-property-photos' and (
  (storage.foldername(name))[1] = (select auth.uid())::text
  or exists(select 1 from public.kostku_properties p
            where p.listed and not p.deleted and storage.objects.name = any(p.photo_paths))
));
create policy kostku_photo_insert on storage.objects for insert to authenticated
with check (bucket_id = 'kostku-property-photos'
 and (storage.foldername(name))[1] = (select auth.uid())::text
 and (select kostku_private.is_owner()));
create policy kostku_photo_update on storage.objects for update to authenticated
using (bucket_id = 'kostku-property-photos'
 and (storage.foldername(name))[1] = (select auth.uid())::text
 and (select kostku_private.is_owner()))
with check (bucket_id = 'kostku-property-photos'
 and (storage.foldername(name))[1] = (select auth.uid())::text
 and (select kostku_private.is_owner()));

-- RPC: ownership and revision checks are enforced in PostgreSQL, not just UI.
-- Logical deletion retains a tombstone so offline edits cannot recreate deleted rows.
create function public.kostku_apply_property(
  p_id uuid, p_expected_revision bigint, p_operation uuid,
  p_deleted boolean, p_data jsonb, p_photo_paths text[]
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  existing public.kostku_properties%rowtype;
  has_row boolean;
  next_revision bigint;
  path text;
  prefix text;
begin
  if uid is null or not kostku_private.is_owner() then
    raise exception 'Owner access required' using errcode = '42501';
  end if;
  if p_id is null or p_operation is null or p_expected_revision is null
    or p_expected_revision < 0 or p_deleted is null then
    raise exception 'Invalid sync request';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into existing from public.kostku_properties where id = p_id;
  has_row := found;
  if has_row and existing.owner_id <> uid then
    raise exception 'Property ownership required' using errcode = '42501';
  end if;
  if has_row and existing.last_operation = p_operation then
    return jsonb_build_object('status','ok','revision',existing.revision);
  end if;
  if (has_row and (existing.revision <> p_expected_revision or existing.deleted))
     or (not has_row and p_expected_revision <> 0) then
    return jsonb_build_object('status','conflict','revision',
      case when has_row then existing.revision else 0 end,
      'deleted',case when has_row then existing.deleted else false end);
  end if;
  if p_deleted then
    if has_row then
      update public.kostku_properties set deleted=true, listed=false,
        photo_paths='{}', revision=revision+1, last_operation=p_operation,
        updated_at=now() where id=p_id returning revision into next_revision;
      return jsonb_build_object('status','ok','revision',next_revision);
    end if;
    -- Record a tombstone even if the first create has not arrived yet.
    -- A delayed create RPC must not resurrect an offline-deleted draft.
    insert into public.kostku_properties(
      id,owner_id,name,area,address,type,monthly_price,total_rooms,available_rooms,
      facilities,rules,latitude,longitude,accuracy,listed,deleted,photo_paths,last_operation
    ) values (
      p_id,uid,p_data->>'name',p_data->>'area',p_data->>'address',p_data->>'type',
      (p_data->>'monthly_price')::integer,(p_data->>'total_rooms')::integer,
      (p_data->>'available_rooms')::integer,
      array(select jsonb_array_elements_text(p_data->'facilities')),
      coalesce(p_data->>'rules',''),(p_data->>'latitude')::float8,
      (p_data->>'longitude')::float8,(p_data->>'accuracy')::float8,
      false,true,'{}',p_operation
    ) returning revision into next_revision;
    return jsonb_build_object('status','ok','revision',next_revision);
  end if;
  if p_photo_paths is null or cardinality(p_photo_paths)>8 then
    raise exception 'Invalid photo paths';
  end if;
  prefix := uid::text || '/' || p_id::text || '/' || p_operation::text || '/';
  foreach path in array p_photo_paths loop
    if path is null or left(path,length(prefix)) <> prefix
      or not exists(select 1 from storage.objects
        where bucket_id='kostku-property-photos' and name=path) then
      raise exception 'Photo not uploaded by owner';
    end if;
  end loop;
  insert into public.kostku_properties as target(
    id,owner_id,name,area,address,type,monthly_price,total_rooms,available_rooms,
    facilities,rules,latitude,longitude,accuracy,listed,photo_paths,last_operation
  ) values (
    p_id,uid,p_data->>'name',p_data->>'area',p_data->>'address',p_data->>'type',
    (p_data->>'monthly_price')::integer,(p_data->>'total_rooms')::integer,
    (p_data->>'available_rooms')::integer,
    array(select jsonb_array_elements_text(p_data->'facilities')),
    coalesce(p_data->>'rules',''),(p_data->>'latitude')::float8,
    (p_data->>'longitude')::float8,(p_data->>'accuracy')::float8,
    coalesce((p_data->>'listed')::boolean,false),p_photo_paths,p_operation
  ) on conflict (id) do update set
    name=excluded.name,area=excluded.area,address=excluded.address,type=excluded.type,
    monthly_price=excluded.monthly_price,total_rooms=excluded.total_rooms,
    available_rooms=excluded.available_rooms,facilities=excluded.facilities,
    rules=excluded.rules,latitude=excluded.latitude,longitude=excluded.longitude,
    accuracy=excluded.accuracy,listed=excluded.listed,photo_paths=excluded.photo_paths,
    revision=target.revision+1,last_operation=p_operation,updated_at=now()
  returning revision into next_revision;
  return jsonb_build_object('status','ok','revision',next_revision);
end;
$$;
revoke all on function public.kostku_apply_property(uuid,bigint,uuid,boolean,jsonb,text[]) from public, anon, authenticated;
grant execute on function public.kostku_apply_property(uuid,bigint,uuid,boolean,jsonb,text[]) to authenticated;

-- Public-catalog invalidation works even when a previously listed row becomes private.
create table public.kostku_catalog_state (
  id integer primary key check(id=1), version bigint not null default 0
);
insert into public.kostku_catalog_state(id) values (1);
alter table public.kostku_catalog_state enable row level security;
revoke all on public.kostku_catalog_state from public, anon, authenticated;
grant select on public.kostku_catalog_state to authenticated;
create policy kostku_catalog_state_read on public.kostku_catalog_state
for select to authenticated using (true);
create function kostku_private.catalog_changed() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    if new.listed and not new.deleted then
      update public.kostku_catalog_state set version=version+1 where id=1;
    end if;
  elsif tg_op = 'DELETE' then
    if old.listed and not old.deleted then
      update public.kostku_catalog_state set version=version+1 where id=1;
    end if;
  elsif (old.listed and not old.deleted) or (new.listed and not new.deleted) then
    update public.kostku_catalog_state set version=version+1 where id=1;
  end if;
  return null;
end;
$$;
revoke all on function kostku_private.catalog_changed() from public, anon, authenticated;
create trigger kostku_catalog_changed after insert or update or delete on public.kostku_properties
for each row execute function kostku_private.catalog_changed();
alter publication supabase_realtime add table public.kostku_catalog_state;
commit;

select tablename, rowsecurity from pg_tables where schemaname='public'
  and tablename in ('kostku_profiles','kostku_properties','kostku_catalog_state')
order by tablename;
