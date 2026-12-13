-- eazyAccounting: chart of accounts and general ledger.
-- docs/PLAN.md sections 4.7, 5 and 6.
--
-- Rules enforced here, not just in the app:
--   * a posted entry has at least two lines and total debit = total credit
--   * posted entries and their lines can never be updated or deleted;
--     the only change allowed is linking a reversal (reversed_by_entry_id)
--   * nothing can be posted into a closed accounting period
--   * clients cannot write ledger tables directly; only functions can

create type public.account_type as enum ('asset', 'liability', 'equity', 'revenue', 'expense');
create type public.normal_balance as enum ('debit', 'credit');

-- ---------------------------------------------------------------------------
-- Per-business running numbers (entry_no, later sale_no, po_no, ...)
-- ---------------------------------------------------------------------------
create table public.business_counters (
  business_id  uuid not null references public.businesses (id) on delete cascade,
  name         text not null,
  next_value   bigint not null default 1,
  primary key (business_id, name)
);
alter table public.business_counters enable row level security; -- no policies: functions only

create or replace function public.next_number(p_business_id uuid, p_name text)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v bigint;
begin
  insert into public.business_counters (business_id, name, next_value)
  values (p_business_id, p_name, 2)
  on conflict (business_id, name)
  do update set next_value = public.business_counters.next_value + 1
  returning next_value - 1 into v;
  return v;
end;
$$;
revoke execute on function public.next_number(uuid, text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Chart of accounts
-- ---------------------------------------------------------------------------
create table public.accounts (
  id                  uuid primary key default gen_random_uuid(),
  business_id         uuid not null references public.businesses (id) on delete cascade,
  code                text not null check (code ~ '^[0-9]{4}$'),
  name                text not null check (length(btrim(name)) between 1 and 120),
  type                public.account_type not null,
  subtype             text not null check (subtype in (
                        'current_asset', 'non_current_asset', 'contra_asset',
                        'current_liability', 'non_current_liability',
                        'equity', 'contra_equity',
                        'operating_revenue', 'contra_revenue', 'other_income',
                        'cost_of_sales', 'operating_expense', 'other_expense')),
  normal_balance      public.normal_balance not null,
  cash_flow_category  text not null check (cash_flow_category in ('cash', 'operating', 'investing', 'financing')),
  parent_id           uuid references public.accounts (id),
  is_system           boolean not null default false,
  is_active           boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  unique (business_id, code),
  unique (business_id, id)  -- target for composite foreign keys
);
create trigger accounts_updated_at before update on public.accounts
  for each row execute function public.set_updated_at();

-- System accounts are used by posting functions: they can be renamed, but
-- their code, type and classification are fixed, and they cannot be
-- deactivated or deleted.
create or replace function public.protect_system_accounts()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    if old.is_system then
      raise exception 'System account % cannot be deleted', old.code using errcode = '42501';
    end if;
    if exists (select 1 from public.journal_entry_lines l where l.account_id = old.id) then
      raise exception 'Account % has ledger history; deactivate it instead', old.code using errcode = '23503';
    end if;
    return old;
  end if;

  if old.is_system and (
       new.code is distinct from old.code
    or new.type is distinct from old.type
    or new.subtype is distinct from old.subtype
    or new.normal_balance is distinct from old.normal_balance
    or new.is_system is distinct from old.is_system
    or not new.is_active) then
    raise exception 'System account % can only be renamed', old.code using errcode = '42501';
  end if;
  if new.business_id is distinct from old.business_id then
    raise exception 'Accounts cannot move between businesses' using errcode = '42501';
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Accounting periods (closing locks the dates)
-- ---------------------------------------------------------------------------
create table public.accounting_periods (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  start_date   date not null,
  end_date     date not null,
  status       text not null default 'open' check (status in ('open', 'closed')),
  closed_at    timestamptz,
  closed_by    uuid references auth.users (id),
  created_at   timestamptz not null default now(),
  check (end_date >= start_date),
  unique (business_id, start_date)
);

-- ---------------------------------------------------------------------------
-- Journal
-- ---------------------------------------------------------------------------
create table public.journal_entries (
  id                    uuid primary key default gen_random_uuid(),
  business_id           uuid not null references public.businesses (id) on delete cascade,
  entry_no              bigint not null,
  entry_date            date not null,
  description           text not null check (length(btrim(description)) > 0),
  source_type           text not null check (source_type in (
                          'sale', 'refund', 'void', 'expense', 'stock_in', 'adjustment', 'waste',
                          'supplier_invoice', 'supplier_payment', 'payroll',
                          'manual', 'opening', 'reversal', 'closing')),
  source_id             uuid,
  status                text not null default 'draft' check (status in ('draft', 'posted')),
  posted_at             timestamptz,
  posted_by             uuid references auth.users (id),
  reverses_entry_id     uuid references public.journal_entries (id),
  reversed_by_entry_id  uuid references public.journal_entries (id),
  idempotency_key       text,
  created_by            uuid references auth.users (id) default auth.uid(),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  unique (business_id, entry_no),
  unique (business_id, idempotency_key),
  unique (business_id, id),
  check (status = 'draft' or posted_at is not null)
);
create index journal_entries_date_idx on public.journal_entries (business_id, entry_date);
create index journal_entries_source_idx on public.journal_entries (business_id, source_type, source_id);
create trigger journal_entries_updated_at before update on public.journal_entries
  for each row execute function public.set_updated_at();

create table public.journal_entry_lines (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null,
  entry_id     uuid not null,
  line_no      int not null check (line_no > 0),
  account_id   uuid not null,
  debit        numeric(14, 2) not null default 0,
  credit       numeric(14, 2) not null default 0,
  description  text,
  created_at   timestamptz not null default now(),
  unique (entry_id, line_no),
  -- Composite keys stop a line pointing at another business's entry or account.
  foreign key (business_id, entry_id) references public.journal_entries (business_id, id) on delete cascade,
  foreign key (business_id, account_id) references public.accounts (business_id, id),
  check (debit >= 0 and credit >= 0),
  check ((debit = 0) <> (credit = 0))  -- exactly one side per line
);
create index journal_entry_lines_account_idx on public.journal_entry_lines (business_id, account_id);
create index journal_entry_lines_entry_idx on public.journal_entry_lines (entry_id);

-- Now that journal_entry_lines exists, attach the account protection.
create trigger accounts_protect before update or delete on public.accounts
  for each row execute function public.protect_system_accounts();

-- Balanced-entry check, deferred to commit so lines can be inserted first.
create or replace function public.check_journal_balanced()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_entry_id uuid;
  v_status text;
  v_lines int;
  v_debit numeric;
  v_credit numeric;
begin
  if tg_table_name = 'journal_entries' then
    v_entry_id := new.id;
  elsif tg_op = 'DELETE' then
    v_entry_id := old.entry_id;
  else
    v_entry_id := new.entry_id;
  end if;

  select e.status into v_status from public.journal_entries e where e.id = v_entry_id;
  if v_status is distinct from 'posted' then
    return null;
  end if;

  select count(*), coalesce(sum(l.debit), 0), coalesce(sum(l.credit), 0)
    into v_lines, v_debit, v_credit
  from public.journal_entry_lines l
  where l.entry_id = v_entry_id;

  if v_lines < 2 then
    raise exception 'Journal entry % needs at least two lines', v_entry_id using errcode = '23514';
  end if;
  if v_debit <> v_credit then
    raise exception 'Journal entry % is unbalanced: debit % <> credit %', v_entry_id, v_debit, v_credit
      using errcode = '23514';
  end if;
  if v_debit = 0 then
    raise exception 'Journal entry % has a zero total', v_entry_id using errcode = '23514';
  end if;
  return null;
end;
$$;

create constraint trigger journal_entries_balanced
  after insert or update on public.journal_entries
  deferrable initially deferred
  for each row execute function public.check_journal_balanced();

create constraint trigger journal_entry_lines_balanced
  after insert or update or delete on public.journal_entry_lines
  deferrable initially deferred
  for each row execute function public.check_journal_balanced();

-- Posted entries are immutable.
create or replace function public.protect_posted_entries()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    if old.status = 'posted' then
      raise exception 'Posted journal entries cannot be deleted; post a reversal' using errcode = '42501';
    end if;
    return old;
  end if;

  if old.status = 'posted' then
    -- Only allowed change: linking the reversal, once.
    if old.reversed_by_entry_id is null
       and new.reversed_by_entry_id is not null
       and (to_jsonb(new) - 'reversed_by_entry_id' - 'updated_at')
           = (to_jsonb(old) - 'reversed_by_entry_id' - 'updated_at') then
      return new;
    end if;
    raise exception 'Posted journal entries cannot be changed; post a reversal' using errcode = '42501';
  end if;

  if new.status = 'posted' then
    if exists (
      select 1 from public.accounting_periods p
      where p.business_id = new.business_id
        and p.status = 'closed'
        and new.entry_date between p.start_date and p.end_date
    ) then
      raise exception 'The accounting period for % is closed', new.entry_date using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

create trigger journal_entries_protect
  before update or delete on public.journal_entries
  for each row execute function public.protect_posted_entries();

create or replace function public.check_closed_period_on_insert()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status = 'posted' and exists (
    select 1 from public.accounting_periods p
    where p.business_id = new.business_id
      and p.status = 'closed'
      and new.entry_date between p.start_date and p.end_date
  ) then
    raise exception 'The accounting period for % is closed', new.entry_date using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger journal_entries_closed_period
  before insert on public.journal_entries
  for each row execute function public.check_closed_period_on_insert();

create or replace function public.protect_posted_lines()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_entry_id uuid := case when tg_op = 'INSERT' then new.entry_id else old.entry_id end;
begin
  if exists (select 1 from public.journal_entries e where e.id = v_entry_id and e.status = 'posted') then
    -- Cascading delete of a draft entry is fine; posted entries never get here
    -- because deleting them is blocked above.
    raise exception 'Lines of a posted journal entry cannot be changed' using errcode = '42501';
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end;
$$;

create trigger journal_entry_lines_protect
  before insert or update or delete on public.journal_entry_lines
  for each row execute function public.protect_posted_lines();

-- Closed periods cannot be reopened or edited.
create or replace function public.protect_closed_periods()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.status = 'closed' then
    raise exception 'A closed accounting period cannot be changed' using errcode = '42501';
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end;
$$;

create trigger accounting_periods_protect
  before update or delete on public.accounting_periods
  for each row execute function public.protect_closed_periods();

-- ---------------------------------------------------------------------------
-- Posting (internal). Every module posts through this one function.
--
-- p_lines: [{"account_id": uuid, "debit": "12.50", "credit": "0", "description": "..."}]
-- Returns the existing entry's id when p_idempotency_key was used before.
-- ---------------------------------------------------------------------------
create or replace function public.post_journal(
  p_business_id        uuid,
  p_entry_date         date,
  p_description        text,
  p_source_type        text,
  p_source_id          uuid,
  p_lines              jsonb,
  p_idempotency_key    text,
  p_reverses_entry_id  uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_entry_id uuid;
  v_line jsonb;
  v_line_no int := 0;
begin
  if p_idempotency_key is not null then
    select e.id into v_entry_id
    from public.journal_entries e
    where e.business_id = p_business_id and e.idempotency_key = p_idempotency_key;
    if found then
      return v_entry_id;
    end if;
  end if;

  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) < 2 then
    raise exception 'A journal entry needs at least two lines' using errcode = '22023';
  end if;

  -- Fail fast with a clear message; the deferred trigger re-checks at commit.
  if (select sum(coalesce((x ->> 'debit')::numeric, 0)) from jsonb_array_elements(p_lines) x)
     is distinct from
     (select sum(coalesce((x ->> 'credit')::numeric, 0)) from jsonb_array_elements(p_lines) x) then
    raise exception 'Total debits must equal total credits' using errcode = '23514';
  end if;

  begin
    insert into public.journal_entries (
      business_id, entry_no, entry_date, description, source_type, source_id,
      status, reverses_entry_id, idempotency_key)
    values (
      p_business_id, public.next_number(p_business_id, 'journal_entry'), p_entry_date,
      btrim(p_description), p_source_type, p_source_id,
      'draft', p_reverses_entry_id, p_idempotency_key)
    returning id into v_entry_id;
  exception when unique_violation then
    -- A concurrent call with the same key won the race.
    select e.id into v_entry_id
    from public.journal_entries e
    where e.business_id = p_business_id and e.idempotency_key = p_idempotency_key;
    if found then
      return v_entry_id;
    end if;
    raise;
  end;

  for v_line in select * from jsonb_array_elements(p_lines) loop
    v_line_no := v_line_no + 1;
    if exists (
      select 1 from public.accounts a
      where a.business_id = p_business_id
        and a.id = (v_line ->> 'account_id')::uuid
        and not a.is_active
    ) then
      raise exception 'Line % uses an inactive account', v_line_no using errcode = '22023';
    end if;
    if (coalesce(v_line ->> 'debit', '0'))::numeric <> round((coalesce(v_line ->> 'debit', '0'))::numeric, 2)
       or (coalesce(v_line ->> 'credit', '0'))::numeric <> round((coalesce(v_line ->> 'credit', '0'))::numeric, 2) then
      raise exception 'Line % has more than 2 decimal places', v_line_no using errcode = '22023';
    end if;
    insert into public.journal_entry_lines (business_id, entry_id, line_no, account_id, debit, credit, description)
    values (
      p_business_id, v_entry_id, v_line_no,
      (v_line ->> 'account_id')::uuid,
      coalesce((v_line ->> 'debit')::numeric, 0),
      coalesce((v_line ->> 'credit')::numeric, 0),
      nullif(btrim(v_line ->> 'description'), ''));
  end loop;

  update public.journal_entries
  set status = 'posted', posted_at = now(), posted_by = auth.uid()
  where id = v_entry_id;

  return v_entry_id;
end;
$$;
revoke execute on function public.post_journal(uuid, date, text, text, uuid, jsonb, text, uuid)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Public RPCs
-- ---------------------------------------------------------------------------
create or replace function public.post_manual_journal(
  p_business_id      uuid,
  p_entry_date       date,
  p_description      text,
  p_lines            jsonb,
  p_idempotency_key  text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.require_permission(p_business_id, 'accounting.post_manual');
  return public.post_journal(p_business_id, p_entry_date, p_description, 'manual', null,
                             p_lines, p_idempotency_key);
end;
$$;

create or replace function public.reverse_journal_entry(
  p_entry_id         uuid,
  p_entry_date       date,
  p_reason           text,
  p_idempotency_key  text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_original public.journal_entries;
  v_lines jsonb;
  v_reversal_id uuid;
begin
  select * into v_original from public.journal_entries where id = p_entry_id for update;
  if not found then
    raise exception 'Journal entry not found' using errcode = 'P0002';
  end if;
  perform public.require_permission(v_original.business_id, 'accounting.post_manual');

  -- Idempotent retry: this key already produced the reversal.
  select e.id into v_reversal_id
  from public.journal_entries e
  where e.business_id = v_original.business_id and e.idempotency_key = p_idempotency_key;
  if found then
    return v_reversal_id;
  end if;

  if v_original.status <> 'posted' then
    raise exception 'Only posted entries can be reversed' using errcode = '22023';
  end if;
  if v_original.reversed_by_entry_id is not null then
    raise exception 'This entry has already been reversed' using errcode = '22023';
  end if;
  if v_original.source_type not in ('manual', 'opening') then
    raise exception 'Entries from % are corrected in their own module', v_original.source_type
      using errcode = '22023';
  end if;
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'Give a reason for the reversal' using errcode = '22023';
  end if;

  select jsonb_agg(jsonb_build_object(
           'account_id', l.account_id,
           'debit', l.credit,
           'credit', l.debit,
           'description', l.description) order by l.line_no)
    into v_lines
  from public.journal_entry_lines l
  where l.entry_id = v_original.id;

  v_reversal_id := public.post_journal(
    v_original.business_id, p_entry_date,
    format('Reversal of #%s: %s', v_original.entry_no, btrim(p_reason)),
    'reversal', v_original.id, v_lines, p_idempotency_key, v_original.id);

  update public.journal_entries set reversed_by_entry_id = v_reversal_id where id = v_original.id;
  return v_reversal_id;
end;
$$;

create or replace function public.close_accounting_period(
  p_business_id uuid,
  p_start_date  date,
  p_end_date    date
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  perform public.require_permission(p_business_id, 'accounting.post_manual');
  insert into public.accounting_periods (business_id, start_date, end_date, status, closed_at, closed_by)
  values (p_business_id, p_start_date, p_end_date, 'closed', now(), auth.uid())
  on conflict (business_id, start_date) do update
    set end_date = excluded.end_date, status = 'closed', closed_at = now(), closed_by = auth.uid()
  returning id into v_id;
  return v_id;
end;
$$;

-- Account balances from posted entries within an optional date range.
create or replace function public.account_balances(
  p_business_id uuid,
  p_as_of       date,
  p_from        date default null
)
returns table (
  account_id      uuid,
  code            text,
  name            text,
  type            public.account_type,
  subtype         text,
  normal_balance  public.normal_balance,
  total_debit     numeric,
  total_credit    numeric,
  net             numeric
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (public.has_permission(p_business_id, 'accounting.view')
          or public.has_permission(p_business_id, 'reports.financial')) then
    raise exception 'Permission accounting.view required' using errcode = '42501';
  end if;

  return query
  select a.id, a.code, a.name, a.type, a.subtype, a.normal_balance,
         coalesce(sum(l.debit), 0)::numeric,
         coalesce(sum(l.credit), 0)::numeric,
         (coalesce(sum(l.debit), 0) - coalesce(sum(l.credit), 0))::numeric
  from public.accounts a
  -- Filter inside the join so accounts with no lines in range still appear.
  left join (
    public.journal_entry_lines l
    join public.journal_entries e
      on e.id = l.entry_id
     and e.status = 'posted'
     and e.entry_date <= p_as_of
     and (p_from is null or e.entry_date >= p_from)
  ) on l.account_id = a.id
  where a.business_id = p_business_id
  group by a.id
  order by a.code;
end;
$$;

-- Trial balance (study guide format 3): non-zero accounts in debit or
-- credit column.
create or replace function public.trial_balance(p_business_id uuid, p_as_of date)
returns table (code text, name text, debit numeric, credit numeric)
language sql
stable
security definer
set search_path = ''
as $$
  select b.code, b.name,
         greatest(b.net, 0)::numeric,
         greatest(-b.net, 0)::numeric
  from public.account_balances(p_business_id, p_as_of) b
  where b.net <> 0
  order by b.code;
$$;

-- Dashboard figures from the posted ledger (PRD 4.1 and 7). Managers see
-- these with dashboard.view even without accounting.view.
create or replace function public.dashboard_ledger_summary(p_business_id uuid, p_date date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_result jsonb := '{}'::jsonb;
  v_period text;
  v_from date;
  v jsonb;
begin
  perform public.require_permission(p_business_id, 'dashboard.view');

  foreach v_period in array array['today', 'month_to_date'] loop
    v_from := case v_period when 'today' then p_date else date_trunc('month', p_date)::date end;

    select jsonb_build_object(
      'net_revenue',        coalesce(sum(case when a.subtype in ('operating_revenue', 'contra_revenue') then l.credit - l.debit end), 0),
      'food_sales',         coalesce(sum(case when a.code = '4000' then l.credit - l.debit end), 0),
      'cost_of_sales',      coalesce(sum(case when a.subtype = 'cost_of_sales' then l.debit - l.credit end), 0),
      'food_cost',          coalesce(sum(case when a.code = '5000' then l.debit - l.credit end), 0),
      'operating_expenses', coalesce(sum(case when a.subtype = 'operating_expense' then l.debit - l.credit end), 0),
      'other_income',       coalesce(sum(case when a.subtype = 'other_income' then l.credit - l.debit end), 0),
      'other_expenses',     coalesce(sum(case when a.subtype = 'other_expense' then l.debit - l.credit end), 0))
      into v
    from public.journal_entry_lines l
    join public.journal_entries e on e.id = l.entry_id
    join public.accounts a on a.id = l.account_id
    where e.business_id = p_business_id
      and e.status = 'posted'
      and e.entry_date between v_from and p_date;

    v_result := v_result || jsonb_build_object(v_period, v);
  end loop;
  return v_result;
end;
$$;

-- ---------------------------------------------------------------------------
-- Row Level Security: read-only for clients; writes go through functions.
-- ---------------------------------------------------------------------------
alter table public.accounts            enable row level security;
alter table public.accounting_periods  enable row level security;
alter table public.journal_entries     enable row level security;
alter table public.journal_entry_lines enable row level security;

create policy accounts_select on public.accounts for select to authenticated
  using (public.is_member(business_id));
create policy accounts_insert on public.accounts for insert to authenticated
  with check (public.has_permission(business_id, 'accounting.post_manual') and not is_system);
create policy accounts_update on public.accounts for update to authenticated
  using (public.has_permission(business_id, 'accounting.post_manual'))
  with check (public.has_permission(business_id, 'accounting.post_manual'));

create policy accounting_periods_select on public.accounting_periods for select to authenticated
  using (public.has_permission(business_id, 'accounting.view'));

create policy journal_entries_select on public.journal_entries for select to authenticated
  using (public.has_permission(business_id, 'accounting.view'));

create policy journal_entry_lines_select on public.journal_entry_lines for select to authenticated
  using (public.has_permission(business_id, 'accounting.view'));
