-- Apply once following 004. No changes to authentication, rental, or property inventory.
begin;

create table public.kostku_favorites (
  user_id uuid not null references public.kostku_profiles(id) on delete cascade,
  catalog_id bigint not null references public.kostku_properties(catalog_id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, catalog_id)
);
alter table public.kostku_favorites enable row level security;
revoke all on public.kostku_favorites from public, anon, authenticated;
grant select on public.kostku_favorites to authenticated;
create policy kostku_favorites_read_own on public.kostku_favorites
  for select to authenticated using (user_id = (select auth.uid()));

-- One marker per account, not per device: an old device cannot resurrect an
-- already deleted favorite after the initial import.
create table kostku_private.favorite_imported (
  user_id uuid primary key references public.kostku_profiles(id) on delete cascade,
  imported_at timestamptz not null default now()
);
alter table kostku_private.favorite_imported enable row level security;
revoke all on kostku_private.favorite_imported from public, anon, authenticated;

create function public.kostku_load_favorites(p_legacy_ids bigint[])
returns bigint[] language plpgsql security definer set search_path='' as $$
declare
  uid uuid := auth.uid();
  result bigint[];
begin
  if uid is null or not exists (
    select 1 from public.kostku_profiles where id=uid and role='tenant'
  ) then
    raise exception 'Akses penyewa diperlukan' using errcode='42501';
  end if;
  if p_legacy_ids is not null then
    if cardinality(p_legacy_ids)>1000 then
      raise exception 'Daftar favorit lama terlalu panjang';
    end if;
    insert into kostku_private.favorite_imported(user_id)
      values (uid) on conflict do nothing;
    if found then
      insert into public.kostku_favorites(user_id,catalog_id)
      select uid,p.catalog_id from public.kostku_properties p
      where p.catalog_id=any(p_legacy_ids) and p.listed and not p.deleted
      on conflict do nothing;
    end if;
  end if;
  select coalesce(array_agg(f.catalog_id order by f.created_at desc), '{}'::bigint[])
    into result from public.kostku_favorites f where f.user_id=uid;
  return result;
end $$;

create function public.kostku_set_favorite(p_catalog_id bigint,p_saved boolean)
returns void language plpgsql security definer set search_path='' as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null or not exists (
    select 1 from public.kostku_profiles where id=uid and role='tenant'
  ) then
    raise exception 'Akses penyewa diperlukan' using errcode='42501';
  end if;
  if p_catalog_id is null or p_catalog_id<=0 or p_saved is null then
    raise exception 'Favorit tidak valid';
  end if;
  -- A server-side user decision takes precedence over any delayed legacy import.
  insert into kostku_private.favorite_imported(user_id)
    values (uid) on conflict do nothing;
  if p_saved then
    if not exists(select 1 from public.kostku_properties
                  where catalog_id=p_catalog_id and listed and not deleted) then
      raise exception 'Kost tidak tersedia di katalog';
    end if;
    insert into public.kostku_favorites(user_id,catalog_id)
      values (uid,p_catalog_id) on conflict do nothing;
  else
    delete from public.kostku_favorites
      where user_id=uid and catalog_id=p_catalog_id;
  end if;
end $$;

revoke all on function public.kostku_load_favorites(bigint[]),public.kostku_set_favorite(bigint,boolean) from public,anon,authenticated;
grant execute on function public.kostku_load_favorites(bigint[]),public.kostku_set_favorite(bigint,boolean) to authenticated;

commit;
