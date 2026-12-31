-- Apply ONCE after migrations 001 and 002, initially on a test Supabase project.
-- All writes are server-authorized; no service-role credential in Flutter.
begin;

create table public.kostku_tenant_details (
  user_id uuid primary key references public.kostku_profiles(id) on delete cascade,
  phone text not null default '' check (phone = '' or phone ~ '^[+0-9 ()-]{7,24}$'),
  address text not null default '' check (char_length(address) <= 300),
  updated_at timestamptz not null default now()
);
create table public.kostku_rentals (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.kostku_properties(id) on delete restrict,
  tenant_id uuid not null references public.kostku_profiles(id) on delete restrict,
  owner_id uuid not null references public.kostku_profiles(id) on delete restrict,
  property_name text not null,
  tenant_name text not null,
  monthly_price integer not null check (monthly_price > 0),
  months integer not null check (months between 1 and 12),
  status text not null default 'requested' check (status in ('requested','awaiting_payment','active','rejected','cancelled','completed')),
  starts_on date,
  ends_on date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (tenant_id <> owner_id),
  check ((starts_on is null) = (ends_on is null)),
  check (ends_on is null or ends_on > starts_on),
  check (status not in ('active','completed') or starts_on is not null)
);
create unique index kostku_one_open_rental on public.kostku_rentals(property_id,tenant_id)
  where status in ('requested','awaiting_payment','active');
create index kostku_rental_owner on public.kostku_rentals(owner_id,created_at desc);
create index kostku_rental_tenant on public.kostku_rentals(tenant_id,created_at desc);
create index kostku_rental_capacity on public.kostku_rentals(property_id,status);

create table public.kostku_invoices (
  id uuid primary key default gen_random_uuid(),
  rental_id uuid not null unique references public.kostku_rentals(id) on delete restrict,
  amount bigint not null check (amount between 1 and 12000000000),
  due_on date not null,
  status text not null default 'unpaid' check (status in ('unpaid','paid','cancelled')),
  created_at timestamptz not null default now()
);
create table public.kostku_payments (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.kostku_invoices(id) on delete restrict,
  amount bigint not null check (amount between 1 and 12000000000),
  method text not null check (method in ('cash','manual_transfer')),
  reference text not null default '' check (char_length(reference) <= 120),
  status text not null default 'pending' check (status in ('pending','verified','rejected')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  check ((status = 'pending') = (reviewed_at is null)),
  check (method <> 'manual_transfer' or btrim(reference) <> '')
);
create unique index kostku_one_current_payment on public.kostku_payments(invoice_id)
  where status in ('pending','verified');

create table public.kostku_chat_threads (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.kostku_properties(id) on delete restrict,
  tenant_id uuid not null references public.kostku_profiles(id) on delete restrict,
  owner_id uuid not null references public.kostku_profiles(id) on delete restrict,
  property_name text not null,
  tenant_name text not null,
  created_at timestamptz not null default now(),
  unique (property_id,tenant_id),
  check (tenant_id <> owner_id)
);
create index kostku_thread_owner on public.kostku_chat_threads(owner_id,created_at desc);
create index kostku_thread_tenant on public.kostku_chat_threads(tenant_id,created_at desc);
create table public.kostku_chat_messages (
  id bigint generated always as identity primary key,
  thread_id uuid not null references public.kostku_chat_threads(id) on delete restrict,
  sender_id uuid not null references public.kostku_profiles(id) on delete restrict,
  body text not null check (char_length(btrim(body)) between 1 and 1000),
  created_at timestamptz not null default now()
);
create index kostku_message_thread on public.kostku_chat_messages(thread_id,id desc);

alter table public.kostku_tenant_details enable row level security;
alter table public.kostku_rentals enable row level security;
alter table public.kostku_invoices enable row level security;
alter table public.kostku_payments enable row level security;
alter table public.kostku_chat_threads enable row level security;
alter table public.kostku_chat_messages enable row level security;
revoke all on public.kostku_tenant_details,public.kostku_rentals,public.kostku_invoices,public.kostku_payments,public.kostku_chat_threads,public.kostku_chat_messages from public,anon,authenticated;
grant select on public.kostku_tenant_details,public.kostku_rentals,public.kostku_invoices,public.kostku_payments,public.kostku_chat_threads,public.kostku_chat_messages to authenticated;
create policy kostku_details_own on public.kostku_tenant_details for select to authenticated
  using (user_id = (select auth.uid()));
create policy kostku_rental_participants on public.kostku_rentals for select to authenticated
  using ((select auth.uid()) in (tenant_id,owner_id));
create policy kostku_invoice_participants on public.kostku_invoices for select to authenticated
  using (exists(select 1 from public.kostku_rentals r where r.id = rental_id and (select auth.uid()) in (r.tenant_id,r.owner_id)));
create policy kostku_payment_participants on public.kostku_payments for select to authenticated
  using (exists(select 1 from public.kostku_invoices i join public.kostku_rentals r on r.id=i.rental_id
    where i.id=invoice_id and (select auth.uid()) in (r.tenant_id,r.owner_id)));
create policy kostku_thread_participants on public.kostku_chat_threads for select to authenticated
  using ((select auth.uid()) in (tenant_id,owner_id));
create policy kostku_message_participants on public.kostku_chat_messages for select to authenticated
  using (exists(select 1 from public.kostku_chat_threads t where t.id=thread_id and (select auth.uid()) in (t.tenant_id,t.owner_id)));

create function public.kostku_edit_tenant_profile(p_name text,p_phone text,p_address text) returns void
language plpgsql security definer set search_path='' as $$
declare uid uuid := auth.uid();
begin
  if uid is null or not exists(select 1 from public.kostku_profiles where id=uid and role='tenant') then
    raise exception 'Akses penyewa diperlukan' using errcode='42501';
  end if;
  if p_name is null or char_length(btrim(p_name)) not between 3 and 100 then raise exception 'Nama tidak valid'; end if;
  update public.kostku_profiles set full_name=btrim(p_name) where id=uid;
  insert into public.kostku_tenant_details(user_id,phone,address) values(uid,btrim(coalesce(p_phone,'')),btrim(coalesce(p_address,'')))
  on conflict(user_id) do update set phone=excluded.phone,address=excluded.address,updated_at=now();
end $$;

-- Owner inventory edits share the property row lock with approval/cancellation.
-- A property with an occupied/reserved room cannot be deleted, and manual stock
-- cannot claim more rooms than total minus reservations made through KostKu.
create function kostku_private.guard_rental_capacity() returns trigger
language plpgsql security definer set search_path='' as $$
declare held integer;
begin
  select count(*)::integer into held from public.kostku_rentals
  where property_id=old.id and status in ('awaiting_payment','active');
  if held > 0 and (new.deleted or new.owner_id<>old.owner_id) then raise exception 'Kost masih memiliki sewa berjalan'; end if;
  if new.total_rooms < held or new.available_rooms > new.total_rooms-held then
    raise exception 'Jumlah kamar bertentangan dengan sewa berjalan';
  end if;
  return new;
end $$;
create trigger kostku_guard_rental_capacity before update on public.kostku_properties
for each row execute function kostku_private.guard_rental_capacity();

create function public.kostku_request_rental(p_catalog_id bigint,p_months integer,p_expected_price integer) returns uuid
language plpgsql security definer set search_path='' as $$
declare uid uuid := auth.uid(); p public.kostku_properties%rowtype; rid uuid; n text;
begin
  select full_name into n from public.kostku_profiles where id=uid and role='tenant';
  if n is null then raise exception 'Akses penyewa diperlukan' using errcode='42501'; end if;
  if p_months is null or p_months not between 1 and 12 then raise exception 'Durasi tidak valid'; end if;
  select * into p from public.kostku_properties where catalog_id=p_catalog_id for update;
  if not found or p.deleted or not p.listed or p.owner_id=uid then raise exception 'Kost tidak tersedia'; end if;
  select id into rid from public.kostku_rentals where property_id=p.id and tenant_id=uid and status in ('requested','awaiting_payment','active');
  if rid is not null then return rid; end if;
  if p.available_rooms<1 then raise exception 'Kamar penuh'; end if;
  if p_expected_price is distinct from p.monthly_price then raise exception 'Harga berubah. Muat ulang detail.'; end if;
  insert into public.kostku_rentals(property_id,tenant_id,owner_id,property_name,tenant_name,monthly_price,months)
  values(p.id,uid,p.owner_id,p.name,n,p.monthly_price,p_months) returning id into rid;
  return rid;
end $$;

-- All inventory transitions lock the property first, then the rental.
-- 'requested' does not reserve stock. 'awaiting_payment' and 'active' each hold one room.
create function public.kostku_change_rental(p_rental uuid,p_action text) returns void
language plpgsql security definer set search_path='' as $$
declare uid uuid := auth.uid(); prop uuid; p public.kostku_properties%rowtype;
  r public.kostku_rentals%rowtype; today date := (now() at time zone 'Asia/Jakarta')::date;
begin
  if uid is null then raise exception 'Masuk kembali' using errcode='42501'; end if;
  select property_id into prop from public.kostku_rentals where id=p_rental and uid in (tenant_id,owner_id);
  if prop is null then raise exception 'Sewa tidak ditemukan' using errcode='42501'; end if;
  select * into p from public.kostku_properties where id=prop for update;
  select * into r from public.kostku_rentals where id=p_rental for update;
  if p_action='approve' and uid=r.owner_id and r.status='requested' then
    if p.deleted or not p.listed or p.available_rooms<1 then raise exception 'Kamar tidak tersedia'; end if;
    if p.monthly_price<>r.monthly_price then raise exception 'Harga berubah. Tolak pengajuan lama agar penyewa dapat mengajukan ulang.'; end if;
    update public.kostku_rentals set status='awaiting_payment',updated_at=now() where id=r.id;
    update public.kostku_properties set available_rooms=available_rooms-1,revision=revision+1,last_operation=gen_random_uuid(),updated_at=now() where id=p.id;
    insert into public.kostku_invoices(rental_id,amount,due_on) values(r.id,r.monthly_price::bigint*r.months,today+3);
  elsif p_action='reject' and uid=r.owner_id and r.status='requested' then
    update public.kostku_rentals set status='rejected',updated_at=now() where id=r.id;
  elsif p_action='cancel' and ((uid=r.tenant_id and r.status='requested') or r.status='awaiting_payment') then
    if r.status='awaiting_payment' and exists(select 1 from public.kostku_payments x join public.kostku_invoices i on i.id=x.invoice_id where i.rental_id=r.id and x.status in ('pending','verified')) then
      raise exception 'Selesaikan pemeriksaan pembayaran terlebih dahulu';
    end if;
    update public.kostku_rentals set status='cancelled',updated_at=now() where id=r.id;
    if r.status='awaiting_payment' then
      update public.kostku_invoices set status='cancelled' where rental_id=r.id;
      update public.kostku_properties set available_rooms=least(total_rooms,available_rooms+1),revision=revision+1,last_operation=gen_random_uuid(),updated_at=now() where id=p.id;
    end if;
  elsif p_action='complete' and uid=r.owner_id and r.status='active' then
    if today<r.ends_on then raise exception 'Masa sewa belum berakhir'; end if;
    update public.kostku_rentals set status='completed',updated_at=now() where id=r.id;
    update public.kostku_properties set available_rooms=least(total_rooms,available_rooms+1),revision=revision+1,last_operation=gen_random_uuid(),updated_at=now() where id=p.id;
  else raise exception 'Tindakan tidak diizinkan untuk status ini' using errcode='42501';
  end if;
end $$;

create function public.kostku_submit_payment(p_invoice uuid,p_method text,p_reference text) returns uuid
language plpgsql security definer set search_path='' as $$
declare uid uuid := auth.uid(); r public.kostku_rentals%rowtype; i public.kostku_invoices%rowtype; pid uuid;
begin
  select r0.* into r from public.kostku_rentals r0 join public.kostku_invoices i0 on i0.rental_id=r0.id
    where i0.id=p_invoice and r0.tenant_id=uid for update of r0;
  if not found then raise exception 'Tagihan tidak ditemukan' using errcode='42501'; end if;
  select * into i from public.kostku_invoices where id=p_invoice for update;
  select id into pid from public.kostku_payments where invoice_id=i.id and status in ('pending','verified');
  if pid is not null then return pid; end if;
  if r.status<>'awaiting_payment' or i.status<>'unpaid' then raise exception 'Tagihan tidak dapat dibayar'; end if;
  if p_method is null or p_method not in ('cash','manual_transfer') then raise exception 'Metode tidak valid'; end if;
  insert into public.kostku_payments(invoice_id,amount,method,reference)
    values(i.id,i.amount,p_method,btrim(coalesce(p_reference,''))) returning id into pid;
  return pid;
end $$;

create function public.kostku_review_payment(p_payment uuid,p_accept boolean) returns void
language plpgsql security definer set search_path='' as $$
declare uid uuid := auth.uid(); r public.kostku_rentals%rowtype; i public.kostku_invoices%rowtype; x public.kostku_payments%rowtype;
  today date := (now() at time zone 'Asia/Jakarta')::date;
begin
  select r0.* into r from public.kostku_rentals r0 join public.kostku_invoices i0 on i0.rental_id=r0.id
    join public.kostku_payments x0 on x0.invoice_id=i0.id where x0.id=p_payment and r0.owner_id=uid for update of r0;
  if not found then raise exception 'Pembayaran tidak ditemukan' using errcode='42501'; end if;
  select * into i from public.kostku_invoices where rental_id=r.id for update;
  select * into x from public.kostku_payments where id=p_payment for update;
  if p_accept is null or x.status<>'pending' or i.status<>'unpaid' or r.status<>'awaiting_payment' then raise exception 'Pembayaran sudah diproses atau tidak berlaku'; end if;
  update public.kostku_payments set status=case when p_accept then 'verified' else 'rejected' end,reviewed_at=now() where id=x.id;
  if p_accept then
    update public.kostku_invoices set status='paid' where id=i.id;
    update public.kostku_rentals set status='active',starts_on=today,ends_on=(today+make_interval(months=>r.months))::date,updated_at=now() where id=r.id;
  end if;
end $$;

create function public.kostku_open_chat(p_catalog_id bigint) returns uuid
language plpgsql security definer set search_path='' as $$
declare uid uuid := auth.uid(); p public.kostku_properties%rowtype; tid uuid; n text;
begin
  select full_name into n from public.kostku_profiles where id=uid and role='tenant';
  if n is null then raise exception 'Akses penyewa diperlukan' using errcode='42501'; end if;
  select * into p from public.kostku_properties where catalog_id=p_catalog_id;
  if not found or p.deleted or not p.listed or p.owner_id=uid then raise exception 'Kost tidak tersedia'; end if;
  insert into public.kostku_chat_threads(property_id,tenant_id,owner_id,property_name,tenant_name)
    values(p.id,uid,p.owner_id,p.name,n) on conflict(property_id,tenant_id) do nothing returning id into tid;
  if tid is null then select id into tid from public.kostku_chat_threads where property_id=p.id and tenant_id=uid; end if;
  return tid;
end $$;

create function public.kostku_send_chat(p_thread uuid,p_body text) returns void
language plpgsql security definer set search_path='' as $$
declare uid uuid := auth.uid(); t public.kostku_chat_threads%rowtype;
begin
  select * into t from public.kostku_chat_threads where id=p_thread and uid in (tenant_id,owner_id) for update;
  if not found then raise exception 'Percakapan tidak ditemukan' using errcode='42501'; end if;
  if p_body is null or char_length(btrim(p_body)) not between 1 and 1000 then raise exception 'Pesan tidak valid'; end if;
  if exists(select 1 from public.kostku_chat_messages where thread_id=p_thread and sender_id=uid and created_at>now()-interval '1 second') then raise exception 'Tunggu sebelum mengirim lagi'; end if;
  insert into public.kostku_chat_messages(thread_id,sender_id,body) values(p_thread,uid,btrim(p_body));
end $$;

revoke all on function kostku_private.guard_rental_capacity() from public,anon,authenticated;
revoke all on function public.kostku_edit_tenant_profile(text,text,text),public.kostku_request_rental(bigint,integer,integer),public.kostku_change_rental(uuid,text),public.kostku_submit_payment(uuid,text,text),public.kostku_review_payment(uuid,boolean),public.kostku_open_chat(bigint),public.kostku_send_chat(uuid,text) from public,anon,authenticated;
grant execute on function public.kostku_edit_tenant_profile(text,text,text),public.kostku_request_rental(bigint,integer,integer),public.kostku_change_rental(uuid,text),public.kostku_submit_payment(uuid,text,text),public.kostku_review_payment(uuid,boolean),public.kostku_open_chat(bigint),public.kostku_send_chat(uuid,text) to authenticated;
commit;
