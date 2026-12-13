-- eazyAccounting: append-only audit log. docs/PLAN.md section 4.9.

create table public.audit_logs (
  id           bigint generated always as identity primary key,
  business_id  uuid references public.businesses (id) on delete cascade,
  actor_id     uuid default auth.uid(),
  action       text not null,          -- INSERT / UPDATE / DELETE, or an RPC action name
  table_name   text,
  record_id    text,
  old_data     jsonb,
  new_data     jsonb,
  created_at   timestamptz not null default now()
);
create index audit_logs_business_idx on public.audit_logs (business_id, created_at desc);

create or replace function public.audit_row()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row jsonb := case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end;
begin
  insert into public.audit_logs (business_id, action, table_name, record_id, old_data, new_data)
  values (
    case when tg_table_name = 'businesses' then (v_row ->> 'id')::uuid
         else (v_row ->> 'business_id')::uuid end,
    tg_op,
    tg_table_name,
    coalesce(v_row ->> 'id', v_row ->> 'business_id'),
    case when tg_op <> 'INSERT' then to_jsonb(old) end,
    case when tg_op <> 'DELETE' then to_jsonb(new) end
  );
  return null;
end;
$$;

-- Nobody, including the service role, may rewrite history.
create or replace function public.audit_logs_append_only()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'The audit log is append-only' using errcode = '42501';
end;
$$;

create trigger audit_logs_no_update before update or delete on public.audit_logs
  for each row execute function public.audit_logs_append_only();

-- Audited tables. Ledger lines are covered by their entry (they cannot change
-- after posting).
create trigger audit_businesses          after insert or update or delete on public.businesses          for each row execute function public.audit_row();
create trigger audit_business_settings   after insert or update or delete on public.business_settings   for each row execute function public.audit_row();
create trigger audit_branches            after insert or update or delete on public.branches            for each row execute function public.audit_row();
create trigger audit_business_members    after insert or update or delete on public.business_members    for each row execute function public.audit_row();
create trigger audit_role_permissions    after insert or update or delete on public.role_permissions    for each row execute function public.audit_row();
create trigger audit_invitations         after insert or update or delete on public.invitations         for each row execute function public.audit_row();
create trigger audit_accounts            after insert or update or delete on public.accounts            for each row execute function public.audit_row();
create trigger audit_accounting_periods  after insert or update or delete on public.accounting_periods  for each row execute function public.audit_row();
create trigger audit_journal_entries     after insert or update or delete on public.journal_entries     for each row execute function public.audit_row();

alter table public.audit_logs enable row level security;

-- Only the owner (users.manage) reads the audit log; nobody writes directly.
create policy audit_logs_select on public.audit_logs for select to authenticated
  using (public.has_permission(business_id, 'users.manage'));
