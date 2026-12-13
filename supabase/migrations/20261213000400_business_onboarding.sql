-- eazyAccounting: signing up a business, default chart of accounts, staff invites.
-- docs/PLAN.md sections 3, 5 and Phase 1.

-- Default chart of accounts. GENERATED rows: edit
-- lib/features/accounting/domain/default_chart.dart, run
-- `fvm dart run tool/gen_chart_sql.dart`, and paste the output here.
-- test/features/accounting/chart_sql_sync_test.dart checks they match.
create or replace function public.seed_default_accounts(p_business_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.accounts
    (business_id, code, name, type, subtype, normal_balance, cash_flow_category, is_system)
  select p_business_id, c.code, c.name, c.type::public.account_type, c.subtype,
         c.normal_balance::public.normal_balance, c.cash_flow_category, c.is_system
  from (values
    -- BEGIN GENERATED CHART
    ('1000', 'Cash on Hand', 'asset', 'current_asset', 'debit', 'cash', true),
    ('1010', 'Petty Cash', 'asset', 'current_asset', 'debit', 'cash', false),
    ('1020', 'Cash Float', 'asset', 'current_asset', 'debit', 'cash', false),
    ('1100', 'Bank Account', 'asset', 'current_asset', 'debit', 'cash', true),
    ('1110', 'Payment Clearing: Card', 'asset', 'current_asset', 'debit', 'operating', true),
    ('1120', 'Payment Clearing: DuitNow / e-Wallet', 'asset', 'current_asset', 'debit', 'operating', true),
    ('1200', 'Accounts Receivable', 'asset', 'current_asset', 'debit', 'operating', true),
    ('1300', 'Inventory: Food Ingredients', 'asset', 'current_asset', 'debit', 'operating', true),
    ('1310', 'Inventory: Beverages', 'asset', 'current_asset', 'debit', 'operating', false),
    ('1320', 'Inventory: Packaging', 'asset', 'current_asset', 'debit', 'operating', false),
    ('1400', 'Prepaid Rent', 'asset', 'current_asset', 'debit', 'operating', false),
    ('1410', 'Prepaid Expenses', 'asset', 'current_asset', 'debit', 'operating', false),
    ('1420', 'Deposits Paid', 'asset', 'current_asset', 'debit', 'operating', false),
    ('1500', 'Kitchen Equipment', 'asset', 'non_current_asset', 'debit', 'investing', false),
    ('1510', 'Furniture and Fittings', 'asset', 'non_current_asset', 'debit', 'investing', false),
    ('1520', 'Computers and POS Hardware', 'asset', 'non_current_asset', 'debit', 'investing', false),
    ('1530', 'Renovation and Leasehold Improvements', 'asset', 'non_current_asset', 'debit', 'investing', false),
    ('1540', 'Motor Vehicles', 'asset', 'non_current_asset', 'debit', 'investing', false),
    ('1590', 'Accumulated Depreciation', 'asset', 'contra_asset', 'credit', 'operating', true),
    ('2000', 'Accounts Payable', 'liability', 'current_liability', 'credit', 'operating', true),
    ('2100', 'Accrued Expenses', 'liability', 'current_liability', 'credit', 'operating', false),
    ('2110', 'Salaries Payable', 'liability', 'current_liability', 'credit', 'operating', true),
    ('2200', 'SST Payable', 'liability', 'current_liability', 'credit', 'operating', true),
    ('2210', 'Income Tax Payable', 'liability', 'current_liability', 'credit', 'operating', false),
    ('2300', 'EPF Payable', 'liability', 'current_liability', 'credit', 'operating', false),
    ('2310', 'SOCSO Payable', 'liability', 'current_liability', 'credit', 'operating', false),
    ('2320', 'EIS Payable', 'liability', 'current_liability', 'credit', 'operating', false),
    ('2400', 'Customer Deposits and Unearned Revenue', 'liability', 'current_liability', 'credit', 'operating', false),
    ('2500', 'Short-term Loans', 'liability', 'current_liability', 'credit', 'financing', false),
    ('2600', 'Long-term Loans', 'liability', 'non_current_liability', 'credit', 'financing', false),
    ('3000', 'Owner''s Capital', 'equity', 'equity', 'credit', 'financing', true),
    ('3100', 'Owner''s Drawings', 'equity', 'contra_equity', 'debit', 'financing', true),
    ('3200', 'Retained Earnings', 'equity', 'equity', 'credit', 'financing', true),
    ('3900', 'Opening Balance Equity', 'equity', 'equity', 'credit', 'financing', true),
    ('4000', 'Food Sales', 'revenue', 'operating_revenue', 'credit', 'operating', true),
    ('4100', 'Beverage Sales', 'revenue', 'operating_revenue', 'credit', 'operating', true),
    ('4200', 'Other Revenue', 'revenue', 'operating_revenue', 'credit', 'operating', false),
    ('4800', 'Sales Discounts', 'revenue', 'contra_revenue', 'debit', 'operating', true),
    ('4900', 'Sales Returns and Allowances', 'revenue', 'contra_revenue', 'debit', 'operating', true),
    ('5000', 'Cost of Goods Sold: Food', 'expense', 'cost_of_sales', 'debit', 'operating', true),
    ('5010', 'Cost of Goods Sold: Beverages', 'expense', 'cost_of_sales', 'debit', 'operating', true),
    ('5020', 'Cost of Goods Sold: Packaging', 'expense', 'cost_of_sales', 'debit', 'operating', false),
    ('5100', 'Inventory Waste and Spoilage', 'expense', 'cost_of_sales', 'debit', 'operating', true),
    ('5110', 'Inventory Shrinkage', 'expense', 'cost_of_sales', 'debit', 'operating', true),
    ('6000', 'Rent Expense', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6100', 'Electricity Expense', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6110', 'Water Expense', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6120', 'Gas Expense', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6130', 'Telephone and Internet', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6200', 'Salary Expense', 'expense', 'operating_expense', 'debit', 'operating', true),
    ('6210', 'Wages', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6220', 'Overtime Expense', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6230', 'Employer EPF Contributions', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6240', 'Employer SOCSO and EIS Contributions', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6250', 'Staff Welfare and Meals', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6300', 'Marketing and Advertising', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6400', 'Transportation and Delivery', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6410', 'Fuel', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6500', 'Repairs and Maintenance', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6510', 'Cleaning and Pest Control', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6600', 'Packaging Expense', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6700', 'Merchant and Card Processing Fees', 'expense', 'operating_expense', 'debit', 'operating', true),
    ('6710', 'Bank Charges', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6720', 'Delivery Platform Commission', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6800', 'Licences and Permits', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6810', 'Insurance', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6820', 'Professional and Accounting Fees', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6830', 'Printing and Stationery', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6840', 'Software Subscriptions', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6900', 'Depreciation Expense', 'expense', 'operating_expense', 'debit', 'operating', false),
    ('6990', 'Other Expenses', 'expense', 'operating_expense', 'debit', 'operating', true),
    ('7000', 'Other Income', 'revenue', 'other_income', 'credit', 'operating', false),
    ('7100', 'Interest Expense', 'expense', 'other_expense', 'debit', 'financing', false),
    ('7200', 'Rounding Adjustment', 'expense', 'other_expense', 'debit', 'operating', true)
    -- END GENERATED CHART
  ) as c (code, name, type, subtype, normal_balance, cash_flow_category, is_system)
  on conflict (business_id, code) do nothing;
$$;
revoke execute on function public.seed_default_accounts(uuid) from public, anon, authenticated;

-- Sign-up: the caller creates a business and becomes its owner.
create or replace function public.create_business(p_name text, p_owner_full_name text default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_business_id uuid;
begin
  if v_uid is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  if coalesce(btrim(p_name), '') = '' then
    raise exception 'Business name is required' using errcode = '22023';
  end if;

  insert into public.profiles (id, full_name)
  values (v_uid, coalesce(btrim(p_owner_full_name), ''))
  on conflict (id) do update
    set full_name = coalesce(nullif(btrim(excluded.full_name), ''), public.profiles.full_name);

  insert into public.businesses (name, created_by)
  values (btrim(p_name), v_uid)
  returning id into v_business_id;

  insert into public.business_settings (business_id) values (v_business_id);
  insert into public.branches (business_id, name, is_default) values (v_business_id, 'Main branch', true);
  insert into public.business_members (business_id, user_id, role) values (v_business_id, v_uid, 'owner');

  perform public.seed_default_role_permissions(v_business_id);
  perform public.seed_default_accounts(v_business_id);
  return v_business_id;
end;
$$;

-- Owner invites a manager or cashier by email. Returns the one-time token
-- to put in the invite link; only its SHA-256 hash is stored.
create or replace function public.invite_member(
  p_business_id uuid,
  p_email       text,
  p_role        public.member_role
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_token text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
begin
  perform public.require_permission(p_business_id, 'users.manage');
  if p_role = 'owner' then
    raise exception 'A business has one owner; invite a manager or cashier' using errcode = '22023';
  end if;

  insert into public.invitations (business_id, email, role, token_hash, invited_by)
  values (p_business_id, lower(btrim(p_email)), p_role,
          encode(sha256(convert_to(v_token, 'UTF8')), 'hex'), auth.uid());
  return v_token;
end;
$$;

-- The invited person, signed in with the invited email, accepts.
create or replace function public.accept_invitation(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_email text := lower(coalesce(auth.jwt() ->> 'email', ''));
  v_invite public.invitations;
begin
  if v_uid is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;

  select * into v_invite
  from public.invitations
  where token_hash = encode(sha256(convert_to(p_token, 'UTF8')), 'hex')
  for update;

  if not found or v_invite.accepted_at is not null or v_invite.expires_at < now() then
    raise exception 'This invitation is invalid or has expired' using errcode = '22023';
  end if;
  if v_invite.email <> v_email then
    raise exception 'This invitation was sent to a different email address' using errcode = '42501';
  end if;

  insert into public.profiles (id) values (v_uid) on conflict (id) do nothing;
  insert into public.business_members (business_id, user_id, role)
  values (v_invite.business_id, v_uid, v_invite.role)
  on conflict (business_id, user_id) do nothing;

  update public.invitations set accepted_at = now() where id = v_invite.id;
  return v_invite.business_id;
end;
$$;

-- Owner changes a member's role or suspends them. The owner row is fixed.
create or replace function public.update_member(
  p_business_id uuid,
  p_user_id     uuid,
  p_role        public.member_role,
  p_status      text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.require_permission(p_business_id, 'users.manage');
  if p_role = 'owner' then
    raise exception 'Ownership cannot be assigned here' using errcode = '22023';
  end if;
  if p_status not in ('active', 'suspended') then
    raise exception 'Unknown status %', p_status using errcode = '22023';
  end if;

  update public.business_members
  set role = p_role, status = p_status
  where business_id = p_business_id and user_id = p_user_id and role <> 'owner';
  if not found then
    raise exception 'Member not found (the owner cannot be changed)' using errcode = 'P0002';
  end if;
end;
$$;
