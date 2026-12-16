-- BurgerBoss M2: shop setup. Payment methods, onboarding with opening
-- balances, owner money in / out, and per-period account activity for the
-- Home screen. Every automatic entry goes through post_system_entry() and is
-- tagged with where it came from.

-- ---------------------------------------------------------------------------
-- 1. Where an entry came from
-- ---------------------------------------------------------------------------
create type public.entry_source as enum (
  'manual',            -- typed in the general journal
  'opening',           -- onboarding opening balances
  'owner',             -- owner put money in / took money out
  'sale', 'sale_cogs', 'expense', 'stock_purchase', 'stock_adjustment'  -- later milestones
);

alter table public.journal_entries
  add column source_type public.entry_source not null default 'manual',
  add column source_id   uuid;

create index journal_entries_source_idx
  on public.journal_entries (company_id, source_type, source_id) where source_id is not null;

-- ---------------------------------------------------------------------------
-- 2. Onboarding flag. Existing companies count as set up.
-- ---------------------------------------------------------------------------
alter table public.companies add column onboarded_at timestamptz;
update public.companies set onboarded_at = now();

-- ---------------------------------------------------------------------------
-- 3. Payment methods: how customers pay, and which account the money lands in.
-- ---------------------------------------------------------------------------
create type public.payment_kind as enum ('cash', 'duitnow_qr', 'card', 'bank_transfer', 'ewallet');

create table public.payment_methods (
  id         uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  name       text not null check (length(btrim(name)) between 1 and 60),
  kind       public.payment_kind not null,
  account_id uuid not null,
  is_active  boolean not null default true,
  sort       smallint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, name),
  foreign key (company_id, account_id) references public.accounts (company_id, id) on delete restrict
);

create index payment_methods_company_idx on public.payment_methods (company_id, sort);

create trigger payment_methods_set_updated_at
  before update on public.payment_methods
  for each row execute function public.set_updated_at();

-- Money from a payment method must land in a current asset (cash, bank or a
-- clearing account), and a method never moves to another company.
create function public.payment_methods_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and new.company_id <> old.company_id then
    raise exception 'company_id cannot change' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.accounts a
    where a.id = new.account_id and a.company_id = new.company_id and a.subtype = 'current_asset'
  ) then
    raise exception 'payment_account_invalid' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

create trigger payment_methods_guard
  before insert or update on public.payment_methods
  for each row execute function public.payment_methods_guard();

alter table public.payment_methods enable row level security;

create policy payment_methods_select on public.payment_methods
  for select to authenticated
  using (public.is_company_member(company_id));

create policy payment_methods_insert on public.payment_methods
  for insert to authenticated
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));

create policy payment_methods_update on public.payment_methods
  for update to authenticated
  using (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]))
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));

-- Internal: the default methods, mapped through the accounts' system keys.
-- Cash and DuitNow QR start on; the rest are picked during onboarding.
create function public.seed_payment_methods(p_company_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.payment_methods (company_id, name, kind, account_id, is_active, sort)
  select p_company_id, v.name, v.kind::public.payment_kind, a.id, v.active, v.sort
  from (values
    ('Cash',          'cash',          'cash_drawer',   true,  1),
    ('DuitNow QR',    'duitnow_qr',    'bank',          true,  2),
    ('Card',          'card',          'card_clearing', false, 3),
    ('Bank transfer', 'bank_transfer', 'bank',          false, 4),
    ('E-wallet',      'ewallet',       'bank',          false, 5)
  ) as v (name, kind, key, active, sort)
  join public.accounts a on a.company_id = p_company_id and a.system_key = v.key
  on conflict (company_id, name) do nothing;
$$;

revoke execute on function public.seed_payment_methods(uuid) from public, anon, authenticated;

-- Companies created before this migration.
select public.seed_payment_methods(c.id) from public.companies c;

-- create_company(): unchanged signature; also seeds payment methods.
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

  return v_company_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. Internal: create and post one automatic entry from
--    [{"account_id": "...", "amount": n}] (debit-positive; zeros skipped).
--    Returns the entry id, or null if every amount is zero.
-- ---------------------------------------------------------------------------
create function public.post_system_entry(
  p_company_id  uuid,
  p_date        date,
  p_description text,
  p_source_type public.entry_source,
  p_source_id   uuid,
  p_lines       jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  if not exists (
    select 1 from jsonb_array_elements(p_lines) t (line) where (t.line ->> 'amount')::numeric <> 0
  ) then
    return null;
  end if;

  insert into public.journal_entries (company_id, entry_date, description, entry_type, source_type, source_id, created_by)
  values (p_company_id, p_date, btrim(p_description), 'general', p_source_type, p_source_id, auth.uid())
  returning id into v_id;

  insert into public.journal_lines (company_id, entry_id, line_no, account_id, debit, credit)
  select p_company_id,
         v_id,
         row_number() over (order by t.ord)::smallint,
         (t.line ->> 'account_id')::uuid,
         greatest((t.line ->> 'amount')::numeric, 0),
         greatest(-(t.line ->> 'amount')::numeric, 0)
  from jsonb_array_elements(p_lines) with ordinality as t (line, ord)
  where (t.line ->> 'amount')::numeric <> 0;

  perform public.post_entry_internal(v_id);
  return v_id;
end;
$$;

revoke execute on function public.post_system_entry(uuid, date, text, public.entry_source, uuid, jsonb)
  from public, anon, authenticated;

-- Internal: a company's account by system key.
create function public.system_account(p_company_id uuid, p_key text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select a.id from public.accounts a where a.company_id = p_company_id and a.system_key = p_key;
$$;

revoke execute on function public.system_account(uuid, text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 5. complete_onboarding(): once per company, by the owner.
--    p_payment_kinds: the methods the shop accepts (others are switched off).
--    p_balances: [{"account_id", "amount"}] for asset and liability accounts,
--    amount ≥ 0 on the account's normal side (a contra asset such as
--    accumulated depreciation is entered as a positive amount too).
--    The difference goes to Capital: what the owner has put in so far.
--    Returns the opening entry id, or null when every balance is zero.
-- ---------------------------------------------------------------------------
create function public.complete_onboarding(
  p_company_id    uuid,
  p_opening_date  date,
  p_payment_kinds text[],
  p_balances      jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_lines   jsonb;
  v_net     numeric;
  v_capital uuid;
  v_entry   uuid;
begin
  if not public.has_company_role(p_company_id, array['owner']::public.member_role[]) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;

  perform 1 from public.companies c where c.id = p_company_id and c.onboarded_at is null for update;
  if not found then
    raise exception 'already_onboarded' using errcode = 'P0001';
  end if;

  if p_balances is null or jsonb_typeof(p_balances) <> 'array' then
    raise exception 'invalid_balances' using errcode = 'P0001';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(p_balances) t (b)
    left join public.accounts a
      on a.id = (t.b ->> 'account_id')::uuid and a.company_id = p_company_id
    where a.id is null
       or a.type not in ('asset', 'liability')
       or coalesce((t.b ->> 'amount')::numeric, -1) < 0
  ) then
    raise exception 'invalid_balances' using errcode = 'P0001';
  end if;

  update public.payment_methods
  set is_active = kind::text = any (coalesce(p_payment_kinds, '{}'))
  where company_id = p_company_id;

  -- Debit-positive amounts; one line per account.
  select jsonb_agg(jsonb_build_object('account_id', x.account_id, 'amount', x.amount) order by x.code),
         coalesce(sum(x.amount), 0)
  into v_lines, v_net
  from (
    select a.id as account_id,
           a.code,
           sum(case when a.normal_balance = 'debit' then 1 else -1 end * (t.b ->> 'amount')::numeric) as amount
    from jsonb_array_elements(p_balances) t (b)
    join public.accounts a on a.id = (t.b ->> 'account_id')::uuid
    group by a.id, a.code
    having sum((t.b ->> 'amount')::numeric) <> 0
  ) x;

  if v_lines is not null then
    v_capital := public.system_account(p_company_id, 'capital');
    v_entry := public.post_system_entry(
      p_company_id,
      p_opening_date,
      'Opening balances',
      'opening',
      null,
      v_lines || jsonb_build_array(jsonb_build_object('account_id', v_capital, 'amount', -v_net))
    );
  end if;

  update public.companies set onboarded_at = now() where id = p_company_id;
  return v_entry;
end;
$$;

revoke execute on function public.complete_onboarding(uuid, date, text[], jsonb) from public, anon;
grant execute on function public.complete_onboarding(uuid, date, text[], jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. record_owner_transaction(): the owner puts money into the shop
--    ('capital_in': Dr cash / Cr Capital) or takes money out for personal
--    use ('drawing': Dr Drawings / Cr cash). Returns the entry id.
-- ---------------------------------------------------------------------------
create function public.record_owner_transaction(
  p_company_id      uuid,
  p_kind            text,
  p_amount          numeric,
  p_cash_account_id uuid,
  p_date            date,
  p_description     text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_other uuid;
  v_sign  integer;
begin
  if not public.has_company_role(p_company_id, array['owner', 'accountant']::public.member_role[]) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if p_amount is null or p_amount <= 0 or p_amount <> round(p_amount, 2) then
    raise exception 'invalid_amount' using errcode = 'P0001';
  end if;
  if not exists (
    select 1 from public.accounts a
    where a.id = p_cash_account_id and a.company_id = p_company_id and a.is_cash and a.is_active
  ) then
    raise exception 'invalid_cash_account' using errcode = 'P0001';
  end if;

  case p_kind
    when 'capital_in' then v_other := public.system_account(p_company_id, 'capital');  v_sign := 1;
    when 'drawing'    then v_other := public.system_account(p_company_id, 'drawings'); v_sign := -1;
    else raise exception 'invalid_kind' using errcode = 'P0001';
  end case;

  return public.post_system_entry(
    p_company_id,
    p_date,
    p_description,
    'owner',
    null,
    jsonb_build_array(
      jsonb_build_object('account_id', p_cash_account_id, 'amount', v_sign * p_amount),
      jsonb_build_object('account_id', v_other, 'amount', -v_sign * p_amount)
    )
  );
end;
$$;

revoke execute on function public.record_owner_transaction(uuid, text, numeric, uuid, date, text) from public, anon;
grant execute on function public.record_owner_transaction(uuid, text, numeric, uuid, date, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 7. period_activity(): debits and credits per account posted between two
--    dates, closing entries left out (so a closed year still shows its
--    sales and costs). Feeds "today", "yesterday" and "this month" figures.
-- ---------------------------------------------------------------------------
create function public.period_activity(p_company_id uuid, p_from date, p_to date)
returns table (
  account_id     uuid,
  code           text,
  name           text,
  type           public.account_type,
  subtype        public.account_subtype,
  normal_balance public.balance_side,
  is_cash        boolean,
  total_debit    numeric,
  total_credit   numeric
)
language sql
stable
security invoker
set search_path = ''
as $$
  select a.id, a.code, a.name, a.type, a.subtype, a.normal_balance, a.is_cash, sum(l.debit), sum(l.credit)
  from public.journal_lines l
  join public.journal_entries e on e.id = l.entry_id
  join public.accounts a on a.id = l.account_id
  where e.company_id = p_company_id
    and e.status = 'posted'
    and e.entry_type <> 'closing'
    and e.entry_date between p_from and p_to
  group by a.id
  order by a.code;
$$;

revoke execute on function public.period_activity(uuid, date, date) from public, anon;
grant execute on function public.period_activity(uuid, date, date) to authenticated;
