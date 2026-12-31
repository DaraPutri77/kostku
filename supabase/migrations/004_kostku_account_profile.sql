-- Apply once after 003. Existing tenant details are retained.
-- Historical table name is preserved for compatibility; owners use it too.
begin;

alter table public.kostku_tenant_details add column avatar_path text;
alter table public.kostku_tenant_details
  add constraint kostku_avatar_own_path check (
    avatar_path is null or
    avatar_path ~ ('^' || user_id::text || '/avatar-[0-9]+-[0-9]+\.(jpg|png|webp)$')
  );

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('kostku-profile-avatars','kostku-profile-avatars',false,2097152,
  array['image/jpeg','image/png','image/webp']);

create policy kostku_avatar_read_own on storage.objects
for select to authenticated using (
  bucket_id='kostku-profile-avatars'
  and (storage.foldername(name))[1]=(select auth.uid())::text
);
create policy kostku_avatar_insert_own on storage.objects
for insert to authenticated with check (
  bucket_id='kostku-profile-avatars'
  and name ~ ('^' || (select auth.uid())::text || '/avatar-[0-9]+-[0-9]+\.(jpg|png|webp)$')
);
-- Do not allow an avatar referenced by the current profile to be deleted.
-- Versioned files are inserted, never overwritten.
create policy kostku_avatar_delete_unused_own on storage.objects
for delete to authenticated using (
  bucket_id='kostku-profile-avatars'
  and (storage.foldername(name))[1]=(select auth.uid())::text
  and not exists (
    select 1 from public.kostku_tenant_details d
    where d.user_id=(select auth.uid()) and d.avatar_path=storage.objects.name
  )
);

create function public.kostku_edit_account_profile(
  p_name text, p_phone text, p_address text, p_avatar_action text, p_avatar_path text
) returns text
language plpgsql security definer set search_path='' as $$
declare
  uid uuid := auth.uid();
  account_role text;
  old_path text;
  next_path text;
  phone_value text := btrim(coalesce(p_phone,''));
  address_value text := btrim(coalesce(p_address,''));
begin
  -- Serialize edits by the same account, including concurrent devices.
  select role into account_role from public.kostku_profiles where id=uid for update;
  if uid is null or account_role is null or account_role not in ('tenant','owner') then
    raise exception 'Akun penyewa atau pemilik diperlukan' using errcode='42501';
  end if;
  if p_name is null or char_length(btrim(p_name)) not between 3 and 100 then
    raise exception 'Nama tidak valid';
  end if;
  if phone_value <> '' and (phone_value !~ '^[+0-9 ()-]{7,24}$'
      or char_length(regexp_replace(phone_value,'[^0-9]','','g')) not between 7 and 15) then
    raise exception 'Nomor telepon tidak valid';
  end if;
  if char_length(address_value)>300 then raise exception 'Alamat terlalu panjang'; end if;
  if p_avatar_action is null or p_avatar_action not in ('keep','replace','remove') then
    raise exception 'Pilihan foto tidak valid';
  end if;
  select avatar_path into old_path from public.kostku_tenant_details where user_id=uid;
  next_path := old_path;
  if p_avatar_action='remove' then
    next_path := null;
  elsif p_avatar_action='replace' then
    if p_avatar_path is null
      or p_avatar_path !~ ('^' || uid::text || '/avatar-[0-9]+-[0-9]+\.(jpg|png|webp)$')
      or not exists(select 1 from storage.objects
                   where bucket_id='kostku-profile-avatars' and name=p_avatar_path) then
      raise exception 'Foto profil tidak ditemukan' using errcode='42501';
    end if;
    next_path := p_avatar_path;
  end if;
  update public.kostku_profiles set full_name=btrim(p_name) where id=uid;
  insert into public.kostku_tenant_details(user_id,phone,address,avatar_path)
  values(uid,phone_value,address_value,next_path)
  on conflict(user_id) do update set phone=excluded.phone,address=excluded.address,
    avatar_path=excluded.avatar_path,updated_at=now();
  -- Only return an old path that is no longer the current reference.
  return case when old_path is distinct from next_path then old_path else null end;
end $$;
revoke all on function public.kostku_edit_account_profile(text,text,text,text,text) from public,anon,authenticated;
grant execute on function public.kostku_edit_account_profile(text,text,text,text,text) to authenticated;

-- Preserve legacy tenant endpoint but route validation through the same RPC.
create or replace function public.kostku_edit_tenant_profile(p_name text,p_phone text,p_address text)
returns void language plpgsql security definer set search_path='' as $$
begin
  if not exists(select 1 from public.kostku_profiles where id=auth.uid() and role='tenant') then
    raise exception 'Akses penyewa diperlukan' using errcode='42501';
  end if;
  perform public.kostku_edit_account_profile(p_name,p_phone,p_address,'keep',null);
end $$;
revoke all on function public.kostku_edit_tenant_profile(text,text,text) from public,anon,authenticated;
grant execute on function public.kostku_edit_tenant_profile(text,text,text) to authenticated;

commit;
