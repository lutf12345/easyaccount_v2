-- Phase 2: general journal (double entry).
--
-- Rules enforced here, not in the app:
--   * every line is either a debit or a credit, never both;
--   * an entry is posted only when it has 2+ lines and debits = credits;
--   * posted entries and their lines can never change or be deleted —
--     a mistake is corrected with a reversing entry;
--   * entries are numbered per company, in posting order, without gaps;
--   * an entry posts only into an open fiscal year.
--
-- Clients read with SELECT and write only through the RPCs below.

-- ---------------------------------------------------------------------------
-- Types
-- ---------------------------------------------------------------------------
create type public.entry_type as enum ('general', 'adjusting', 'closing', 'reversing');
create type public.entry_status as enum ('draft', 'posted');

-- Lets journal lines reference (company_id, id), so a line can only use
-- an account of its own company.
alter table public.accounts
  add constraint accounts_company_id_id_key unique (company_id, id);

-- ---------------------------------------------------------------------------
-- Fiscal years. Created on demand when an entry is posted (fiscal_year_for)
-- and closed by the year-end close (phase 4).
-- ---------------------------------------------------------------------------
create table public.fiscal_years (
  id         uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  start_date date not null,
  end_date   date not null,
  is_closed  boolean not null default false,
  closed_at  timestamptz,
  created_at timestamptz not null default now(),
  check (end_date > start_date),
  unique (company_id, start_date)
);

-- Changing the start month after books exist would create overlapping years.
create function public.companies_lock_fiscal_start()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.fiscal_year_start_month <> old.fiscal_year_start_month
     and exists (select 1 from public.fiscal_years f where f.company_id = new.id) then
    raise exception 'fiscal_start_locked' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

create trigger companies_lock_fiscal_start
  before update on public.companies
  for each row execute function public.companies_lock_fiscal_start();

-- ---------------------------------------------------------------------------
-- Journal entries (header)
-- ---------------------------------------------------------------------------
create table public.journal_entries (
  id             uuid primary key default gen_random_uuid(),
  company_id     uuid not null references public.companies (id) on delete cascade,
  -- Assigned when posted: 1, 2, 3… per company.
  entry_no       integer,
  entry_date     date not null,
  description    text not null check (length(btrim(description)) between 1 and 500),
  reference      text check (reference is null or length(reference) <= 50),
  entry_type     public.entry_type not null default 'general',
  status         public.entry_status not null default 'draft',
  fiscal_year_id uuid references public.fiscal_years (id),
  -- Set on a reversing entry: the posted entry it cancels.
  reversal_of    uuid references public.journal_entries (id),
  created_by     uuid not null references auth.users (id),
  posted_by      uuid references auth.users (id),
  posted_at      timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (company_id, id),
  unique (company_id, entry_no),
  check (
    (status = 'posted') = (entry_no is not null and posted_at is not null and fiscal_year_id is not null)
  )
);

-- An entry can be reversed once.
create unique index journal_entries_one_reversal
  on public.journal_entries (reversal_of) where reversal_of is not null;

create index journal_entries_company_date_idx
  on public.journal_entries (company_id, entry_date desc, entry_no desc);

create trigger journal_entries_set_updated_at
  before update on public.journal_entries
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Journal lines
-- ---------------------------------------------------------------------------
create table public.journal_lines (
  id         uuid primary key default gen_random_uuid(),
  company_id uuid not null,
  entry_id   uuid not null,
  line_no    smallint not null check (line_no > 0),
  account_id uuid not null,
  debit      numeric(18, 2) not null default 0 check (debit >= 0),
  credit     numeric(18, 2) not null default 0 check (credit >= 0),
  memo       text check (memo is null or length(memo) <= 200),
  check ((debit > 0) <> (credit > 0)),
  unique (entry_id, line_no),
  foreign key (company_id, entry_id)
    references public.journal_entries (company_id, id) on delete cascade,
  -- RESTRICT: an account with lines can't be deleted (deactivate it instead).
  foreign key (company_id, account_id)
    references public.accounts (company_id, id) on delete restrict
);

create index journal_lines_account_idx on public.journal_lines (company_id, account_id);

-- ---------------------------------------------------------------------------
-- Posted entries are immutable
-- ---------------------------------------------------------------------------
create function public.journal_entries_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.status = 'posted' then
    raise exception 'entry_posted' using errcode = 'P0001';
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  if new.company_id <> old.company_id then
    raise exception 'company_id cannot change' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger journal_entries_guard
  before update or delete on public.journal_entries
  for each row execute function public.journal_entries_guard();

create function public.journal_lines_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_entry_ids uuid[];
begin
  -- An UPDATE could move a line between entries: check both.
  v_entry_ids := case tg_op
    when 'INSERT' then array[new.entry_id]
    when 'DELETE' then array[old.entry_id]
    else array[old.entry_id, new.entry_id]
  end;
  if exists (
    select 1
    from public.journal_entries e
    where e.status = 'posted' and e.id = any (v_entry_ids)
  ) then
    raise exception 'entry_posted' using errcode = 'P0001';
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

create trigger journal_lines_guard
  before insert or update or delete on public.journal_lines
  for each row execute function public.journal_lines_guard();

-- ---------------------------------------------------------------------------
-- Computed fields for the app (PostgREST: select=*,reversed_by_no,...)
-- ---------------------------------------------------------------------------
-- Number of the entry that reversed this one, if any.
create function public.reversed_by_no(public.journal_entries)
returns integer
language sql
stable
set search_path = ''
as $$
  select r.entry_no from public.journal_entries r where r.reversal_of = $1.id;
$$;

-- Number of the entry this one reverses, if it is a reversal.
create function public.reversal_of_no(public.journal_entries)
returns integer
language sql
stable
set search_path = ''
as $$
  select o.entry_no from public.journal_entries o where o.id = $1.reversal_of;
$$;

-- ---------------------------------------------------------------------------
-- Row level security: members read; writes only through the RPCs.
-- ---------------------------------------------------------------------------
alter table public.fiscal_years    enable row level security;
alter table public.journal_entries enable row level security;
alter table public.journal_lines   enable row level security;

create policy fiscal_years_select on public.fiscal_years
  for select to authenticated
  using (public.is_company_member(company_id));

create policy journal_entries_select on public.journal_entries
  for select to authenticated
  using (public.is_company_member(company_id));

-- Drafts may be discarded by people who can edit the books.
create policy journal_entries_delete_draft on public.journal_entries
  for delete to authenticated
  using (
    status = 'draft'
    and public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[])
  );

create policy journal_lines_select on public.journal_lines
  for select to authenticated
  using (public.is_company_member(company_id));

-- ---------------------------------------------------------------------------
-- Internal: the fiscal year that contains p_date, created if missing.
-- Raises fiscal_year_closed when that year is closed.
-- ---------------------------------------------------------------------------
create function public.fiscal_year_for(p_company_id uuid, p_date date)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id          uuid;
  v_closed      boolean;
  v_start_month smallint;
  v_start       date;
begin
  select f.id, f.is_closed into v_id, v_closed
  from public.fiscal_years f
  where f.company_id = p_company_id
    and p_date between f.start_date and f.end_date;

  if v_id is null then
    select c.fiscal_year_start_month into v_start_month
    from public.companies c
    where c.id = p_company_id;

    v_start := make_date(
      extract(year from p_date)::integer
        - case when extract(month from p_date) < v_start_month then 1 else 0 end,
      v_start_month,
      1
    );

    insert into public.fiscal_years (company_id, start_date, end_date)
    values (p_company_id, v_start, (v_start + interval '1 year' - interval '1 day')::date)
    on conflict (company_id, start_date) do nothing;

    select f.id, f.is_closed into v_id, v_closed
    from public.fiscal_years f
    where f.company_id = p_company_id
      and p_date between f.start_date and f.end_date;
  end if;

  if v_closed then
    raise exception 'fiscal_year_closed' using errcode = 'P0001';
  end if;
  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- Internal: validate a draft and post it.
-- ---------------------------------------------------------------------------
create function public.post_entry_internal(p_entry_id uuid)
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
  if exists (
    select 1
    from public.journal_lines l
    join public.accounts a on a.id = l.account_id
    where l.entry_id = p_entry_id and not a.is_active
  ) then
    raise exception 'account_inactive' using errcode = 'P0001';
  end if;

  v_fy := public.fiscal_year_for(v_entry.company_id, v_entry.entry_date);

  -- Serialize numbering per company.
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

revoke execute on function public.fiscal_year_for(uuid, date) from public, anon, authenticated;
revoke execute on function public.post_entry_internal(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- save_journal_entry(): create or update a draft with its lines, and
-- optionally post it, in one transaction.
--
-- p_lines: [{"account_id": "...", "debit": "100.00", "credit": "0", "memo": "..."}]
-- ---------------------------------------------------------------------------
create function public.save_journal_entry(
  p_company_id  uuid,
  p_entry_id    uuid,
  p_entry_date  date,
  p_description text,
  p_reference   text,
  p_entry_type  text,
  p_lines       jsonb,
  p_post        boolean default false
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id   uuid := p_entry_id;
  v_type public.entry_type;
begin
  if not public.has_company_role(p_company_id, array['owner', 'accountant']::public.member_role[]) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;

  v_type := coalesce(p_entry_type, 'general')::public.entry_type;
  -- Closing and reversing entries are generated by the system only.
  if v_type not in ('general', 'adjusting') then
    raise exception 'invalid_entry_type' using errcode = 'P0001';
  end if;

  if jsonb_typeof(p_lines) is distinct from 'array' then
    raise exception 'invalid_lines' using errcode = 'P0001';
  end if;

  if v_id is null then
    insert into public.journal_entries (company_id, entry_date, description, reference, entry_type, created_by)
    values (p_company_id, p_entry_date, btrim(p_description), nullif(btrim(p_reference), ''), v_type, auth.uid())
    returning id into v_id;
  else
    update public.journal_entries
    set entry_date = p_entry_date,
        description = btrim(p_description),
        reference = nullif(btrim(p_reference), ''),
        entry_type = v_type
    where id = v_id and company_id = p_company_id and status = 'draft';
    if not found then
      raise exception 'entry_not_draft' using errcode = 'P0001';
    end if;
    delete from public.journal_lines where entry_id = v_id;
  end if;

  insert into public.journal_lines (company_id, entry_id, line_no, account_id, debit, credit, memo)
  select p_company_id,
         v_id,
         t.ord::smallint,
         (t.line ->> 'account_id')::uuid,
         coalesce(nullif(t.line ->> 'debit', '')::numeric, 0),
         coalesce(nullif(t.line ->> 'credit', '')::numeric, 0),
         nullif(btrim(t.line ->> 'memo'), '')
  from jsonb_array_elements(p_lines) with ordinality as t (line, ord);

  if p_post then
    perform public.post_entry_internal(v_id);
  end if;

  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- post_journal_entry(): post an existing draft.
-- ---------------------------------------------------------------------------
create function public.post_journal_entry(p_entry_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid;
begin
  select e.company_id into v_company_id from public.journal_entries e where e.id = p_entry_id;
  if v_company_id is null
     or not public.has_company_role(v_company_id, array['owner', 'accountant']::public.member_role[]) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  perform public.post_entry_internal(p_entry_id);
end;
$$;

-- ---------------------------------------------------------------------------
-- reverse_journal_entry(): post a mirror entry (debits ↔ credits) dated
-- p_entry_date, which cancels a posted entry. Returns the new entry id.
-- ---------------------------------------------------------------------------
create function public.reverse_journal_entry(p_entry_id uuid, p_entry_date date)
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
  if v_entry.entry_type in ('reversing', 'closing') then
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

revoke execute on function public.save_journal_entry(uuid, uuid, date, text, text, text, jsonb, boolean) from public, anon;
revoke execute on function public.post_journal_entry(uuid) from public, anon;
revoke execute on function public.reverse_journal_entry(uuid, date) from public, anon;
grant execute on function public.save_journal_entry(uuid, uuid, date, text, text, text, jsonb, boolean) to authenticated;
grant execute on function public.post_journal_entry(uuid) to authenticated;
grant execute on function public.reverse_journal_entry(uuid, date) to authenticated;
