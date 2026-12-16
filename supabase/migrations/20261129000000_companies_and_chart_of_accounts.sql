-- Phase 1: companies, membership, chart of accounts.
--
-- Every business table carries company_id and is protected by RLS, so many
-- companies can share one database. For now each user belongs to exactly one
-- company (see company_members_one_company_per_user).

-- ---------------------------------------------------------------------------
-- The old single-entry table is replaced by double-entry journals (phase 2).
-- ---------------------------------------------------------------------------
drop table if exists public.transactions;

-- ---------------------------------------------------------------------------
-- Types
-- ---------------------------------------------------------------------------
create type public.member_role as enum ('owner', 'accountant', 'viewer');
create type public.account_type as enum ('asset', 'liability', 'equity', 'revenue', 'expense');
create type public.balance_side as enum ('debit', 'credit');

-- ---------------------------------------------------------------------------
-- Shared trigger: keep updated_at current
-- ---------------------------------------------------------------------------
create function public.set_updated_at()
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
-- Companies
-- ---------------------------------------------------------------------------
create table public.companies (
  id                      uuid primary key default gen_random_uuid(),
  name                    text not null check (length(btrim(name)) between 1 and 200),
  registration_no         text check (registration_no is null or length(registration_no) <= 50),
  currency                char(3) not null default 'MYR',
  fiscal_year_start_month smallint not null default 1 check (fiscal_year_start_month between 1 and 12),
  created_by              uuid not null references auth.users (id),
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now()
);

create trigger companies_set_updated_at
  before update on public.companies
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Company members (user ↔ company, with a role)
-- ---------------------------------------------------------------------------
create table public.company_members (
  company_id uuid not null references public.companies (id) on delete cascade,
  user_id    uuid not null references auth.users (id) on delete cascade,
  role       public.member_role not null default 'viewer',
  created_at timestamptz not null default now(),
  primary key (company_id, user_id)
);

-- One company per user for now. Drop this index to allow several.
create unique index company_members_one_company_per_user
  on public.company_members (user_id);

-- ---------------------------------------------------------------------------
-- Membership helpers for RLS.
-- SECURITY DEFINER so policies on company_members don't recurse into itself.
-- ---------------------------------------------------------------------------
create function public.is_company_member(p_company_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.company_members m
    where m.company_id = p_company_id
      and m.user_id = (select auth.uid())
  );
$$;

create function public.has_company_role(p_company_id uuid, p_roles public.member_role[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.company_members m
    where m.company_id = p_company_id
      and m.user_id = (select auth.uid())
      and m.role = any (p_roles)
  );
$$;

-- ---------------------------------------------------------------------------
-- Chart of accounts
-- ---------------------------------------------------------------------------
create table public.accounts (
  id             uuid primary key default gen_random_uuid(),
  company_id     uuid not null references public.companies (id) on delete cascade,
  code           text not null check (code ~ '^[0-9A-Za-z.-]{1,20}$'),
  name           text not null check (length(btrim(name)) between 1 and 200),
  type           public.account_type not null,
  -- Usually follows the type (asset/expense → debit, others → credit).
  -- The opposite side marks a contra account, e.g. Accumulated Depreciation, Drawings.
  normal_balance public.balance_side not null,
  description    text check (description is null or length(description) <= 500),
  is_active      boolean not null default true,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (company_id, code)
);

create index accounts_company_type_idx on public.accounts (company_id, type, code);

create trigger accounts_set_updated_at
  before update on public.accounts
  for each row execute function public.set_updated_at();

-- An account never moves to another company.
create function public.accounts_keep_company()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.company_id <> old.company_id then
    raise exception 'company_id cannot change' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger accounts_keep_company
  before update on public.accounts
  for each row execute function public.accounts_keep_company();

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------
alter table public.companies       enable row level security;
alter table public.company_members enable row level security;
alter table public.accounts        enable row level security;

-- Companies: members read; owners update. Created only through create_company().
create policy companies_select on public.companies
  for select to authenticated
  using (public.is_company_member(id));

create policy companies_update on public.companies
  for update to authenticated
  using (public.has_company_role(id, array['owner']::public.member_role[]))
  with check (public.has_company_role(id, array['owner']::public.member_role[]));

-- Members: see the other members of your company. Changes go through RPCs (later).
create policy company_members_select on public.company_members
  for select to authenticated
  using (public.is_company_member(company_id));

-- Accounts: members read; owners and accountants write.
create policy accounts_select on public.accounts
  for select to authenticated
  using (public.is_company_member(company_id));

create policy accounts_insert on public.accounts
  for insert to authenticated
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));

create policy accounts_update on public.accounts
  for update to authenticated
  using (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]))
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));

create policy accounts_delete on public.accounts
  for delete to authenticated
  using (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));

-- ---------------------------------------------------------------------------
-- Default chart of accounts (sole proprietor, trading + service).
-- Internal: called by create_company() only.
-- ---------------------------------------------------------------------------
create function public.seed_default_accounts(p_company_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.accounts (company_id, code, name, type, normal_balance)
  select p_company_id, v.code, v.name, v.type::public.account_type, v.side::public.balance_side
  from (values
    -- Assets
    ('1000', 'Cash in Hand',                              'asset',     'debit'),
    ('1010', 'Cash at Bank',                              'asset',     'debit'),
    ('1100', 'Accounts Receivable',                       'asset',     'debit'),
    ('1110', 'Allowance for Doubtful Debts',              'asset',     'credit'),
    ('1200', 'Inventory',                                 'asset',     'debit'),
    ('1300', 'Supplies',                                  'asset',     'debit'),
    ('1310', 'Prepaid Rent',                              'asset',     'debit'),
    ('1320', 'Prepaid Insurance',                         'asset',     'debit'),
    ('1500', 'Equipment',                                 'asset',     'debit'),
    ('1510', 'Accumulated Depreciation - Equipment',      'asset',     'credit'),
    ('1600', 'Furniture and Fittings',                    'asset',     'debit'),
    ('1610', 'Accumulated Depreciation - Furniture',      'asset',     'credit'),
    ('1700', 'Motor Vehicles',                            'asset',     'debit'),
    ('1710', 'Accumulated Depreciation - Motor Vehicles', 'asset',     'credit'),
    -- Liabilities
    ('2000', 'Accounts Payable',                          'liability', 'credit'),
    ('2100', 'Accrued Expenses',                          'liability', 'credit'),
    ('2200', 'Unearned Revenue',                          'liability', 'credit'),
    ('2500', 'Bank Loan',                                 'liability', 'credit'),
    -- Equity
    ('3000', 'Capital',                                   'equity',    'credit'),
    ('3100', 'Drawings',                                  'equity',    'debit'),
    ('3900', 'Income Summary',                            'equity',    'credit'),
    -- Revenue
    ('4000', 'Sales',                                     'revenue',   'credit'),
    ('4010', 'Sales Returns and Allowances',              'revenue',   'debit'),
    ('4020', 'Discount Allowed',                          'revenue',   'debit'),
    ('4100', 'Service Revenue',                           'revenue',   'credit'),
    ('4200', 'Discount Received',                         'revenue',   'credit'),
    ('4300', 'Interest Income',                           'revenue',   'credit'),
    -- Expenses
    ('5000', 'Purchases',                                 'expense',   'debit'),
    ('5010', 'Purchase Returns and Allowances',           'expense',   'credit'),
    ('5020', 'Carriage Inwards',                          'expense',   'debit'),
    ('5100', 'Cost of Goods Sold',                        'expense',   'debit'),
    ('6000', 'Salaries and Wages',                        'expense',   'debit'),
    ('6100', 'Rent Expense',                              'expense',   'debit'),
    ('6200', 'Utilities Expense',                         'expense',   'debit'),
    ('6300', 'Supplies Expense',                          'expense',   'debit'),
    ('6400', 'Insurance Expense',                         'expense',   'debit'),
    ('6500', 'Depreciation Expense',                      'expense',   'debit'),
    ('6600', 'Advertising Expense',                       'expense',   'debit'),
    ('6700', 'Bad Debts',                                 'expense',   'debit'),
    ('6800', 'Interest Expense',                          'expense',   'debit'),
    ('6900', 'Carriage Outwards',                         'expense',   'debit'),
    ('6990', 'Miscellaneous Expense',                     'expense',   'debit')
  ) as v (code, name, type, side);
$$;

revoke execute on function public.seed_default_accounts(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- create_company(): the signed-in user creates their company, becomes owner,
-- and gets the default chart of accounts. All or nothing.
-- ---------------------------------------------------------------------------
create function public.create_company(
  p_name                    text,
  p_registration_no         text default null,
  p_fiscal_year_start_month integer default 1
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id    uuid := auth.uid();
  v_company_id uuid;
begin
  if v_user_id is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;

  if exists (select 1 from public.company_members where user_id = v_user_id) then
    raise exception 'already_has_company' using errcode = 'P0001';
  end if;

  insert into public.companies (name, registration_no, fiscal_year_start_month, created_by)
  values (btrim(p_name), nullif(btrim(p_registration_no), ''), p_fiscal_year_start_month, v_user_id)
  returning id into v_company_id;

  insert into public.company_members (company_id, user_id, role)
  values (v_company_id, v_user_id, 'owner');

  perform public.seed_default_accounts(v_company_id);

  return v_company_id;
end;
$$;

revoke execute on function public.create_company(text, text, integer) from public, anon;
grant execute on function public.create_company(text, text, integer) to authenticated;
