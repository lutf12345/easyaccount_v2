-- Phase 3: general ledger and trial balance.
--
-- Both are derived from posted journal lines on every call; nothing is
-- stored, so they can never drift from the journal. Drafts are ignored.
--
-- SECURITY INVOKER: the caller's RLS applies, so a user only ever sees
-- their own company's figures.
--
-- Balances are signed debit-positive (debit − credit). The app shows the
-- absolute value with "Dr" or "Cr".

-- ---------------------------------------------------------------------------
-- account_ledger(): one account's posted lines in [p_from, p_to] with a
-- running balance, plus the balance brought forward and carried down.
--
-- Returns {"opening_balance": n, "closing_balance": n, "lines": [...]}.
-- ---------------------------------------------------------------------------
create function public.account_ledger(p_account_id uuid, p_from date, p_to date)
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
                 'balance', r.balance
               )
               order by r.entry_date, r.entry_no, r.line_no
             )
      from running r
      where r.entry_date >= p_from
    ), '[]'::jsonb)
  );
$$;

-- ---------------------------------------------------------------------------
-- trial_balance(): every account with posted activity up to p_as_of.
--
-- p_include_adjusting = false gives the unadjusted trial balance;
-- p_include_closing = false leaves out year-end closing entries (phase 4).
-- ---------------------------------------------------------------------------
create function public.trial_balance(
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
  where a.company_id = p_company_id
    and e.status = 'posted'
    and e.entry_date <= p_as_of
    and (p_include_adjusting or e.entry_type <> 'adjusting')
    and (p_include_closing or e.entry_type <> 'closing')
  group by a.id
  order by a.code;
$$;

revoke execute on function public.account_ledger(uuid, date, date) from public, anon;
revoke execute on function public.trial_balance(uuid, date, boolean, boolean) from public, anon;
grant execute on function public.account_ledger(uuid, date, date) to authenticated;
grant execute on function public.trial_balance(uuid, date, boolean, boolean) to authenticated;
