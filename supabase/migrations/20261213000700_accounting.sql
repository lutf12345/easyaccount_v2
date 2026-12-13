-- Phase 4: accounting. Chart of accounts rules, opening balances, locking
-- and year-end close, and the financial statements as report functions.
-- Mirrors lib/features/accounting (AccountingService and Books); the
-- statement rules are tested in Dart (statements_test.dart) and kept in
-- step by test/features/phase4_sql_sync_test.dart.

-- ---------------------------------------------------------------------------
-- Chart of accounts
-- ---------------------------------------------------------------------------

-- Type, normal side and code range follow the subtype, so a new account
-- lands in the right place on every statement. An account with a balance
-- cannot be deactivated.
create or replace function public.check_account_kind()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_type text := case
    when new.subtype in ('current_asset', 'non_current_asset', 'contra_asset') then 'asset'
    when new.subtype in ('current_liability', 'non_current_liability') then 'liability'
    when new.subtype in ('equity', 'contra_equity') then 'equity'
    when new.subtype in ('operating_revenue', 'contra_revenue', 'other_income') then 'revenue'
    else 'expense' end;
  v_normal text := case
    when new.subtype in ('contra_asset', 'current_liability', 'non_current_liability', 'equity',
                         'operating_revenue', 'other_income') then 'credit'
    else 'debit' end;
  v_prefixes text[] := case v_type
    when 'asset' then array['1'] when 'liability' then array['2'] when 'equity' then array['3']
    when 'revenue' then array['4', '7'] else array['5', '6', '7'] end;
begin
  if new.type::text <> v_type or new.normal_balance::text <> v_normal then
    raise exception 'Account % must be % with a % balance for subtype %', new.code, v_type, v_normal, new.subtype
      using errcode = '22023';
  end if;
  if tg_op = 'INSERT' and not (left(new.code, 1) = any (v_prefixes)) then
    raise exception 'Codes for % accounts start with %', v_type, array_to_string(v_prefixes, ' or ')
      using errcode = '22023';
  end if;
  if tg_op = 'UPDATE' and old.is_active and not new.is_active and exists (
    select 1 from public.journal_entry_lines l
    join public.journal_entries e on e.id = l.entry_id and e.status = 'posted'
    where l.account_id = new.id
    having sum(l.debit) <> sum(l.credit)) then
    raise exception 'Account % has a balance; move it to another account first', new.code
      using errcode = '22023';
  end if;
  if tg_op = 'UPDATE' and (new.code is distinct from old.code
      or new.subtype is distinct from old.subtype
      or new.cash_flow_category is distinct from old.cash_flow_category) then
    raise exception 'Only the name and active flag of an account can change' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger accounts_kind
  before insert or update on public.accounts
  for each row execute function public.check_account_kind();

-- ---------------------------------------------------------------------------
-- Opening balances, locking and year-end close
-- ---------------------------------------------------------------------------

-- p_lines: [{account_id, amount}], amount debit positive. The difference
-- goes to 3900 Opening Balance Equity.
create or replace function public.post_opening_balances(
  p_business_id uuid, p_date date, p_lines jsonb, p_idempotency_key text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rows jsonb;
begin
  perform public.require_permission(p_business_id, 'accounting.post_manual');
  perform public.require_idempotency_key(p_idempotency_key);
  if exists (select 1 from jsonb_array_elements(p_lines) x
             where not exists (select 1 from public.accounts a
                               where a.id = (x ->> 'account_id')::uuid and a.business_id = p_business_id)) then
    raise exception 'Account not found' using errcode = 'P0002';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('code', a.code, 'amount', (x ->> 'amount')::numeric)), '[]'::jsonb)
           || jsonb_build_array(jsonb_build_object('code', '3900',
                'amount', -coalesce(sum((x ->> 'amount')::numeric), 0)))
  into v_rows
  from jsonb_array_elements(p_lines) x
  join public.accounts a on a.id = (x ->> 'account_id')::uuid;
  return public.post_journal(p_business_id, p_date, 'Opening balances', 'opening', null,
    public.journal_lines_by_code(p_business_id, v_rows), 'manual:opening:' || p_idempotency_key);
end;
$$;

-- Closes every date up to p_through. The books can only move forward.
create or replace function public.lock_books_through(p_business_id uuid, p_through date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_current date;
begin
  perform public.require_permission(p_business_id, 'accounting.post_manual');
  perform pg_advisory_xact_lock(hashtextextended('lock:' || p_business_id::text, 0));
  select max(end_date) into v_current from public.accounting_periods
  where business_id = p_business_id and status = 'closed';
  if v_current is not null and p_through < v_current then
    raise exception 'A closed period cannot be reopened here' using errcode = '42501';
  end if;
  insert into public.accounting_periods (business_id, start_date, end_date, status, closed_at, closed_by)
  values (p_business_id, date '1900-01-01', p_through, 'closed', now(), auth.uid())
  on conflict (business_id, start_date) do update
    set end_date = excluded.end_date, status = 'closed', closed_at = now(), closed_by = auth.uid();
  insert into public.audit_logs (business_id, action, table_name, new_data)
  values (p_business_id, 'period.locked', 'accounting_periods',
          jsonb_build_object('through', p_through));
end;
$$;

-- Moves revenue and expense balances up to p_year_end into 3200 Retained
-- Earnings with a 'closing' entry, then locks the year. Returns the entry
-- (null when there was nothing to close).
create or replace function public.close_financial_year(p_business_id uuid, p_year_end date)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rows jsonb;
  v_entry uuid;
begin
  perform public.require_permission(p_business_id, 'accounting.post_manual');
  if p_year_end > public.business_today(p_business_id) then
    raise exception 'A year can only be closed once it has ended' using errcode = '22023';
  end if;
  select jsonb_agg(jsonb_build_object('code', b.code, 'amount', -b.net))
           || jsonb_build_array(jsonb_build_object('code', '3200', 'amount', sum(b.net)))
  into v_rows
  from public.account_balances(p_business_id, p_year_end) b
  where b.type in ('revenue', 'expense') and b.net <> 0;
  if v_rows is not null then
    v_entry := public.post_journal(p_business_id, p_year_end, 'Year-end close to ' || to_char(p_year_end, 'DD/MM/YYYY'),
      'closing', null, public.journal_lines_by_code(p_business_id, v_rows),
      'close:' || p_year_end::text);
  end if;
  perform public.lock_books_through(p_business_id, p_year_end);
  return v_entry;
end;
$$;

-- ---------------------------------------------------------------------------
-- Financial statements (plan section 8). Each returns rows the app lays
-- out; amounts are positive on the side the statement shows them.
-- ---------------------------------------------------------------------------

create or replace function public.require_financial_view(p_business_id uuid)
returns void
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
end;
$$;
revoke execute on function public.require_financial_view(uuid) from public, anon;

-- Net (debit minus credit) per account for posted entries in a range,
-- optionally leaving out closing entries.
create or replace function public.account_net(
  p_business_id uuid, p_from date, p_to date, p_include_closing boolean)
returns table (account_id uuid, code text, name text, type text, subtype text,
               cash_flow_category text, net numeric)
language sql
stable
security definer
set search_path = ''
as $$
  select a.id, a.code, a.name, a.type::text, a.subtype, a.cash_flow_category,
         coalesce(sum(l.debit - l.credit), 0)
  from public.accounts a
  join public.journal_entry_lines l on l.account_id = a.id
  join public.journal_entries e on e.id = l.entry_id
  where a.business_id = p_business_id and e.status = 'posted'
    and (p_from is null or e.entry_date >= p_from) and e.entry_date <= p_to
    and (p_include_closing or e.source_type <> 'closing')
  group by a.id
  having coalesce(sum(l.debit - l.credit), 0) <> 0;
$$;
revoke execute on function public.account_net(uuid, date, date, boolean) from public, anon, authenticated;

-- Sections: revenue, returns, cost_of_sales, other_income, expenses.
create or replace function public.profit_and_loss(p_business_id uuid, p_from date, p_to date)
returns table (section text, code text, name text, amount numeric)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_financial_view(p_business_id);
  return query
  select case n.subtype
           when 'operating_revenue' then 'revenue' when 'contra_revenue' then 'returns'
           when 'cost_of_sales' then 'cost_of_sales' when 'other_income' then 'other_income'
           else 'expenses' end,
         n.code, n.name,
         case when n.subtype in ('operating_revenue', 'other_income') then -n.net else n.net end
  from public.account_net(p_business_id, p_from, p_to, false) n
  where n.type in ('revenue', 'expense')
  order by n.code;
end;
$$;

-- Sections: non_current_assets, accumulated_depreciation, current_assets,
-- equity, profit (not yet closed), drawings, non_current_liabilities,
-- current_liabilities.
create or replace function public.balance_sheet(p_business_id uuid, p_as_of date)
returns table (section text, code text, name text, amount numeric)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_financial_view(p_business_id);
  return query
  select case n.subtype
           when 'non_current_asset' then 'non_current_assets'
           when 'contra_asset' then 'accumulated_depreciation'
           when 'current_asset' then 'current_assets'
           when 'equity' then 'equity'
           when 'contra_equity' then 'drawings'
           when 'non_current_liability' then 'non_current_liabilities'
           else 'current_liabilities' end,
         n.code, n.name,
         case when n.subtype in ('non_current_asset', 'current_asset', 'contra_equity') then n.net else -n.net end
  from public.account_net(p_business_id, null, p_as_of, true) n
  where n.type in ('asset', 'liability', 'equity')
  union all
  select 'profit', null, 'Profit for the period', coalesce(-sum(n.net), 0)
  from public.account_net(p_business_id, null, p_as_of, true) n
  where n.type in ('revenue', 'expense')
  order by 1, 2;
end;
$$;

create or replace function public.equity_changes(p_business_id uuid, p_from date, p_to date)
returns table (opening numeric, capital_introduced numeric, profit numeric, drawings numeric,
               other_movements numeric, closing numeric)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_open numeric;
  v_capital numeric;
  v_profit numeric;
  v_drawings numeric;
  v_other numeric;
begin
  perform public.require_financial_view(p_business_id);
  select coalesce(sum(case when b.section in ('equity', 'profit') then b.amount
                           when b.section = 'drawings' then -b.amount else 0 end), 0)
  into v_open from public.balance_sheet(p_business_id, p_from - 1) b;
  select coalesce(sum(-n.net) filter (where n.subtype = 'equity' and n.code <> '3200'), 0),
         coalesce(sum(n.net) filter (where n.subtype = 'contra_equity'), 0),
         coalesce(sum(-n.net) filter (where n.code = '3200'), 0),
         coalesce(sum(-n.net) filter (where n.type in ('revenue', 'expense')), 0)
  into v_capital, v_drawings, v_other, v_profit
  from public.account_net(p_business_id, p_from, p_to, false) n;
  return query select v_open, v_capital, v_profit, v_drawings, v_other,
                      v_open + v_capital + v_profit - v_drawings + v_other;
end;
$$;

-- Direct method. Each entry that moves cash is explained by its other
-- lines (credit minus debit): investing and financing lines by account;
-- operating lines as received from customers when the entry touches
-- revenue or 1200/1110/1120/2400, paid to employees when it touches 62xx
-- or 2110/2300/2310/2320, otherwise paid to suppliers. Rows: opening,
-- customers, suppliers, employees, investing (per account), financing
-- (per account), closing.
create or replace function public.cash_flow(p_business_id uuid, p_from date, p_to date)
returns table (section text, code text, name text, amount numeric)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_financial_view(p_business_id);
  return query
  with lines as (
    select e.id as entry_id, a.code, a.name, a.type::text as type, a.cash_flow_category as cat,
           l.credit - l.debit as amount
    from public.journal_entries e
    join public.journal_entry_lines l on l.entry_id = e.id
    join public.accounts a on a.id = l.account_id
    where e.business_id = p_business_id and e.status = 'posted'
      and e.entry_date between p_from and p_to
  ),
  cash_entries as (
    select entry_id from lines where cat = 'cash' group by entry_id having sum(amount) <> 0
  ),
  kinds as (
    select entry_id,
           case when bool_or(type = 'revenue' or code in ('1200', '1110', '1120', '2400')) then 'customers'
                when bool_or(code like '62%' or code in ('2110', '2300', '2310', '2320')) then 'employees'
                else 'suppliers' end as kind
    from lines where entry_id in (select entry_id from cash_entries) and cat <> 'cash'
    group by entry_id
  ),
  explained as (
    select l.*, k.kind from lines l join kinds k using (entry_id) where l.cat <> 'cash'
  ),
  cash_before as (
    select coalesce(sum(l.debit - l.credit), 0) as v
    from public.journal_entries e
    join public.journal_entry_lines l on l.entry_id = e.id
    join public.accounts a on a.id = l.account_id
    where e.business_id = p_business_id and e.status = 'posted'
      and e.entry_date < p_from and a.cash_flow_category = 'cash'
  )
  select 'opening', null::text, 'Cash and bank at the start', (select v from cash_before)
  union all
  select k, null, null, coalesce((select sum(x.amount) from explained x where x.cat = 'operating' and x.kind = k), 0)
  from unnest(array['customers', 'suppliers', 'employees']) k
  union all
  select x.cat, x.code, x.name, sum(x.amount)
  from explained x where x.cat in ('investing', 'financing')
  group by x.cat, x.code, x.name having sum(x.amount) <> 0
  union all
  select 'closing', null, 'Cash and bank at the end',
         (select v from cash_before) + coalesce((select sum(amount) from explained), 0);
end;
$$;

-- One account's ledger: debit left, credit right, running balance on the
-- account's normal side, after a 'brought forward' row.
create or replace function public.general_ledger(
  p_business_id uuid, p_account_id uuid, p_from date, p_to date)
returns table (entry_date date, entry_no bigint, particulars text, debit numeric, credit numeric,
               balance numeric)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_sign int;
  v_open numeric;
begin
  perform public.require_financial_view(p_business_id);
  select case when normal_balance = 'debit' then 1 else -1 end into v_sign
  from public.accounts where id = p_account_id and business_id = p_business_id;
  if v_sign is null then
    raise exception 'Account not found' using errcode = 'P0002';
  end if;
  select coalesce(sum(l.debit - l.credit), 0) * v_sign into v_open
  from public.journal_entry_lines l join public.journal_entries e on e.id = l.entry_id
  where l.account_id = p_account_id and e.status = 'posted' and e.entry_date < p_from;

  return query
  select p_from, null::bigint, 'Balance brought forward', null::numeric, null::numeric, v_open
  union all
  select e.entry_date, e.entry_no,
         coalesce((select max(a.code || ' ' || a.name) from public.journal_entry_lines o
                   join public.accounts a on a.id = o.account_id
                   where o.entry_id = e.id and o.account_id <> p_account_id
                   having count(distinct o.account_id) = 1), e.description),
         l.debit, l.credit,
         v_open + v_sign * sum(l.debit - l.credit) over (order by e.entry_date, e.entry_no, l.line_no)
  from public.journal_entry_lines l join public.journal_entries e on e.id = l.entry_id
  where l.account_id = p_account_id and e.status = 'posted'
    and e.entry_date between p_from and p_to
  order by 1, 2 nulls first;
end;
$$;
