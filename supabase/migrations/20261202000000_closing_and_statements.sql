-- Phase 4: year-end closing; trial balance modes for the worksheet and
-- financial statements (which are computed in the app from trial balances).

-- ---------------------------------------------------------------------------
-- trial_balance(): leaving out adjusting / closing entries now applies only
-- to the fiscal year containing p_as_of. Earlier years' adjustments and
-- closings stay in, so year-2 balance sheet accounts carry year-1 results
-- and year-2 revenue starts from zero.
-- ---------------------------------------------------------------------------
create or replace function public.trial_balance(
  p_company_id        uuid,
  p_as_of             date,
  p_include_adjusting boolean default true,
  p_include_closing   boolean default true
)
returns table (
  account_id     uuid,
  code           text,
  name           text,
  type           public.account_type,
  normal_balance public.balance_side,
  total_debit    numeric,
  total_credit   numeric,
  balance        numeric
)
language sql
stable
security invoker
set search_path = ''
as $$
  with year_start as (
    -- No fiscal year yet: nothing can be in it, so exclude nothing.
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
         a.normal_balance,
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

-- ---------------------------------------------------------------------------
-- post_entry_internal(): closing entries may zero an inactive account
-- (an account can be deactivated while it still has a balance).
-- ---------------------------------------------------------------------------
create or replace function public.post_entry_internal(p_entry_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_entry  public.journal_entries;
  v_lines  integer;
  v_debit  numeric;
  v_credit numeric;
  v_fy     uuid;
  v_no     integer;
begin
  select * into v_entry from public.journal_entries where id = p_entry_id for update;
  if not found or v_entry.status <> 'draft' then
    raise exception 'entry_not_draft' using errcode = 'P0001';
  end if;

  select count(*), coalesce(sum(l.debit), 0), coalesce(sum(l.credit), 0)
  into v_lines, v_debit, v_credit
  from public.journal_lines l
  where l.entry_id = p_entry_id;

  if v_lines < 2 then
    raise exception 'entry_needs_two_lines' using errcode = 'P0001';
  end if;
  if v_debit <> v_credit or v_debit = 0 then
    raise exception 'entry_not_balanced' using errcode = 'P0001';
  end if;
  if v_entry.entry_type <> 'closing' and exists (
    select 1
    from public.journal_lines l
    join public.accounts a on a.id = l.account_id
    where l.entry_id = p_entry_id and not a.is_active
  ) then
    raise exception 'account_inactive' using errcode = 'P0001';
  end if;

  v_fy := public.fiscal_year_for(v_entry.company_id, v_entry.entry_date);

  perform 1 from public.companies c where c.id = v_entry.company_id for update;
  select coalesce(max(e.entry_no), 0) + 1 into v_no
  from public.journal_entries e
  where e.company_id = v_entry.company_id;

  update public.journal_entries
  set status = 'posted',
      entry_no = v_no,
      fiscal_year_id = v_fy,
      posted_by = auth.uid(),
      posted_at = now()
  where id = p_entry_id;
end;
$$;

revoke execute on function public.post_entry_internal(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Internal: create and post one closing entry from
-- [{"account_id": "...", "amount": n}] where amount is debit-positive.
-- Zero amounts are skipped. Returns the entry id, or null if nothing to post.
-- ---------------------------------------------------------------------------
create function public.post_closing_entry(
  p_company_id  uuid,
  p_date        date,
  p_description text,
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

  insert into public.journal_entries (company_id, entry_date, description, entry_type, created_by)
  values (p_company_id, p_date, p_description, 'closing', auth.uid())
  returning id into v_id;

  insert into public.journal_lines (company_id, entry_id, line_no, account_id, debit, credit)
  select p_company_id,
         v_id,
         row_number() over ()::smallint,
         (t.line ->> 'account_id')::uuid,
         greatest((t.line ->> 'amount')::numeric, 0),
         greatest(-(t.line ->> 'amount')::numeric, 0)
  from jsonb_array_elements(p_lines) t (line)
  where (t.line ->> 'amount')::numeric <> 0;

  perform public.post_entry_internal(v_id);
  return v_id;
end;
$$;

revoke execute on function public.post_closing_entry(uuid, date, text, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- close_fiscal_year(): textbook closing for a sole proprietor, dated on the
-- last day of the year, then locks the year.
--   1. revenue accounts      → Income Summary
--   2. expense accounts      → Income Summary
--   3. Income Summary        → Capital (net profit or loss)
--   4. drawings accounts     → Capital (equity accounts with a debit normal
--                              balance)
-- Returns {"net_income": n, "entries": k}.
-- ---------------------------------------------------------------------------
create function public.close_fiscal_year(
  p_company_id                 uuid,
  p_fiscal_year_id             uuid,
  p_capital_account_id         uuid,
  p_income_summary_account_id  uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_year    public.fiscal_years;
  v_type    public.account_type;
  v_lines   jsonb;
  v_total   numeric;
  v_net     numeric;
  v_entries integer := 0;
begin
  if not public.has_company_role(p_company_id, array['owner', 'accountant']::public.member_role[]) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;

  select * into v_year
  from public.fiscal_years
  where id = p_fiscal_year_id and company_id = p_company_id
  for update;
  if not found then
    raise exception 'fiscal_year_not_found' using errcode = 'P0001';
  end if;
  if v_year.is_closed then
    raise exception 'fiscal_year_closed' using errcode = 'P0001';
  end if;
  if exists (
    select 1 from public.fiscal_years f
    where f.company_id = p_company_id and f.start_date < v_year.start_date and not f.is_closed
  ) then
    raise exception 'earlier_year_open' using errcode = 'P0001';
  end if;
  if exists (
    select 1 from public.journal_entries e
    where e.company_id = p_company_id
      and e.status = 'draft'
      and e.entry_date <= v_year.end_date
  ) then
    raise exception 'drafts_in_year' using errcode = 'P0001';
  end if;
  if p_capital_account_id = p_income_summary_account_id
     or (select count(*) from public.accounts a
         where a.company_id = p_company_id
           and a.id in (p_capital_account_id, p_income_summary_account_id)
           and a.type = 'equity'
           and a.normal_balance = 'credit') <> 2 then
    raise exception 'invalid_closing_accounts' using errcode = 'P0001';
  end if;

  -- 1 and 2: zero each revenue / expense account against Income Summary.
  for v_type, v_lines, v_total in
    select b.type, jsonb_agg(jsonb_build_object('account_id', b.id, 'amount', -b.bal)), sum(b.bal)
    from (
      select a.id, a.type, sum(l.debit - l.credit) as bal
      from public.accounts a
      join public.journal_lines l on l.account_id = a.id
      join public.journal_entries e on e.id = l.entry_id
      where a.company_id = p_company_id
        and a.type in ('revenue', 'expense')
        and e.status = 'posted'
        and e.entry_date <= v_year.end_date
      group by a.id, a.type
      having sum(l.debit - l.credit) <> 0
    ) b
    group by b.type
    order by b.type = 'expense'  -- revenue first
  loop
    if public.post_closing_entry(
         p_company_id, v_year.end_date,
         case v_type
           when 'revenue' then 'Closing entry: revenue to Income Summary'
           else 'Closing entry: expenses to Income Summary'
         end,
         v_lines || jsonb_build_array(jsonb_build_object('account_id', p_income_summary_account_id, 'amount', v_total))
       ) is not null then
      v_entries := v_entries + 1;
    end if;
  end loop;

  -- 3: Income Summary → Capital. Its balance is now −(net income).
  select coalesce(sum(l.debit - l.credit), 0) into v_total
  from public.journal_lines l
  join public.journal_entries e on e.id = l.entry_id
  where l.account_id = p_income_summary_account_id
    and e.status = 'posted'
    and e.entry_date <= v_year.end_date;
  v_net := -v_total;

  if public.post_closing_entry(
       p_company_id, v_year.end_date,
       case when v_net >= 0 then 'Closing entry: net profit to Capital' else 'Closing entry: net loss to Capital' end,
       jsonb_build_array(
         jsonb_build_object('account_id', p_income_summary_account_id, 'amount', -v_total),
         jsonb_build_object('account_id', p_capital_account_id, 'amount', v_total)
       )
     ) is not null then
    v_entries := v_entries + 1;
  end if;

  -- 4: drawings (debit-normal equity accounts) → Capital.
  select jsonb_agg(jsonb_build_object('account_id', b.id, 'amount', -b.bal)), coalesce(sum(b.bal), 0)
  into v_lines, v_total
  from (
    select a.id, sum(l.debit - l.credit) as bal
    from public.accounts a
    join public.journal_lines l on l.account_id = a.id
    join public.journal_entries e on e.id = l.entry_id
    where a.company_id = p_company_id
      and a.type = 'equity'
      and a.normal_balance = 'debit'
      and e.status = 'posted'
      and e.entry_date <= v_year.end_date
    group by a.id
    having sum(l.debit - l.credit) <> 0
  ) b;

  if v_lines is not null and public.post_closing_entry(
       p_company_id, v_year.end_date, 'Closing entry: drawings to Capital',
       v_lines || jsonb_build_array(jsonb_build_object('account_id', p_capital_account_id, 'amount', v_total))
     ) is not null then
    v_entries := v_entries + 1;
  end if;

  update public.fiscal_years set is_closed = true, closed_at = now() where id = p_fiscal_year_id;

  return jsonb_build_object('net_income', v_net, 'entries', v_entries);
end;
$$;

revoke execute on function public.close_fiscal_year(uuid, uuid, uuid, uuid) from public, anon;
grant execute on function public.close_fiscal_year(uuid, uuid, uuid, uuid) to authenticated;
