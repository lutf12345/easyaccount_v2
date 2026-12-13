-- eazyAccounting: businesses, members, roles and permissions.
-- docs/PLAN.md sections 3 and 4.1.
--
-- Every business table carries business_id and has RLS enabled. Policies use
-- is_member() / has_permission(), which are SECURITY DEFINER so they can read
-- business_members without recursing into its own policies.

create type public.member_role as enum ('owner', 'manager', 'cashier');

-- ---------------------------------------------------------------------------
-- Shared trigger: keep updated_at current
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------
create table public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  full_name   text not null default '',
  phone       text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table public.businesses (
  id                   uuid primary key default gen_random_uuid(),
  name                 text not null check (length(btrim(name)) between 1 and 120),
  registration_no      text,
  address              text,
  currency             char(3) not null default 'MYR' check (currency = 'MYR'),
  timezone             text not null default 'Asia/Kuala_Lumpur',
  sst_registration_no  text,
  created_by           uuid references auth.users (id),
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);

create table public.business_settings (
  business_id                 uuid primary key references public.businesses (id) on delete cascade,
  tax_enabled                 boolean not null default false,
  tax_rate                    numeric(5, 2) not null default 0 check (tax_rate between 0 and 100),
  prices_include_tax          boolean not null default false,
  cash_rounding_enabled       boolean not null default true,
  negative_stock_policy       text not null default 'warn' check (negative_stock_policy in ('warn', 'block')),
  financial_year_start_month  smallint not null default 1 check (financial_year_start_month between 1 and 12),
  created_at                  timestamptz not null default now(),
  updated_at                  timestamptz not null default now()
);

create table public.branches (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  name         text not null check (length(btrim(name)) > 0),
  address      text,
  is_default   boolean not null default false,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz
);
create unique index branches_one_default on public.branches (business_id) where is_default;
create index branches_business_idx on public.branches (business_id);

create table public.business_members (
  id                 uuid primary key default gen_random_uuid(),
  business_id        uuid not null references public.businesses (id) on delete cascade,
  user_id            uuid not null references auth.users (id) on delete cascade,
  role               public.member_role not null,
  status             text not null default 'active' check (status in ('active', 'suspended')),
  approval_pin_hash  text,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  unique (business_id, user_id)
);
create index business_members_user_idx on public.business_members (user_id);

-- Fixed catalogue; codes match lib/core/auth/permissions.dart.
create table public.permissions (
  code         text primary key,
  description  text not null,
  owner_only   boolean not null default false
);

insert into public.permissions (code, description, owner_only) values
  ('dashboard.view',          'View the dashboard',                false),
  ('sales.create',            'Record sales at the POS',           false),
  ('sales.view_all',          'View every cashier''s sales',       false),
  ('sales.void',              'Void sales',                        false),
  ('sales.refund',            'Refund sales',                      false),
  ('products.manage',         'Manage products and recipes',       false),
  ('inventory.manage',        'Manage stock',                      false),
  ('expenses.create',         'Record expenses',                   false),
  ('expenses.approve',        'Approve expenses',                  false),
  ('accounting.view',         'View the books',                    false),
  ('accounting.post_manual',  'Post manual journal entries',       false),
  ('reports.operational',     'View operational reports',          false),
  ('reports.financial',       'View financial reports',            false),
  ('employees.manage',        'Manage employees and attendance',   false),
  ('payroll.manage',          'Run payroll',                       false),
  ('suppliers.manage',        'Manage suppliers and purchasing',   false),
  ('settings.manage',         'Change business settings',          true),
  ('users.manage',            'Manage users and permissions',      true);

-- Grants for managers and cashiers. The owner implicitly has everything.
create table public.role_permissions (
  business_id  uuid not null references public.businesses (id) on delete cascade,
  role         public.member_role not null check (role <> 'owner'),
  permission   text not null references public.permissions (code),
  created_at   timestamptz not null default now(),
  primary key (business_id, role, permission)
);

create table public.invitations (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  email        text not null check (email = lower(btrim(email)) and position('@' in email) > 1),
  role         public.member_role not null check (role <> 'owner'),
  token_hash   text not null unique,
  invited_by   uuid not null references auth.users (id),
  expires_at   timestamptz not null default now() + interval '7 days',
  accepted_at  timestamptz,
  created_at   timestamptz not null default now()
);
create index invitations_business_idx on public.invitations (business_id);

create trigger profiles_updated_at          before update on public.profiles          for each row execute function public.set_updated_at();
create trigger businesses_updated_at        before update on public.businesses        for each row execute function public.set_updated_at();
create trigger business_settings_updated_at before update on public.business_settings for each row execute function public.set_updated_at();
create trigger branches_updated_at          before update on public.branches          for each row execute function public.set_updated_at();
create trigger business_members_updated_at  before update on public.business_members  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Authorization helpers
-- ---------------------------------------------------------------------------
create or replace function public.is_member(p_business_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.business_members m
    where m.business_id = p_business_id
      and m.user_id = auth.uid()
      and m.status = 'active'
  );
$$;

create or replace function public.has_permission(p_business_id uuid, p_permission text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.business_members m
    where m.business_id = p_business_id
      and m.user_id = auth.uid()
      and m.status = 'active'
      and (
        m.role = 'owner'
        or exists (
          select 1
          from public.role_permissions rp
          where rp.business_id = m.business_id
            and rp.role = m.role
            and rp.permission = p_permission
        )
      )
  );
$$;

-- Raises insufficient_privilege unless the caller holds the permission.
-- Used at the top of every RPC that changes data.
create or replace function public.require_permission(p_business_id uuid, p_permission text)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  if not public.has_permission(p_business_id, p_permission) then
    raise exception 'Permission % required', p_permission using errcode = '42501';
  end if;
end;
$$;

-- Default grants; mirrors defaultRolePermissions in lib/core/auth/permissions.dart.
create or replace function public.seed_default_role_permissions(p_business_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.role_permissions (business_id, role, permission)
  select p_business_id, g.role::public.member_role, g.permission
  from (values
    ('manager', 'dashboard.view'),
    ('manager', 'sales.create'),
    ('manager', 'sales.view_all'),
    ('manager', 'sales.void'),
    ('manager', 'sales.refund'),
    ('manager', 'products.manage'),
    ('manager', 'inventory.manage'),
    ('manager', 'expenses.create'),
    ('manager', 'reports.operational'),
    ('manager', 'employees.manage'),
    ('manager', 'suppliers.manage'),
    ('cashier', 'sales.create')
  ) as g (role, permission)
  on conflict do nothing;
$$;
revoke execute on function public.seed_default_role_permissions(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.profiles          enable row level security;
alter table public.businesses        enable row level security;
alter table public.business_settings enable row level security;
alter table public.branches          enable row level security;
alter table public.business_members  enable row level security;
alter table public.permissions       enable row level security;
alter table public.role_permissions  enable row level security;
alter table public.invitations       enable row level security;

-- Profiles: yourself, and people who share a business with you.
create policy profiles_select on public.profiles for select to authenticated
  using (
    id = auth.uid()
    or exists (
      select 1
      from public.business_members mine
      join public.business_members theirs on theirs.business_id = mine.business_id
      where mine.user_id = auth.uid() and mine.status = 'active'
        and theirs.user_id = profiles.id
    )
  );
create policy profiles_update on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- Businesses are created only through create_business().
create policy businesses_select on public.businesses for select to authenticated
  using (public.is_member(id));
create policy businesses_update on public.businesses for update to authenticated
  using (public.has_permission(id, 'settings.manage'))
  with check (public.has_permission(id, 'settings.manage'));

create policy business_settings_select on public.business_settings for select to authenticated
  using (public.is_member(business_id));
create policy business_settings_update on public.business_settings for update to authenticated
  using (public.has_permission(business_id, 'settings.manage'))
  with check (public.has_permission(business_id, 'settings.manage'));

create policy branches_select on public.branches for select to authenticated
  using (public.is_member(business_id));
create policy branches_insert on public.branches for insert to authenticated
  with check (public.has_permission(business_id, 'settings.manage'));
create policy branches_update on public.branches for update to authenticated
  using (public.has_permission(business_id, 'settings.manage'))
  with check (public.has_permission(business_id, 'settings.manage'));

-- Members: visible to colleagues; changed only through RPCs.
create policy business_members_select on public.business_members for select to authenticated
  using (public.is_member(business_id));

create policy permissions_select on public.permissions for select to authenticated
  using (true);

create policy role_permissions_select on public.role_permissions for select to authenticated
  using (public.is_member(business_id));
create policy role_permissions_insert on public.role_permissions for insert to authenticated
  with check (
    public.has_permission(business_id, 'users.manage')
    and not exists (
      select 1 from public.permissions p
      where p.code = role_permissions.permission and p.owner_only
    )
  );
create policy role_permissions_delete on public.role_permissions for delete to authenticated
  using (public.has_permission(business_id, 'users.manage'));

create policy invitations_select on public.invitations for select to authenticated
  using (public.has_permission(business_id, 'users.manage'));
