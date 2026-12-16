-- Admin approval: a system admin decides who may use the app.
--
-- Every account has a status in public.profiles:
--   pending   new sign-ups; can sign in but see only "waiting for approval"
--   active    approved; the app works as before
--   disabled  blocked by an admin; can sign in but see only "account disabled"
--
-- The block is in the database: is_company_member(), has_company_role() and
-- can() are false for anyone who isn't active, and every read policy and RPC
-- goes through one of them. Joining or creating a shop is refused too.
--
-- Admins are a flag on the profile, separate from the shop roles. Set the
-- first one by hand after applying this migration:
--   update public.profiles set is_admin = true, status = 'active'
--   where email = 'you@example.com';
--
-- Supabase setting: turn off Authentication → Sign In / Providers → Email →
-- "Confirm email". Admin approval replaces the confirmation email.

-- ---------------------------------------------------------------------------
-- 1. Profiles.
-- ---------------------------------------------------------------------------
create type public.account_status as enum ('pending', 'active', 'disabled');

create table public.profiles (
  user_id           uuid primary key references auth.users (id) on delete cascade,
  email             text,
  full_name         text,
  status            public.account_status not null default 'pending',
  is_admin          boolean not null default false,
  -- Why the account was disabled; shown to the user.
  status_reason     text check (status_reason is null or length(status_reason) <= 300),
  status_changed_by uuid references auth.users (id) on delete set null,
  status_changed_at timestamptz,
  created_at        timestamptz not null default now()
);

create index profiles_status_idx on public.profiles (status, created_at desc);

alter table public.profiles enable row level security;

-- ---------------------------------------------------------------------------
-- 2. Helpers.
-- ---------------------------------------------------------------------------
create or replace function public.is_active()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.user_id = (select auth.uid()) and p.status = 'active'
  );
$$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.user_id = (select auth.uid()) and p.status = 'active' and p.is_admin
  );
$$;

revoke execute on function public.is_active() from public, anon;
revoke execute on function public.is_admin() from public, anon;
grant execute on function public.is_active() to authenticated;
grant execute on function public.is_admin() to authenticated;

-- Changes go through the admin RPCs only: no insert/update/delete policies.
create policy profiles_select on public.profiles
  for select to authenticated
  using (user_id = (select auth.uid()) or public.is_admin());

-- ---------------------------------------------------------------------------
-- 3. A profile for every new account, and the email kept in step.
-- ---------------------------------------------------------------------------
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (user_id, email, full_name, created_at)
  values (new.id, new.email, nullif(btrim(new.raw_user_meta_data ->> 'full_name'), ''), coalesce(new.created_at, now()))
  on conflict (user_id) do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create function public.handle_user_email_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.profiles set email = new.email where user_id = new.id;
  return new;
end;
$$;

create trigger on_auth_user_email_changed
  after update of email on auth.users
  for each row when (new.email is distinct from old.email)
  execute function public.handle_user_email_change();

revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.handle_user_email_change() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 4. Existing accounts. Anyone who confirmed their email or already belongs
--    to a shop keeps working (active). Accounts that never confirmed and
--    have no shop wait for the admin (pending).
-- ---------------------------------------------------------------------------
insert into public.profiles (user_id, email, full_name, status, status_changed_at, created_at)
select
  u.id,
  u.email,
  nullif(btrim(u.raw_user_meta_data ->> 'full_name'), ''),
  case
    when u.email_confirmed_at is not null
      or exists (select 1 from public.company_members m where m.user_id = u.id)
    then 'active'::public.account_status
    else 'pending'::public.account_status
  end,
  now(),
  coalesce(u.created_at, now())
from auth.users u
on conflict (user_id) do nothing;

-- ---------------------------------------------------------------------------
-- 5. Enforcement: membership checks are false unless the caller is active.
--    Same bodies as before, plus is_active().
-- ---------------------------------------------------------------------------
create or replace function public.is_company_member(p_company_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active() and exists (
    select 1
    from public.company_members m
    where m.company_id = p_company_id
      and m.user_id = (select auth.uid())
  );
$$;

create or replace function public.has_company_role(p_company_id uuid, p_roles public.member_role[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active() and exists (
    select 1
    from public.company_members m
    where m.company_id = p_company_id
      and m.user_id = (select auth.uid())
      and m.role = any (p_roles)
  );
$$;

create or replace function public.can(p_company_id uuid, p_action text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_role text;
begin
  if not public.is_active() then
    return false;
  end if;
  select m.role::text into v_role
  from public.company_members m
  where m.company_id = p_company_id and m.user_id = auth.uid();
  if v_role is null then
    return false;
  end if;
  return v_role = any (case p_action
    when 'books'     then array['owner', 'accountant']
    when 'sell'      then array['owner', 'manager', 'accountant', 'cashier']
    when 'undo_sale' then array['owner', 'manager', 'accountant']
    when 'expenses'  then array['owner', 'manager', 'accountant']
    when 'pay'       then array['owner', 'manager', 'accountant']
    when 'stock'     then array['owner', 'manager', 'accountant', 'inventory_staff']
    when 'menu'      then array['owner', 'manager', 'accountant']
    when 'audit'     then array['owner', 'manager', 'accountant']
    when 'members'   then array['owner']
    else array[]::text[]
  end);
end;
$$;

-- Creating or joining a shop: create_company() and accept_invite() add the
-- caller to company_members, so one trigger covers both. Inserts made
-- without a signed-in user (SQL editor, seeding) are not checked.
create function public.require_active_member()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is not null and new.user_id = (select auth.uid()) and not public.is_active() then
    raise exception 'account_not_active' using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke execute on function public.require_active_member() from public, anon, authenticated;

create trigger require_active_member
  before insert on public.company_members
  for each row execute function public.require_active_member();

-- ---------------------------------------------------------------------------
-- 6. Admin log: who approved, disabled or made whom an admin.
-- ---------------------------------------------------------------------------
create table public.admin_audit_logs (
  id           uuid primary key default gen_random_uuid(),
  actor_id     uuid references auth.users (id) on delete set null,
  actor_email  text,
  target_id    uuid references auth.users (id) on delete set null,
  target_email text,
  -- user_approved, user_disabled, user_enabled, admin_granted, admin_revoked
  action       text not null,
  reason       text,
  created_at   timestamptz not null default now()
);

create index admin_audit_logs_created_idx on public.admin_audit_logs (created_at desc);

alter table public.admin_audit_logs enable row level security;

create policy admin_audit_logs_select on public.admin_audit_logs
  for select to authenticated using (public.is_admin());

-- ---------------------------------------------------------------------------
-- 7. RPCs.
-- ---------------------------------------------------------------------------

-- my_account(): the caller's status for the app's gate. Creates a pending
-- profile if one is somehow missing.
create function public.my_account()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_p    public.profiles;
begin
  if v_user is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  select * into v_p from public.profiles where user_id = v_user;
  if not found then
    insert into public.profiles (user_id, email, full_name)
    select u.id, u.email, nullif(btrim(u.raw_user_meta_data ->> 'full_name'), '')
    from auth.users u where u.id = v_user
    on conflict (user_id) do nothing;
    select * into v_p from public.profiles where user_id = v_user;
  end if;
  return jsonb_build_object(
    'status', coalesce(v_p.status::text, 'pending'),
    'is_admin', coalesce(v_p.is_admin and v_p.status = 'active', false),
    'reason', v_p.status_reason
  );
end;
$$;

-- admin_list_users(): every account with its shop and role; newest first.
create function public.admin_list_users()
returns table (
  user_id           uuid,
  email             text,
  full_name         text,
  status            text,
  is_admin          boolean,
  status_reason     text,
  status_changed_at timestamptz,
  created_at        timestamptz,
  company_name      text,
  role              text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  return query
  select p.user_id, p.email, p.full_name, p.status::text, p.is_admin, p.status_reason,
         p.status_changed_at, p.created_at, c.name, m.role::text
  from public.profiles p
  left join public.company_members m on m.user_id = p.user_id
  left join public.companies c on c.id = m.company_id
  order by p.created_at desc;
end;
$$;

-- admin_set_status(): approve, disable or re-enable an account.
create function public.admin_set_status(p_user_id uuid, p_status text, p_reason text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old    public.profiles;
  v_reason text := nullif(btrim(p_reason), '');
  v_action text;
begin
  if not public.is_admin() then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'cannot_change_self' using errcode = 'P0001';
  end if;
  if p_status not in ('active', 'disabled') then
    raise exception 'invalid_status' using errcode = 'P0001';
  end if;
  select * into v_old from public.profiles where user_id = p_user_id for update;
  if not found then
    raise exception 'user_not_found' using errcode = 'P0001';
  end if;
  if v_old.status::text = p_status then
    return;
  end if;

  update public.profiles
  set status = p_status::public.account_status,
      status_reason = case when p_status = 'disabled' then left(v_reason, 300) end,
      status_changed_by = auth.uid(),
      status_changed_at = now()
  where user_id = p_user_id;

  v_action := case
    when p_status = 'disabled' then 'user_disabled'
    when v_old.status::text = 'pending' then 'user_approved'
    else 'user_enabled'
  end;
  insert into public.admin_audit_logs (actor_id, actor_email, target_id, target_email, action, reason)
  values (auth.uid(), (select u.email from auth.users u where u.id = auth.uid()),
          p_user_id, v_old.email, v_action, left(v_reason, 300));
end;
$$;

-- admin_set_admin(): make an active account an admin, or take it away.
-- Admins can't change themselves, so there is always at least one admin.
create function public.admin_set_admin(p_user_id uuid, p_value boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old public.profiles;
begin
  if not public.is_admin() then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'cannot_change_self' using errcode = 'P0001';
  end if;
  select * into v_old from public.profiles where user_id = p_user_id for update;
  if not found then
    raise exception 'user_not_found' using errcode = 'P0001';
  end if;
  if p_value and v_old.status <> 'active' then
    raise exception 'account_not_active' using errcode = 'P0001';
  end if;
  if v_old.is_admin = coalesce(p_value, false) then
    return;
  end if;

  update public.profiles set is_admin = coalesce(p_value, false) where user_id = p_user_id;

  insert into public.admin_audit_logs (actor_id, actor_email, target_id, target_email, action)
  values (auth.uid(), (select u.email from auth.users u where u.id = auth.uid()),
          p_user_id, v_old.email, case when p_value then 'admin_granted' else 'admin_revoked' end);
end;
$$;

revoke execute on function public.my_account() from public, anon;
revoke execute on function public.admin_list_users() from public, anon;
revoke execute on function public.admin_set_status(uuid, text, text) from public, anon;
revoke execute on function public.admin_set_admin(uuid, boolean) from public, anon;
grant execute on function public.my_account() to authenticated;
grant execute on function public.admin_list_users() to authenticated;
grant execute on function public.admin_set_status(uuid, text, text) to authenticated;
grant execute on function public.admin_set_admin(uuid, boolean) to authenticated;
