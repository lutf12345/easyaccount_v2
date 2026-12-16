-- BurgerBoss M3: expenses. Categories mapped to expense accounts, expenses
-- paid now (cash / bank) or later (Accrued Expenses), paying an unpaid bill,
-- voiding with a reason, and receipt photos in a private storage bucket.

-- ---------------------------------------------------------------------------
-- 1. Expense categories: plain names a shop owner picks from. Built-in ones
--    carry a key so the app shows them in the user's language.
-- ---------------------------------------------------------------------------
create table public.expense_categories (
  id         uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  key        text check (key is null or key ~ '^[a-z_]{1,40}$'),
  name       text not null check (length(btrim(name)) between 1 and 60),
  icon       text not null default 'receipt' check (length(icon) <= 40),
  account_id uuid not null,
  is_active  boolean not null default true,
  sort       smallint not null default 100,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, name),
  unique (company_id, id),
  foreign key (company_id, account_id) references public.accounts (company_id, id) on delete restrict
);

create unique index expense_categories_key_idx on public.expense_categories (company_id, key) where key is not null;

create trigger expense_categories_set_updated_at
  before update on public.expense_categories
  for each row execute function public.set_updated_at();

-- A category posts to an expense account of the same company; the built-in
-- key is fixed.
create function public.expense_categories_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and (new.company_id <> old.company_id or new.key is distinct from old.key) then
    raise exception 'category_locked' using errcode = '42501';
  end if;
  if tg_op = 'INSERT' and new.key is not null and current_user in ('authenticated', 'anon') then
    raise exception 'category_locked' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.accounts a
    where a.id = new.account_id and a.company_id = new.company_id and a.type = 'expense'
  ) then
    raise exception 'category_account_invalid' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

create trigger expense_categories_guard
  before insert or update on public.expense_categories
  for each row execute function public.expense_categories_guard();

alter table public.expense_categories enable row level security;

create policy expense_categories_select on public.expense_categories
  for select to authenticated
  using (public.is_company_member(company_id));

create policy expense_categories_insert on public.expense_categories
  for insert to authenticated
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));

create policy expense_categories_update on public.expense_categories
  for update to authenticated
  using (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]))
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));

-- Internal: the built-in categories, mapped to the starter chart by code.
create function public.seed_expense_categories(p_company_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.expense_categories (company_id, key, name, icon, account_id, sort)
  select p_company_id, v.key, v.name, v.icon, a.id, v.sort
  from (values
    ('rent',          'Rent',                 'store',        '6100', 10),
    ('electricity',   'Electricity',          'bolt',         '6200', 20),
    ('water',         'Water',                'water',        '6210', 30),
    ('gas',           'Cooking gas',          'gas',          '6220', 40),
    ('internet',      'Internet and phone',   'wifi',         '6230', 50),
    ('wages',         'Staff wages',          'people',       '6010', 60),
    ('salaries',      'Staff salaries',       'badge',        '6000', 70),
    ('packaging',     'Packaging',            'takeout',      '6300', 80),
    ('repairs',       'Repairs',              'build',        '6400', 90),
    ('cleaning',      'Cleaning',             'cleaning',     '6410', 100),
    ('marketing',     'Advertising',          'campaign',     '6500', 110),
    ('delivery',      'Delivery',             'delivery',     '6700', 120),
    ('commission',    'Delivery app commission', 'percent',   '6710', 130),
    ('card_fees',     'Card and QR fees',     'card',         '6600', 140),
    ('bank_charges',  'Bank charges',         'bank',         '6610', 150),
    ('licences',      'Licences and permits', 'licence',      '6800', 160),
    ('insurance',     'Insurance',            'shield',       '6810', 170),
    ('misc',          'Other',                'receipt',      '6990', 999)
  ) as v (key, name, icon, code, sort)
  join public.accounts a on a.company_id = p_company_id and a.code = v.code and a.type = 'expense'
  on conflict do nothing;
$$;

revoke execute on function public.seed_expense_categories(uuid) from public, anon, authenticated;

select public.seed_expense_categories(c.id) from public.companies c;

create or replace function public.create_company(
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
  perform public.seed_payment_methods(v_company_id);
  perform public.seed_expense_categories(v_company_id);

  return v_company_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- 2. Expenses. Written only through the RPCs below.
-- ---------------------------------------------------------------------------
create type public.expense_status as enum ('paid', 'unpaid', 'voided');

create table public.expenses (
  id                   uuid primary key default gen_random_uuid(),
  company_id           uuid not null references public.companies (id) on delete cascade,
  expense_date         date not null,
  category_id          uuid not null,
  amount               numeric(18, 2) not null check (amount > 0),
  status               public.expense_status not null,
  -- The cash or bank account it was paid from; null while unpaid.
  paid_from_account_id uuid,
  paid_date            date,
  payee                text check (payee is null or length(payee) <= 100),
  note                 text check (note is null or length(note) <= 300),
  -- Storage path in the 'receipts' bucket: <company_id>/<file>.
  receipt_path         text check (receipt_path is null or length(receipt_path) <= 300),
  journal_entry_id     uuid references public.journal_entries (id),
  payment_entry_id     uuid references public.journal_entries (id),
  void_reason          text check (void_reason is null or length(void_reason) <= 300),
  voided_at            timestamptz,
  created_by           uuid not null references auth.users (id),
  created_at           timestamptz not null default now(),
  foreign key (company_id, category_id) references public.expense_categories (company_id, id),
  foreign key (company_id, paid_from_account_id) references public.accounts (company_id, id)
);

create index expenses_company_date_idx on public.expenses (company_id, expense_date desc, created_at desc);

alter table public.expenses enable row level security;

create policy expenses_select on public.expenses
  for select to authenticated
  using (public.is_company_member(company_id));

-- Internal: the expense's company if the caller may record expenses there.
create function public.expense_writer_check(p_company_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.has_company_role(p_company_id, array['owner', 'accountant']::public.member_role[]) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
end;
$$;

revoke execute on function public.expense_writer_check(uuid) from public, anon, authenticated;

-- Internal: raises unless the account is an active cash/bank account of the company.
create function public.require_cash_account(p_company_id uuid, p_account_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.accounts a
    where a.id = p_account_id and a.company_id = p_company_id and a.is_cash and a.is_active
  ) then
    raise exception 'invalid_cash_account' using errcode = 'P0001';
  end if;
end;
$$;

revoke execute on function public.require_cash_account(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- record_expense(): paid now  → Dr expense account / Cr cash or bank;
--                   not paid  → Dr expense account / Cr Accrued Expenses.
-- Returns the expense id.
-- ---------------------------------------------------------------------------
create function public.record_expense(
  p_company_id           uuid,
  p_date                 date,
  p_category_id          uuid,
  p_amount               numeric,
  p_paid_from_account_id uuid,
  p_payee                text default null,
  p_note                 text default null,
  p_receipt_path         text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_category public.expense_categories;
  v_credit   uuid;
  v_id       uuid := gen_random_uuid();
  v_entry    uuid;
  v_desc     text;
begin
  perform public.expense_writer_check(p_company_id);
  if p_amount is null or p_amount <= 0 or p_amount <> round(p_amount, 2) then
    raise exception 'invalid_amount' using errcode = 'P0001';
  end if;
  select * into v_category
  from public.expense_categories c
  where c.id = p_category_id and c.company_id = p_company_id and c.is_active;
  if not found then
    raise exception 'invalid_category' using errcode = 'P0001';
  end if;
  if p_receipt_path is not null and split_part(p_receipt_path, '/', 1) <> p_company_id::text then
    raise exception 'invalid_receipt' using errcode = 'P0001';
  end if;

  if p_paid_from_account_id is null then
    v_credit := public.system_account(p_company_id, 'accrued');
  else
    perform public.require_cash_account(p_company_id, p_paid_from_account_id);
    v_credit := p_paid_from_account_id;
  end if;

  v_desc := left(v_category.name || coalesce(' – ' || nullif(btrim(p_payee), ''), '')
                 || coalesce(': ' || nullif(btrim(p_note), ''), ''), 500);

  insert into public.expenses (
    id, company_id, expense_date, category_id, amount, status, paid_from_account_id, paid_date,
    payee, note, receipt_path, created_by
  )
  values (
    v_id, p_company_id, p_date, p_category_id, p_amount,
    case when p_paid_from_account_id is null then 'unpaid' else 'paid' end::public.expense_status,
    p_paid_from_account_id,
    case when p_paid_from_account_id is null then null else p_date end,
    nullif(btrim(p_payee), ''), nullif(btrim(p_note), ''), p_receipt_path, auth.uid()
  );

  v_entry := public.post_system_entry(
    p_company_id, p_date, v_desc, 'expense', v_id,
    jsonb_build_array(
      jsonb_build_object('account_id', v_category.account_id, 'amount', p_amount),
      jsonb_build_object('account_id', v_credit, 'amount', -p_amount)
    )
  );
  update public.expenses set journal_entry_id = v_entry where id = v_id;
  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- pay_expense(): pays an unpaid bill. Dr Accrued Expenses / Cr cash or bank.
-- ---------------------------------------------------------------------------
create function public.pay_expense(p_expense_id uuid, p_paid_from_account_id uuid, p_date date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_exp   public.expenses;
  v_entry uuid;
begin
  select * into v_exp from public.expenses where id = p_expense_id for update;
  if not found then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  perform public.expense_writer_check(v_exp.company_id);
  if v_exp.status <> 'unpaid' then
    raise exception 'expense_not_unpaid' using errcode = 'P0001';
  end if;
  if p_date < v_exp.expense_date then
    raise exception 'payment_before_expense' using errcode = 'P0001';
  end if;
  perform public.require_cash_account(v_exp.company_id, p_paid_from_account_id);

  v_entry := public.post_system_entry(
    v_exp.company_id, p_date,
    left('Payment: ' || (select e.description from public.journal_entries e where e.id = v_exp.journal_entry_id), 500),
    'expense', v_exp.id,
    jsonb_build_array(
      jsonb_build_object('account_id', public.system_account(v_exp.company_id, 'accrued'), 'amount', v_exp.amount),
      jsonb_build_object('account_id', p_paid_from_account_id, 'amount', -v_exp.amount)
    )
  );
  update public.expenses
  set status = 'paid', paid_from_account_id = p_paid_from_account_id, paid_date = p_date, payment_entry_id = v_entry
  where id = p_expense_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- void_expense(): cancels an expense recorded by mistake. Posts the opposite
-- of each of its entries on p_date and keeps the record (with the reason)
-- for the audit trail.
-- ---------------------------------------------------------------------------
create function public.void_expense(p_expense_id uuid, p_date date, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_exp   public.expenses;
  v_entry uuid;
begin
  select * into v_exp from public.expenses where id = p_expense_id for update;
  if not found then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  perform public.expense_writer_check(v_exp.company_id);
  if v_exp.status = 'voided' then
    raise exception 'expense_voided' using errcode = 'P0001';
  end if;
  if nullif(btrim(p_reason), '') is null then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  if p_date < coalesce(v_exp.paid_date, v_exp.expense_date) then
    raise exception 'reversal_before_original' using errcode = 'P0001';
  end if;

  foreach v_entry in array array_remove(array[v_exp.journal_entry_id, v_exp.payment_entry_id], null) loop
    perform public.post_system_entry(
      v_exp.company_id, p_date,
      left('Void: ' || e.description, 500),
      'expense', v_exp.id,
      (select jsonb_agg(jsonb_build_object('account_id', l.account_id, 'amount', l.credit - l.debit) order by l.line_no)
       from public.journal_lines l where l.entry_id = v_entry)
    )
    from public.journal_entries e where e.id = v_entry;
  end loop;

  update public.expenses
  set status = 'voided', void_reason = btrim(p_reason), voided_at = now()
  where id = p_expense_id;
end;
$$;

revoke execute on function public.record_expense(uuid, date, uuid, numeric, uuid, text, text, text) from public, anon;
revoke execute on function public.pay_expense(uuid, uuid, date) from public, anon;
revoke execute on function public.void_expense(uuid, date, text) from public, anon;
grant execute on function public.record_expense(uuid, date, uuid, numeric, uuid, text, text, text) to authenticated;
grant execute on function public.pay_expense(uuid, uuid, date) to authenticated;
grant execute on function public.void_expense(uuid, date, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Entries that belong to a record (expense, sale, stock) are undone from
--    that record, never reversed on their own from the journal.
-- ---------------------------------------------------------------------------
create or replace function public.reverse_journal_entry(p_entry_id uuid, p_entry_date date)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_entry public.journal_entries;
  v_id    uuid;
begin
  select * into v_entry from public.journal_entries where id = p_entry_id;
  if not found
     or not public.has_company_role(v_entry.company_id, array['owner', 'accountant']::public.member_role[]) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if v_entry.status <> 'posted' then
    raise exception 'entry_not_posted' using errcode = 'P0001';
  end if;
  if v_entry.entry_type in ('reversing', 'closing')
     or v_entry.source_type in ('sale', 'sale_cogs', 'expense', 'stock_purchase', 'stock_adjustment') then
    raise exception 'entry_not_reversible' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.journal_entries r where r.reversal_of = p_entry_id) then
    raise exception 'already_reversed' using errcode = 'P0001';
  end if;
  if p_entry_date < v_entry.entry_date then
    raise exception 'reversal_before_original' using errcode = 'P0001';
  end if;

  insert into public.journal_entries
    (company_id, entry_date, description, reference, entry_type, reversal_of, created_by)
  values (
    v_entry.company_id,
    p_entry_date,
    left('Reversal of JE-' || lpad(v_entry.entry_no::text, 4, '0') || ': ' || v_entry.description, 500),
    v_entry.reference,
    'reversing',
    v_entry.id,
    auth.uid()
  )
  returning id into v_id;

  insert into public.journal_lines (company_id, entry_id, line_no, account_id, debit, credit, memo)
  select l.company_id, v_id, l.line_no, l.account_id, l.credit, l.debit, l.memo
  from public.journal_lines l
  where l.entry_id = p_entry_id;

  perform public.post_entry_internal(v_id);
  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. Receipt photos: private bucket, one folder per company. Members read;
--    people who record expenses upload. No updates or deletes from the app,
--    so a receipt stays with its expense.
-- ---------------------------------------------------------------------------
-- Folder names that aren't a uuid simply don't match (no cast error).
create function public.try_uuid(p_text text)
returns uuid
language plpgsql
immutable
set search_path = ''
as $$
begin
  return p_text::uuid;
exception when others then
  return null;
end;
$$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('receipts', 'receipts', false, 5242880, array['image/jpeg', 'image/png', 'image/webp', 'image/heic'])
on conflict (id) do nothing;

create policy receipts_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'receipts'
    and public.is_company_member(public.try_uuid((storage.foldername(name))[1]))
  );

create policy receipts_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'receipts'
    and public.has_company_role(public.try_uuid((storage.foldername(name))[1]), array['owner', 'accountant']::public.member_role[])
  );
