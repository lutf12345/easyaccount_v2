-- eazyAccounting: new users ask for a shop, and the app admin approves them.
-- Mirrors DemoShopAdmin (lib/features/admin/application/shop_admin.dart).
--
-- A new user signs up with Supabase Auth, confirms their email and calls
-- request_shop. Nothing in the app opens for them until a platform admin
-- calls approve_shop, which creates the shop and makes them its owner. The
-- admin can also register a shop for an email address; that person gets the
-- shop the first time they sign in with that address (claim_shop).
--
-- Being a platform admin gives no access to any shop's records.

-- ---------------------------------------------------------------------------
-- Platform admins. Added by hand in the SQL editor (see supabase/README.md);
-- no function or policy lets a client add one.
-- ---------------------------------------------------------------------------
create table public.platform_admins (
  user_id     uuid primary key references auth.users (id) on delete cascade,
  created_at  timestamptz not null default now()
);
alter table public.platform_admins enable row level security;
create policy platform_admins_select on public.platform_admins for select to authenticated
  using (user_id = auth.uid());

create or replace function public.is_platform_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.platform_admins a where a.user_id = auth.uid());
$$;

create or replace function public.require_platform_admin()
returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if not public.is_platform_admin() then
    raise exception 'Only the app admin can do this' using errcode = '42501';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Registrations
-- ---------------------------------------------------------------------------
create table public.shop_registrations (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid unique references auth.users (id) on delete set null,
  email            text not null unique check (email = lower(btrim(email)) and position('@' in email) > 1),
  owner_name       text not null check (length(btrim(owner_name)) between 1 and 120),
  phone            text not null check (phone ~ '^\+?[0-9][0-9 -]{6,18}$'),
  shop_name        text not null check (length(btrim(shop_name)) between 1 and 120),
  registration_no  text not null default '',
  address          text not null default '',
  status           text not null default 'pending' check (status in ('pending', 'approved', 'rejected', 'suspended')),
  reason           text not null default '',
  business_id      uuid unique references public.businesses (id) on delete set null,
  requested_at     timestamptz not null default now(),
  decided_at       timestamptz,
  decided_by       uuid references auth.users (id) on delete set null,
  updated_at       timestamptz not null default now(),
  check (status not in ('rejected', 'suspended') or length(btrim(reason)) > 0)
);
create index shop_registrations_status_idx on public.shop_registrations (status, requested_at desc);
create trigger shop_registrations_updated_at before update on public.shop_registrations
  for each row execute function public.set_updated_at();
create trigger audit_shop_registrations after insert or update or delete on public.shop_registrations
  for each row execute function public.audit_row();

alter table public.shop_registrations enable row level security;
-- Applicants see their own request; changes go through the functions below.
create policy shop_registrations_select on public.shop_registrations for select to authenticated
  using (user_id = auth.uid() or public.is_platform_admin());

-- A separate table, because shop owners may update their own businesses row.
create table public.suspended_shops (
  business_id   uuid primary key references public.businesses (id) on delete cascade,
  suspended_at  timestamptz not null default now()
);
alter table public.suspended_shops enable row level security;
-- No policies on purpose: only the functions below touch this table.

-- Nobody in a suspended shop is a member or holds a permission. Every policy
-- and posting function goes through these two.
create or replace function public.is_member(p_business_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.business_members m
    where m.business_id = p_business_id and m.user_id = auth.uid() and m.status = 'active'
      and not exists (select 1 from public.suspended_shops s where s.business_id = m.business_id)
  );
$$;

create or replace function public.has_permission(p_business_id uuid, p_permission text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.business_members m
    where m.business_id = p_business_id and m.user_id = auth.uid() and m.status = 'active'
      and not exists (select 1 from public.suspended_shops s where s.business_id = m.business_id)
      and (m.role = 'owner' or exists (
            select 1 from public.role_permissions rp
            where rp.business_id = m.business_id and rp.role = m.role and rp.permission = p_permission))
  );
$$;

-- ---------------------------------------------------------------------------
-- Creating the shop. Replaces create_business(), which let anyone who signed
-- up open a shop without approval.
-- ---------------------------------------------------------------------------
drop function public.create_business(text, text);

create or replace function public.create_registered_shop(p_registration_id uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  r public.shop_registrations;
  v_business_id uuid;
begin
  select * into r from public.shop_registrations where id = p_registration_id for update;
  if r.business_id is not null then return r.business_id; end if;
  if r.user_id is null then
    raise exception 'This registration has no user account' using errcode = '22023';
  end if;

  insert into public.profiles (id, full_name, phone) values (r.user_id, r.owner_name, r.phone)
  on conflict (id) do update set full_name = excluded.full_name, phone = excluded.phone;
  insert into public.businesses (name, registration_no, address, created_by)
  values (r.shop_name, nullif(r.registration_no, ''), nullif(r.address, ''), r.user_id)
  returning id into v_business_id;
  insert into public.business_settings (business_id) values (v_business_id);
  insert into public.branches (business_id, name, is_default) values (v_business_id, 'Main branch', true);
  insert into public.business_members (business_id, user_id, role) values (v_business_id, r.user_id, 'owner');
  perform public.seed_default_role_permissions(v_business_id);
  perform public.seed_default_accounts(v_business_id);

  update public.shop_registrations set business_id = v_business_id where id = r.id;
  return v_business_id;
end;
$$;
revoke execute on function public.create_registered_shop(uuid) from public, anon, authenticated;

-- The caller's email, only once they have proved it is theirs.
create or replace function public.require_verified_email()
returns text language plpgsql stable security definer set search_path = '' as $$
declare
  v_email text;
begin
  if auth.uid() is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  select lower(u.email) into v_email from auth.users u
  where u.id = auth.uid() and u.email_confirmed_at is not null;
  if v_email is null then
    raise exception 'Confirm your email address first' using errcode = '42501';
  end if;
  return v_email;
end;
$$;
revoke execute on function public.require_verified_email() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- For new users
-- ---------------------------------------------------------------------------

-- Asks for a shop. After a rejection the same person may ask again.
create or replace function public.request_shop(
  p_owner_name text, p_phone text, p_shop_name text, p_registration_no text default '', p_address text default '')
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_email text := public.require_verified_email();
  v_status text;
  v_id uuid;
begin
  perform pg_advisory_xact_lock(hashtextextended('shop:' || v_email, 0));
  select r.status into v_status from public.shop_registrations r
  where r.email = v_email or r.user_id = auth.uid()
  order by (r.status = 'rejected') limit 1;
  if v_status = 'pending' then
    raise exception 'This email already has a request waiting for approval' using errcode = '23505';
  elsif v_status in ('approved', 'suspended') then
    raise exception 'This email is already registered' using errcode = '23505';
  end if;

  delete from public.shop_registrations r
  where r.status = 'rejected' and (r.email = v_email or r.user_id = auth.uid());
  insert into public.shop_registrations (user_id, email, owner_name, phone, shop_name, registration_no, address)
  values (auth.uid(), v_email, btrim(p_owner_name), btrim(p_phone), btrim(p_shop_name),
          btrim(coalesce(p_registration_no, '')), btrim(coalesce(p_address, '')))
  returning id into v_id;
  return v_id;
end;
$$;

-- Called after sign-in. Gives the caller the shop the admin registered for
-- their email. Returns null when there is none.
create or replace function public.claim_shop()
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_email text := public.require_verified_email();
  v_id uuid;
begin
  update public.shop_registrations r set user_id = auth.uid()
  where r.email = v_email and r.user_id is null and r.status = 'approved' and r.business_id is null
  returning r.id into v_id;
  if v_id is null then return null; end if;
  return public.create_registered_shop(v_id);
end;
$$;

-- ---------------------------------------------------------------------------
-- For the admin
-- ---------------------------------------------------------------------------
create or replace function public.register_shop(
  p_email text, p_owner_name text, p_phone text, p_shop_name text,
  p_registration_no text default '', p_address text default '')
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_email text := lower(btrim(p_email));
  v_status text;
  v_id uuid;
begin
  perform public.require_platform_admin();
  perform pg_advisory_xact_lock(hashtextextended('shop:' || v_email, 0));
  select r.status into v_status from public.shop_registrations r where r.email = v_email;
  if v_status = 'pending' then
    raise exception 'This email has a request waiting. Approve that one instead' using errcode = '23505';
  elsif v_status in ('approved', 'suspended') then
    raise exception 'This email is already registered' using errcode = '23505';
  end if;

  delete from public.shop_registrations r where r.email = v_email and r.status = 'rejected';
  insert into public.shop_registrations (
    email, owner_name, phone, shop_name, registration_no, address, status, decided_at, decided_by)
  values (v_email, btrim(p_owner_name), btrim(p_phone), btrim(p_shop_name),
          btrim(coalesce(p_registration_no, '')), btrim(coalesce(p_address, '')), 'approved', now(), auth.uid())
  returning id into v_id;
  return v_id;
end;
$$;

-- Moves a registration from one status to another. Internal.
create or replace function public.decide_shop(p_id uuid, p_from text, p_to text, p_reason text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_business_id uuid;
begin
  perform public.require_platform_admin();
  if p_to in ('rejected', 'suspended') and coalesce(btrim(p_reason), '') = '' then
    raise exception 'Give a reason. The shop owner will see it' using errcode = '22023';
  end if;
  update public.shop_registrations r
  set status = p_to, reason = coalesce(btrim(p_reason), ''), decided_at = now(), decided_by = auth.uid()
  where r.id = p_id and r.status = p_from
  returning r.business_id into v_business_id;
  if not found then
    raise exception 'This registration has already changed. Refresh the list' using errcode = 'P0002';
  end if;
  return v_business_id;
end;
$$;
revoke execute on function public.decide_shop(uuid, text, text, text) from public, anon, authenticated;

create or replace function public.approve_shop(p_id uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
begin
  perform public.require_platform_admin();
  perform public.decide_shop(p_id, 'pending', 'approved', '');
  return public.create_registered_shop(p_id);
end;
$$;

create or replace function public.reject_shop(p_id uuid, p_reason text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public.require_platform_admin();
  perform public.decide_shop(p_id, 'pending', 'rejected', p_reason);
end;
$$;

create or replace function public.suspend_shop(p_id uuid, p_reason text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_business_id uuid;
begin
  perform public.require_platform_admin();
  v_business_id := public.decide_shop(p_id, 'approved', 'suspended', p_reason);
  if v_business_id is not null then
    insert into public.suspended_shops (business_id) values (v_business_id) on conflict do nothing;
  end if;
end;
$$;

create or replace function public.restore_shop(p_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_business_id uuid;
begin
  perform public.require_platform_admin();
  v_business_id := public.decide_shop(p_id, 'suspended', 'approved', '');
  delete from public.suspended_shops s where s.business_id = v_business_id;
end;
$$;
