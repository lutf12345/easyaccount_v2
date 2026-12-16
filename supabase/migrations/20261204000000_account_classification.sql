-- BurgerBoss M1: account classification for the study-guide statement formats,
-- a global account template library, the burger-shop starter chart, T-account
-- particulars on the ledger and a direct-method cash flow statement.
--
-- Decision D4: test data is wiped. Auth users stay and go through company
-- setup again on their next login.

-- ---------------------------------------------------------------------------
-- 1. Wipe test data. Posted entries are guarded against deletes, and
--    journal_lines → accounts is ON DELETE RESTRICT, so delete in order.
-- ---------------------------------------------------------------------------
alter table public.journal_lines   disable trigger journal_lines_guard;
alter table public.journal_entries disable trigger journal_entries_guard;

delete from public.journal_lines;
delete from public.journal_entries;
delete from public.companies;   -- cascades to members, accounts, fiscal years

alter table public.journal_lines   enable trigger journal_lines_guard;
alter table public.journal_entries enable trigger journal_entries_guard;

-- ---------------------------------------------------------------------------
-- 2. Sub-types and cash flow activities
-- ---------------------------------------------------------------------------
create type public.account_subtype as enum (
  -- asset
  'current_asset', 'non_current_asset', 'intangible_asset', 'long_term_investment',
  -- liability
  'current_liability', 'non_current_liability',
  -- equity
  'capital', 'drawings', 'income_summary', 'share_capital', 'reserve', 'retained_earnings', 'dividends',
  -- revenue
  'sales', 'sales_contra', 'other_income',
  -- expense
  'cost_of_sales', 'operating_expense', 'finance_cost', 'tax_expense'
);

create type public.cash_flow_activity as enum ('operating', 'investing', 'financing');

-- The account type a sub-type belongs to.
create function public.account_subtype_type(p_subtype public.account_subtype)
returns public.account_type
language sql
immutable
set search_path = ''
as $$
  select case
    when p_subtype in ('current_asset', 'non_current_asset', 'intangible_asset', 'long_term_investment')
      then 'asset'
    when p_subtype in ('current_liability', 'non_current_liability')
      then 'liability'
    when p_subtype in ('capital', 'drawings', 'income_summary', 'share_capital', 'reserve',
                       'retained_earnings', 'dividends')
      then 'equity'
    when p_subtype in ('sales', 'sales_contra', 'other_income')
      then 'revenue'
    else 'expense'
  end::public.account_type;
$$;

-- Cash flow section for an account: the override, else derived from the sub-type.
create function public.account_cash_flow_activity(
  p_subtype  public.account_subtype,
  p_override public.cash_flow_activity
)
returns public.cash_flow_activity
language sql
immutable
set search_path = ''
as $$
  select coalesce(p_override, case
    when p_subtype in ('non_current_asset', 'intangible_asset', 'long_term_investment')
      then 'investing'
    when p_subtype in ('non_current_liability', 'capital', 'drawings', 'share_capital', 'dividends')
      then 'financing'
    else 'operating'
  end::public.cash_flow_activity);
$$;

alter table public.accounts
  add column subtype            public.account_subtype not null,
  add column is_cash            boolean not null default false,
  add column cash_flow_activity public.cash_flow_activity,
  add column system_key         text check (system_key is null or system_key ~ '^[a-z_]{1,40}$'),
  add constraint accounts_subtype_matches_type
    check (public.account_subtype_type(subtype) = type),
  add constraint accounts_cash_is_current_asset
    check (not is_cash or subtype = 'current_asset');

comment on column public.accounts.is_cash is
  'Cash and cash equivalents: the accounts the cash flow statement explains.';
comment on column public.accounts.cash_flow_activity is
  'Override of the cash flow section; null derives it from subtype.';
comment on column public.accounts.system_key is
  'Stable handle the app and RPCs use to find an account (cash_drawer, sales, cogs, …).';

create unique index accounts_company_system_key_idx
  on public.accounts (company_id, system_key) where system_key is not null;

-- System accounts: only seeding (security definer, not the API roles) sets
-- system_key; their classification is fixed and they can't be deactivated or
-- deleted. Name, code and description stay editable.
create function public.accounts_guard_system()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_api boolean := current_user in ('authenticated', 'anon');
begin
  if tg_op = 'INSERT' then
    if v_api and new.system_key is not null then
      raise exception 'system_key_reserved' using errcode = '42501';
    end if;
    return new;
  end if;

  if tg_op = 'DELETE' then
    if old.system_key is not null and v_api then
      raise exception 'system_account' using errcode = 'P0001';
    end if;
    return old;
  end if;

  if v_api and new.system_key is distinct from old.system_key then
    raise exception 'system_key_reserved' using errcode = '42501';
  end if;
  if old.system_key is not null and v_api and (
       new.type <> old.type
       or new.subtype <> old.subtype
       or new.normal_balance <> old.normal_balance
       or new.is_cash <> old.is_cash
       or not new.is_active
     ) then
    raise exception 'system_account' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

create trigger accounts_guard_system
  before insert or update or delete on public.accounts
  for each row execute function public.accounts_guard_system();

-- ---------------------------------------------------------------------------
-- 3. Account template library: every account from the course reference lists,
--    classified. Global and read-only; "Add account" picks from it.
-- ---------------------------------------------------------------------------
create table public.account_templates (
  id                 smallint generated always as identity primary key,
  name               text not null unique,
  type               public.account_type not null,
  subtype            public.account_subtype not null,
  normal_balance     public.balance_side not null,
  is_cash            boolean not null default false,
  cash_flow_activity public.cash_flow_activity,
  check (public.account_subtype_type(subtype) = type)
);

alter table public.account_templates enable row level security;

create policy account_templates_select on public.account_templates
  for select to authenticated
  using (true);

-- side: 'd' / 'c'; null = the type's natural side. cf: cash flow override.
insert into public.account_templates (name, type, subtype, normal_balance, is_cash, cash_flow_activity)
select v.name,
       public.account_subtype_type(v.subtype::public.account_subtype),
       v.subtype::public.account_subtype,
       coalesce(
         case v.side when 'd' then 'debit' when 'c' then 'credit' end,
         case when public.account_subtype_type(v.subtype::public.account_subtype) in ('asset', 'expense')
              then 'debit' else 'credit' end
       )::public.balance_side,
       v.cash,
       v.cf::public.cash_flow_activity
from (values
  -- Current assets
  ('Cash on hand',                         'current_asset', null, true,  null),
  ('Petty cash',                           'current_asset', null, true,  null),
  ('Cash float',                           'current_asset', null, true,  null),
  ('Bank account',                         'current_asset', null, true,  null),
  ('Savings account',                      'current_asset', null, true,  null),
  ('Trade debtors',                        'current_asset', null, false, null),
  ('Accounts receivable',                  'current_asset', null, false, null),
  ('Allowance for doubtful debts',         'current_asset', 'c',  false, null),
  ('Inventory',                            'current_asset', null, false, null),
  ('Raw materials',                        'current_asset', null, false, null),
  ('Work-in-progress',                     'current_asset', null, false, null),
  ('Finished goods',                       'current_asset', null, false, null),
  ('Prepaid rent',                         'current_asset', null, false, null),
  ('Prepaid insurance',                    'current_asset', null, false, null),
  ('Prepaid expenses',                     'current_asset', null, false, null),
  ('Accrued income',                       'current_asset', null, false, null),
  ('Interest receivable',                  'current_asset', null, false, null),
  ('Rent receivable',                      'current_asset', null, false, null),
  ('VAT input',                            'current_asset', null, false, null),
  ('Short-term investments',               'current_asset', null, false, 'investing'),
  ('Short-term deposits',                  'current_asset', null, false, 'investing'),
  ('Notes receivable',                     'current_asset', null, false, null),
  ('Bills receivable',                     'current_asset', null, false, null),
  ('Staff loans receivable',               'current_asset', null, false, null),
  ('Sundry debtors',                       'current_asset', null, false, null),
  ('Other receivables',                    'current_asset', null, false, null),
  ('Assets held for sale',                 'current_asset', null, false, 'investing'),
  -- Non-current tangible assets
  ('Land',                                 'non_current_asset', null, false, null),
  ('Buildings',                            'non_current_asset', null, false, null),
  ('Office buildings',                     'non_current_asset', null, false, null),
  ('Factory buildings',                    'non_current_asset', null, false, null),
  ('Warehouses',                           'non_current_asset', null, false, null),
  ('Machinery',                            'non_current_asset', null, false, null),
  ('Plant and equipment',                  'non_current_asset', null, false, null),
  ('Office equipment',                     'non_current_asset', null, false, null),
  ('Furniture',                            'non_current_asset', null, false, null),
  ('Fixtures and fittings',                'non_current_asset', null, false, null),
  ('Motor vehicles',                       'non_current_asset', null, false, null),
  ('Delivery vehicles',                    'non_current_asset', null, false, null),
  ('Trucks',                               'non_current_asset', null, false, null),
  ('Computers',                            'non_current_asset', null, false, null),
  ('Printers',                             'non_current_asset', null, false, null),
  ('Photocopiers',                         'non_current_asset', null, false, null),
  ('Tools',                                'non_current_asset', null, false, null),
  ('Production equipment',                 'non_current_asset', null, false, null),
  ('Shop fittings',                        'non_current_asset', null, false, null),
  ('Leasehold improvements',               'non_current_asset', null, false, null),
  ('Computer hardware',                    'non_current_asset', null, false, null),
  ('Security equipment',                   'non_current_asset', null, false, null),
  ('Air-conditioning equipment',           'non_current_asset', null, false, null),
  ('Generators',                           'non_current_asset', null, false, null),
  ('Construction in progress',             'non_current_asset', null, false, null),
  ('Accumulated depreciation',             'non_current_asset', 'c',  false, null),
  -- Other non-current assets
  ('Biological assets',                    'non_current_asset', null, false, null),
  ('Livestock',                            'non_current_asset', null, false, null),
  ('Crops',                                'non_current_asset', null, false, null),
  ('Timber plantations',                   'non_current_asset', null, false, null),
  ('Natural resources',                    'non_current_asset', null, false, null),
  ('Mineral resources',                    'non_current_asset', null, false, null),
  ('Deferred tax assets',                  'non_current_asset', null, false, 'operating'),
  ('Right-of-use assets',                  'non_current_asset', null, false, null),
  ('Long-term prepaid expenses',           'non_current_asset', null, false, 'operating'),
  ('Non-current receivables',              'non_current_asset', null, false, null),
  -- Intangible assets
  ('Goodwill',                             'intangible_asset', null, false, null),
  ('Patents',                              'intangible_asset', null, false, null),
  ('Trademarks',                           'intangible_asset', null, false, null),
  ('Copyrights',                           'intangible_asset', null, false, null),
  ('Brand names',                          'intangible_asset', null, false, null),
  ('Computer software',                    'intangible_asset', null, false, null),
  ('Software licences',                    'intangible_asset', null, false, null),
  ('Franchises',                           'intangible_asset', null, false, null),
  ('Intellectual property',                'intangible_asset', null, false, null),
  ('Development costs',                    'intangible_asset', null, false, null),
  ('Customer relationships',               'intangible_asset', null, false, null),
  ('Mining rights',                        'intangible_asset', null, false, null),
  ('Accumulated amortisation',             'intangible_asset', 'c',  false, null),
  -- Financial assets
  ('Long-term investments',                'long_term_investment', null, false, null),
  ('Shares in other companies',            'long_term_investment', null, false, null),
  ('Bonds',                                'long_term_investment', null, false, null),
  ('Investment in subsidiaries',           'long_term_investment', null, false, null),
  ('Investment in associates',             'long_term_investment', null, false, null),
  ('Long-term loans receivable',           'long_term_investment', null, false, null),
  ('Fixed deposits',                       'long_term_investment', null, false, null),
  ('Long-term financial deposits',         'long_term_investment', null, false, null),
  ('Other financial investments',          'long_term_investment', null, false, null),
  ('Investment property',                  'long_term_investment', null, false, null),
  -- Current liabilities
  ('Trade payables / accounts payable',    'current_liability', null, false, null),
  ('Creditors',                            'current_liability', null, false, null),
  ('Accrued expenses',                     'current_liability', null, false, null),
  ('Accrued salaries and wages',           'current_liability', null, false, null),
  ('Utilities payable',                    'current_liability', null, false, null),
  ('Rent payable',                         'current_liability', null, false, null),
  ('Interest payable',                     'current_liability', null, false, null),
  ('Taxes payable',                        'current_liability', null, false, null),
  ('Income tax payable',                   'current_liability', null, false, null),
  ('Sales tax payable',                    'current_liability', null, false, null),
  ('VAT / GST payable',                    'current_liability', null, false, null),
  ('EPF payable',                          'current_liability', null, false, null),
  ('SOCSO payable',                        'current_liability', null, false, null),
  ('EIS payable',                          'current_liability', null, false, null),
  ('Unearned revenue',                     'current_liability', null, false, null),
  ('Customer deposits',                    'current_liability', null, false, null),
  ('Short-term loans',                     'current_liability', null, false, 'financing'),
  ('Bank overdraft',                       'current_liability', null, false, 'financing'),
  ('Current portion of long-term loan',    'current_liability', null, false, 'financing'),
  ('Notes payable (short-term)',           'current_liability', null, false, 'financing'),
  ('Bills payable',                        'current_liability', null, false, null),
  ('Dividend payable',                     'current_liability', null, false, 'financing'),
  ('Warranty provision',                   'current_liability', null, false, null),
  ('Provision for legal claims',           'current_liability', null, false, null),
  ('Other provisions',                     'current_liability', null, false, null),
  ('Lease liabilities (current portion)',  'current_liability', null, false, 'financing'),
  -- Non-current liabilities
  ('Long-term loans',                      'non_current_liability', null, false, null),
  ('Bank loans (non-current)',             'non_current_liability', null, false, null),
  ('Notes payable (long-term)',            'non_current_liability', null, false, null),
  ('Debentures',                           'non_current_liability', null, false, null),
  ('Bonds payable',                        'non_current_liability', null, false, null),
  ('Lease liabilities (non-current)',      'non_current_liability', null, false, null),
  ('Deferred tax liabilities',             'non_current_liability', null, false, 'operating'),
  ('Retirement benefit obligations',       'non_current_liability', null, false, 'operating'),
  ('Employee benefit liabilities',         'non_current_liability', null, false, 'operating'),
  ('Non-current provisions',               'non_current_liability', null, false, 'operating'),
  ('Other non-current liabilities',        'non_current_liability', null, false, null),
  -- Equity
  ('Owner''s capital',                     'capital', null, false, null),
  ('Capital contributed',                  'capital', null, false, null),
  ('Additional capital',                   'capital', null, false, null),
  ('Opening capital',                      'capital', null, false, null),
  ('Closing capital',                      'capital', null, false, null),
  ('Drawings',                             'drawings', 'd', false, null),
  ('Owner''s withdrawals',                 'drawings', 'd', false, null),
  ('Income summary',                       'income_summary', null, false, null),
  ('Retained earnings',                    'retained_earnings', null, false, null),
  ('Accumulated profits',                  'retained_earnings', null, false, null),
  ('Current year profit',                  'retained_earnings', null, false, null),
  ('Current year loss',                    'retained_earnings', 'd', false, null),
  ('Share capital',                        'share_capital', null, false, null),
  ('Ordinary share capital',               'share_capital', null, false, null),
  ('Preference share capital',             'share_capital', null, false, null),
  ('Share premium',                        'share_capital', null, false, null),
  ('Additional paid-in capital',           'share_capital', null, false, null),
  ('Treasury shares',                      'share_capital', 'd', false, null),
  ('Reserves',                             'reserve', null, false, null),
  ('General reserve',                      'reserve', null, false, null),
  ('Revaluation reserve',                  'reserve', null, false, null),
  ('Retained earnings reserve',            'reserve', null, false, null),
  ('Other comprehensive income reserve',   'reserve', null, false, null),
  ('Non-controlling interests',            'reserve', null, false, null),
  ('Dividends',                            'dividends', 'd', false, null),
  -- Revenue (not in the reference lists; the usual textbook set)
  ('Sales',                                'sales', null, false, null),
  ('Service revenue',                      'sales', null, false, null),
  ('Sales returns and allowances',         'sales_contra', 'd', false, null),
  ('Sales discounts',                      'sales_contra', 'd', false, null),
  ('Discount received',                    'other_income', null, false, null),
  ('Interest income',                      'other_income', null, false, null),
  ('Rent income',                          'other_income', null, false, null),
  ('Commission income',                    'other_income', null, false, null),
  ('Dividend income',                      'other_income', null, false, 'investing'),
  ('Gain on disposal of assets',           'other_income', null, false, 'investing'),
  ('Other income',                         'other_income', null, false, null),
  -- Cost of sales
  ('Cost of sales',                        'cost_of_sales', null, false, null),
  ('Purchases',                            'cost_of_sales', null, false, null),
  ('Purchase returns and allowances',      'cost_of_sales', 'c',  false, null),
  ('Carriage inward / freight-in',         'cost_of_sales', null, false, null),
  -- Operating expenses
  ('Salaries and wages',                   'operating_expense', null, false, null),
  ('Staff salaries',                       'operating_expense', null, false, null),
  ('Staff wages',                          'operating_expense', null, false, null),
  ('Overtime expenses',                    'operating_expense', null, false, null),
  ('Staff bonuses',                        'operating_expense', null, false, null),
  ('Employer EPF contributions',           'operating_expense', null, false, null),
  ('Employer SOCSO contributions',         'operating_expense', null, false, null),
  ('Staff welfare expenses',               'operating_expense', null, false, null),
  ('Staff training expenses',              'operating_expense', null, false, null),
  ('Rent expense',                         'operating_expense', null, false, null),
  ('Utilities expense',                    'operating_expense', null, false, null),
  ('Electricity expense',                  'operating_expense', null, false, null),
  ('Water expense',                        'operating_expense', null, false, null),
  ('Telephone expense',                    'operating_expense', null, false, null),
  ('Internet expense',                     'operating_expense', null, false, null),
  ('Insurance expense',                    'operating_expense', null, false, null),
  ('Prepaid insurance expense (portion used)', 'operating_expense', null, false, null),
  ('Advertising expense',                  'operating_expense', null, false, null),
  ('Marketing expense',                    'operating_expense', null, false, null),
  ('Printing and stationery',              'operating_expense', null, false, null),
  ('Office supplies',                      'operating_expense', null, false, null),
  ('Postage and courier',                  'operating_expense', null, false, null),
  ('Repairs and maintenance',              'operating_expense', null, false, null),
  ('Cleaning expense',                     'operating_expense', null, false, null),
  ('Security expense',                     'operating_expense', null, false, null),
  ('Transportation expense',               'operating_expense', null, false, null),
  ('Delivery expense / carriage outward',  'operating_expense', null, false, null),
  ('Fuel expense',                         'operating_expense', null, false, null),
  ('Motor vehicle expenses',               'operating_expense', null, false, null),
  ('Depreciation expense',                 'operating_expense', null, false, null),
  ('Bad debts expense',                    'operating_expense', null, false, null),
  ('Allowance for doubtful debts expense', 'operating_expense', null, false, null),
  ('Bank charges',                         'operating_expense', null, false, null),
  ('Discount allowed',                     'operating_expense', null, false, null),
  ('Loss on disposal of assets',           'operating_expense', null, false, null),
  ('Entertainment expense',                'operating_expense', null, false, null),
  ('Travelling expense',                   'operating_expense', null, false, null),
  ('Professional fees',                    'operating_expense', null, false, null),
  ('Audit fees',                           'operating_expense', null, false, null),
  ('Legal fees',                           'operating_expense', null, false, null),
  ('Accounting fees',                      'operating_expense', null, false, null),
  ('Licences and permits expense',         'operating_expense', null, false, null),
  ('Taxes expense',                        'operating_expense', null, false, null),
  ('Miscellaneous expenses',               'operating_expense', null, false, null),
  ('Subscriptions expense',                'operating_expense', null, false, null),
  ('Packaging expenses',                   'operating_expense', null, false, null),
  ('Commission expense',                   'operating_expense', null, false, null),
  ('Merchant / card processing fees',      'operating_expense', null, false, null),
  ('Inventory shrinkage / stock loss',     'operating_expense', null, false, null),
  ('Research and development expense',     'operating_expense', null, false, null),
  ('Amortisation expense',                 'operating_expense', null, false, null),
  ('Impairment loss',                      'operating_expense', null, false, null),
  ('Donation expense',                     'operating_expense', null, false, null),
  ('Franchise fees expense',               'operating_expense', null, false, null),
  ('Property tax / assessment expense',    'operating_expense', null, false, null),
  -- Finance costs and tax
  ('Interest expense',                     'finance_cost', null, false, null),
  ('Loan interest expense',                'finance_cost', null, false, null),
  ('Income tax expense',                   'tax_expense', null, false, null)
) as v (name, subtype, side, cash, cf);

-- ---------------------------------------------------------------------------
-- 4. Burger-shop starter chart (sole proprietor, perpetual inventory)
-- ---------------------------------------------------------------------------
create or replace function public.seed_default_accounts(p_company_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.accounts (
    company_id, code, name, type, subtype, normal_balance, is_cash, cash_flow_activity, system_key, description
  )
  select p_company_id,
         v.code,
         v.name,
         public.account_subtype_type(v.subtype::public.account_subtype),
         v.subtype::public.account_subtype,
         coalesce(
           case v.side when 'd' then 'debit' when 'c' then 'credit' end,
           case when public.account_subtype_type(v.subtype::public.account_subtype) in ('asset', 'expense')
                then 'debit' else 'credit' end
         )::public.balance_side,
         v.cash,
         v.cf::public.cash_flow_activity,
         v.key,
         v.hint
  from (values
    -- code, name, subtype, side, cash, cash flow, system key, plain-language hint
    ('1000', 'Cash on Hand',                         'current_asset', null, true,  null, 'cash_drawer',  'Money in the cash drawer'),
    ('1010', 'Cash Float',                           'current_asset', null, true,  null, null,           'Small change kept in the drawer at the start of each shift'),
    ('1020', 'Petty Cash',                           'current_asset', null, true,  null, null,           'Small cash kept for minor shop purchases'),
    ('1100', 'Bank Account',                         'current_asset', null, true,  null, 'bank',         'Money in the shop''s bank account, including DuitNow QR payments'),
    ('1110', 'Card Settlement Receivable',           'current_asset', null, false, null, 'card_clearing','Card sales not yet paid out to the bank'),
    ('1200', 'Trade Receivables',                    'current_asset', null, false, null, 'receivables',  'Customers who owe the shop money'),
    ('1210', 'Allowance for Doubtful Debts',         'current_asset', 'c',  false, null, null,           'Part of customer debts that may never be paid'),
    ('1300', 'Inventory - Ingredients',              'current_asset', null, false, null, 'inventory',    'Value of buns, patties, cheese, sauces and other ingredients in stock'),
    ('1310', 'Inventory - Packaging',                'current_asset', null, false, null, 'inventory_packaging', 'Value of boxes, wrappers, cups and bags in stock'),
    ('1400', 'Prepaid Rent',                         'current_asset', null, false, null, null,           'Rent paid in advance for future months'),
    ('1410', 'Prepaid Insurance',                    'current_asset', null, false, null, null,           'Insurance paid in advance'),
    ('1420', 'Deposits Paid',                        'current_asset', null, false, null, null,           'Rent and utility deposits'),
    ('1500', 'Kitchen Equipment',                    'non_current_asset', null, false, null, null,       'Griddles, fryers, fridges, freezers'),
    ('1510', 'Accumulated Depreciation - Kitchen Equipment', 'non_current_asset', 'c', false, null, null, 'Wear and tear recorded on kitchen equipment so far'),
    ('1600', 'Furniture and Shop Fittings',          'non_current_asset', null, false, null, null,       'Tables, chairs, counters, signboards'),
    ('1610', 'Accumulated Depreciation - Furniture and Shop Fittings', 'non_current_asset', 'c', false, null, null, 'Wear and tear recorded on furniture and fittings so far'),
    ('1700', 'Motor Vehicles',                       'non_current_asset', null, false, null, null,       'Delivery motorcycles, vans'),
    ('1710', 'Accumulated Depreciation - Motor Vehicles', 'non_current_asset', 'c', false, null, null,   'Wear and tear recorded on vehicles so far'),
    ('1800', 'Computer and POS Hardware',            'non_current_asset', null, false, null, null,       'POS terminal, tablet, receipt printer'),
    ('1810', 'Accumulated Depreciation - Computer and POS Hardware', 'non_current_asset', 'c', false, null, null, 'Wear and tear recorded on computers and POS so far'),
    ('1850', 'Leasehold Improvements',               'non_current_asset', null, false, null, null,       'Renovation of the rented shop'),
    ('1860', 'Accumulated Depreciation - Leasehold Improvements', 'non_current_asset', 'c', false, null, null, 'Wear and tear recorded on renovation so far'),
    ('2000', 'Trade Payables',                       'current_liability', null, false, null, 'payables', 'Money the shop owes suppliers'),
    ('2100', 'Accrued Expenses',                     'current_liability', null, false, null, 'accrued',  'Bills received or used but not paid yet'),
    ('2110', 'Accrued Salaries and Wages',           'current_liability', null, false, null, null,       'Staff pay earned but not paid yet'),
    ('2200', 'EPF Payable',                          'current_liability', null, false, null, null,       'EPF contributions to pay to KWSP'),
    ('2210', 'SOCSO Payable',                        'current_liability', null, false, null, null,       'SOCSO contributions to pay to PERKESO'),
    ('2220', 'EIS Payable',                          'current_liability', null, false, null, null,       'EIS contributions to pay to PERKESO'),
    ('2300', 'Customer Deposits',                    'current_liability', null, false, null, null,       'Advance payments for catering or bulk orders not yet delivered'),
    ('2400', 'Short-term Loans',                     'current_liability', null, false, 'financing', null, 'Loans to repay within 12 months'),
    ('2500', 'Bank Loan',                            'non_current_liability', null, false, null, null,   'Loans repaid over more than 12 months'),
    ('3000', 'Capital',                              'capital', null, false, null, 'capital',            'Money and assets the owner put into the business'),
    ('3100', 'Drawings',                             'drawings', 'd', false, null, 'drawings',           'Money or stock the owner took out for personal use'),
    ('3900', 'Income Summary',                       'income_summary', null, false, null, 'income_summary', 'Used only by year-end closing'),
    ('4000', 'Sales',                                'sales', null, false, null, 'sales',                'Food and drink sold to customers'),
    ('4010', 'Sales Returns and Refunds',            'sales_contra', 'd', false, null, 'sales_returns',  'Money given back to customers'),
    ('4020', 'Sales Discounts',                      'sales_contra', 'd', false, null, 'sales_discount', 'Discounts and promotions given at the counter'),
    ('4900', 'Discount Received',                    'other_income', null, false, null, null,            'Discounts suppliers gave the shop'),
    ('4910', 'Interest Income',                      'other_income', null, false, null, null,            'Interest earned from the bank'),
    ('4990', 'Other Income',                         'other_income', null, false, null, null,            'Income not from selling food, e.g. selling used cooking oil'),
    ('5000', 'Cost of Sales',                        'cost_of_sales', null, false, null, 'cogs',         'Cost of ingredients and packaging in the food sold'),
    ('6000', 'Staff Salaries',                       'operating_expense', null, false, null, null,       'Monthly pay of full-time staff'),
    ('6010', 'Staff Wages',                          'operating_expense', null, false, null, null,       'Daily or hourly pay of part-time staff'),
    ('6020', 'Overtime Expenses',                    'operating_expense', null, false, null, null,       'Overtime pay'),
    ('6030', 'Employer EPF Contributions',           'operating_expense', null, false, null, null,       'The shop''s share of staff EPF'),
    ('6040', 'Employer SOCSO and EIS Contributions', 'operating_expense', null, false, null, null,       'The shop''s share of staff SOCSO and EIS'),
    ('6100', 'Rent Expense',                         'operating_expense', null, false, null, null,       'Shop or stall rent'),
    ('6200', 'Electricity Expense',                  'operating_expense', null, false, null, null,       'TNB bill'),
    ('6210', 'Water Expense',                        'operating_expense', null, false, null, null,       'Water bill'),
    ('6220', 'Gas Expense',                          'operating_expense', null, false, null, null,       'Cooking gas'),
    ('6230', 'Internet and Telephone Expense',       'operating_expense', null, false, null, null,       'Internet, phone and mobile data'),
    ('6300', 'Packaging Expenses',                   'operating_expense', null, false, null, null,       'Packaging not tracked as stock'),
    ('6400', 'Repairs and Maintenance',              'operating_expense', null, false, null, null,       'Fixing and servicing equipment and the shop'),
    ('6410', 'Cleaning Expense',                     'operating_expense', null, false, null, null,       'Cleaning supplies and services, pest control'),
    ('6500', 'Advertising and Marketing',            'operating_expense', null, false, null, null,       'Social media ads, flyers, banners, promotions'),
    ('6600', 'Merchant / Card Processing Fees',      'operating_expense', null, false, null, 'merchant_fees', 'Fees charged on card and QR payments'),
    ('6610', 'Bank Charges',                         'operating_expense', null, false, null, null,       'Bank service charges'),
    ('6700', 'Delivery Expense',                     'operating_expense', null, false, null, null,       'Cost of delivering orders to customers'),
    ('6710', 'Commission Expense',                   'operating_expense', null, false, null, null,       'Commission charged by delivery platforms'),
    ('6800', 'Licences and Permits Expense',         'operating_expense', null, false, null, null,       'Council licence, signboard and food handler permits'),
    ('6810', 'Insurance Expense',                    'operating_expense', null, false, null, null,       'Insurance used up for the period'),
    ('6900', 'Depreciation Expense',                 'operating_expense', null, false, null, null,       'Wear and tear of equipment for the period'),
    ('6910', 'Inventory Shrinkage / Stock Loss',     'operating_expense', null, false, null, 'shrinkage', 'Stock spoiled, expired, wasted or missing'),
    ('6920', 'Discount Allowed',                     'operating_expense', null, false, null, null,       'Discount for customers who pay what they owe early'),
    ('6930', 'Bad Debts Expense',                    'operating_expense', null, false, null, null,       'Customer debts that will never be paid'),
    ('6990', 'Miscellaneous Expenses',               'operating_expense', null, false, null, null,       'Small costs that fit nowhere else'),
    ('8000', 'Interest Expense',                     'finance_cost', null, false, null, null,            'Interest on loans')
  ) as v (code, name, subtype, side, cash, cf, key, hint);
$$;

revoke execute on function public.seed_default_accounts(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 5. trial_balance(): also returns classification (return type changes, so
--    drop and recreate). Logic unchanged from phase 4.
-- ---------------------------------------------------------------------------
drop function public.trial_balance(uuid, date, boolean, boolean);

create function public.trial_balance(
  p_company_id        uuid,
  p_as_of             date,
  p_include_adjusting boolean default true,
  p_include_closing   boolean default true
)
returns table (
  account_id         uuid,
  code               text,
  name               text,
  type               public.account_type,
  subtype            public.account_subtype,
  normal_balance     public.balance_side,
  is_cash            boolean,
  cash_flow_activity public.cash_flow_activity,
  total_debit        numeric,
  total_credit       numeric,
  balance            numeric
)
language sql
stable
security invoker
set search_path = ''
as $$
  with year_start as (
    select coalesce(
      (select f.start_date
       from public.fiscal_years f
       where f.company_id = p_company_id and p_as_of between f.start_date and f.end_date),
      'infinity'::date
    ) as d
  )
  select a.id,
         a.code,
         a.name,
         a.type,
         a.subtype,
         a.normal_balance,
         a.is_cash,
         public.account_cash_flow_activity(a.subtype, a.cash_flow_activity),
         sum(l.debit),
         sum(l.credit),
         sum(l.debit - l.credit)
  from public.accounts a
  join public.journal_lines l on l.account_id = a.id
  join public.journal_entries e on e.id = l.entry_id
  cross join year_start y
  where a.company_id = p_company_id
    and e.status = 'posted'
    and e.entry_date <= p_as_of
    and (p_include_adjusting or e.entry_type <> 'adjusting' or e.entry_date < y.d)
    and (p_include_closing or e.entry_type <> 'closing' or e.entry_date < y.d)
  group by a.id
  order by a.code;
$$;

revoke execute on function public.trial_balance(uuid, date, boolean, boolean) from public, anon;
grant execute on function public.trial_balance(uuid, date, boolean, boolean) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. account_ledger(): each line also carries the T-account "particulars":
--    the accounts on the other side of the same entry.
-- ---------------------------------------------------------------------------
create or replace function public.account_ledger(p_account_id uuid, p_from date, p_to date)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  with posted as (
    select e.id as entry_id,
           e.entry_no,
           e.entry_date,
           e.description,
           e.reference,
           e.entry_type,
           l.line_no,
           l.debit,
           l.credit
    from public.journal_lines l
    join public.journal_entries e on e.id = l.entry_id
    where l.account_id = p_account_id
      and e.status = 'posted'
      and e.entry_date <= p_to
  ),
  running as (
    select p.*,
           sum(p.debit - p.credit) over (
             order by p.entry_date, p.entry_no, p.line_no
             rows between unbounded preceding and current row
           ) as balance
    from posted p
  )
  select jsonb_build_object(
    'opening_balance', coalesce((select sum(p.debit - p.credit) from posted p where p.entry_date < p_from), 0),
    'closing_balance', coalesce((select sum(p.debit - p.credit) from posted p), 0),
    'lines', coalesce((
      select jsonb_agg(
               jsonb_build_object(
                 'entry_id', r.entry_id,
                 'entry_no', r.entry_no,
                 'entry_date', r.entry_date,
                 'description', r.description,
                 'reference', r.reference,
                 'entry_type', r.entry_type,
                 'debit', r.debit,
                 'credit', r.credit,
                 'balance', r.balance,
                 'contra_accounts', (
                   select coalesce(jsonb_agg(distinct a.name), '[]'::jsonb)
                   from public.journal_lines o
                   join public.accounts a on a.id = o.account_id
                   where o.entry_id = r.entry_id
                     and o.account_id <> p_account_id
                     and (case when r.debit > 0 then o.credit > 0 else o.debit > 0 end)
                 )
               )
               order by r.entry_date, r.entry_no, r.line_no
             )
      from running r
      where r.entry_date >= p_from
    ), '[]'::jsonb)
  );
$$;

-- ---------------------------------------------------------------------------
-- 7. cash_flow_statement(): direct method. For every posted entry in the
--    period that touches a cash account, each non-cash line's (credit − debit)
--    is the cash it brought in (+) or paid out (−). Those amounts add up to
--    the entry's net cash change exactly, so mixed entries split correctly and
--    transfers between cash accounts drop out.
-- Returns {"opening_cash", "closing_cash", "lines": [{account_id, code, name,
--   subtype, activity, amount}]}.
-- ---------------------------------------------------------------------------
create function public.cash_flow_statement(p_company_id uuid, p_from date, p_to date)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  with cash_entries as (
    select distinct l.entry_id
    from public.journal_lines l
    join public.journal_entries e on e.id = l.entry_id
    join public.accounts a on a.id = l.account_id
    where e.company_id = p_company_id
      and e.status = 'posted'
      and e.entry_date between p_from and p_to
      and a.is_cash
  ),
  flows as (
    select a.id, a.code, a.name, a.subtype,
           public.account_cash_flow_activity(a.subtype, a.cash_flow_activity) as activity,
           sum(l.credit - l.debit) as amount
    from public.journal_lines l
    join cash_entries c on c.entry_id = l.entry_id
    join public.accounts a on a.id = l.account_id
    where not a.is_cash
    group by a.id
    having sum(l.credit - l.debit) <> 0
  ),
  cash_balance as (
    select coalesce(sum(l.debit - l.credit) filter (where e.entry_date < p_from), 0) as opening,
           coalesce(sum(l.debit - l.credit), 0) as closing
    from public.journal_lines l
    join public.journal_entries e on e.id = l.entry_id
    join public.accounts a on a.id = l.account_id
    where e.company_id = p_company_id
      and e.status = 'posted'
      and e.entry_date <= p_to
      and a.is_cash
  )
  select jsonb_build_object(
    'opening_cash', b.opening,
    'closing_cash', b.closing,
    'lines', coalesce((
      select jsonb_agg(
               jsonb_build_object(
                 'account_id', f.id,
                 'code', f.code,
                 'name', f.name,
                 'subtype', f.subtype,
                 'activity', f.activity,
                 'amount', f.amount
               )
               order by f.code
             )
      from flows f
    ), '[]'::jsonb)
  )
  from cash_balance b;
$$;

revoke execute on function public.cash_flow_statement(uuid, date, date) from public, anon;
grant execute on function public.cash_flow_statement(uuid, date, date) to authenticated;
