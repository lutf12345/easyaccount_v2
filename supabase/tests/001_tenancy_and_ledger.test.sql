-- pgTAP tests for Phase 1: data isolation, permissions and ledger rules.
-- Run with `supabase test db` once the local stack is set up.
-- NOT YET RUN: written before a database was available.

begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(27);

-- ---------------------------------------------------------------------------
-- Fixtures: two businesses, each with an owner; business A has a cashier.
-- ---------------------------------------------------------------------------
insert into auth.users (id, email, aud, role, email_confirmed_at) values
  ('99999999-9999-4999-8999-999999999999', 'admin@eazyaccounting.test',     'authenticated', 'authenticated', now()),
  ('11111111-1111-4111-8111-111111111111', 'owner.a@eazyaccounting.test',   'authenticated', 'authenticated', now()),
  ('22222222-2222-4222-8222-222222222222', 'owner.b@eazyaccounting.test',   'authenticated', 'authenticated', now()),
  ('33333333-3333-4333-8333-333333333333', 'cashier.a@eazyaccounting.test', 'authenticated', 'authenticated', now());
insert into public.platform_admins (user_id) values ('99999999-9999-4999-8999-999999999999');

create function pg_temp.act_as(p_user uuid, p_email text) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims',
                    json_build_object('sub', p_user, 'email', p_email, 'role', 'authenticated')::text, true);
$$;

select pg_temp.act_as('11111111-1111-4111-8111-111111111111', 'owner.a@eazyaccounting.test');
create temp table req_a as select public.request_shop('Owner A', '012-345 6789', 'Burger A') as id;
grant select on req_a to authenticated;

select pg_temp.act_as('22222222-2222-4222-8222-222222222222', 'owner.b@eazyaccounting.test');
create temp table req_b as select public.request_shop('Owner B', '012-345 6780', 'Burger B') as id;
grant select on req_b to authenticated;

-- Owner B cannot approve a shop, and nothing opens before approval.
select throws_ok('select public.approve_shop((select id from req_b))', '42501', null,
                 'an applicant cannot approve their own shop');
select is((select count(*)::int from public.businesses), 0, 'no shop before approval');

select pg_temp.act_as('99999999-9999-4999-8999-999999999999', 'admin@eazyaccounting.test');
create temp table ids as select public.approve_shop((select id from req_a)) as business_a;
create temp table ids_b as select public.approve_shop((select id from req_b)) as business_b;
grant select on ids, ids_b to authenticated;
select is((select count(*)::int from public.businesses), 0, 'the admin sees no shop records');

-- Owner A invites the cashier; the cashier accepts.
select pg_temp.act_as('11111111-1111-4111-8111-111111111111', 'owner.a@eazyaccounting.test');
create temp table invite as
  select public.invite_member((select business_a from ids),
                              'cashier.a@eazyaccounting.test', 'cashier') as token;
grant select on invite to authenticated;

select pg_temp.act_as('33333333-3333-4333-8333-333333333333', 'cashier.a@eazyaccounting.test');
select is(public.accept_invitation((select token from invite)),
          (select business_a from ids),
          'cashier accepts the invitation into business A');

-- ---------------------------------------------------------------------------
-- Sign-up seeds the business
-- ---------------------------------------------------------------------------
select pg_temp.act_as('11111111-1111-4111-8111-111111111111', 'owner.a@eazyaccounting.test');
select is((select count(*)::int from public.accounts where business_id = (select business_a from ids)),
          74, 'default chart of accounts is seeded');
select is((select count(*)::int from public.branches where business_id = (select business_a from ids) and is_default),
          1, 'one default branch');
select is((select role::text from public.business_members where user_id = auth.uid()),
          'owner', 'creator is the owner');

-- ---------------------------------------------------------------------------
-- Isolation: A cannot see or touch B
-- ---------------------------------------------------------------------------
select is((select count(*)::int from public.businesses), 1, 'owner A sees only business A');
select is((select count(*)::int from public.accounts where business_id = (select business_b from ids_b)),
          0, 'owner A sees none of business B''s accounts');
select throws_ok(
  format($q$select public.post_manual_journal(%L, current_date, 'x', '[]'::jsonb, 'k')$q$,
         (select business_b from ids_b)),
  '42501', null, 'owner A cannot post into business B');

-- ---------------------------------------------------------------------------
-- Ledger rules
-- ---------------------------------------------------------------------------
create temp table acct as
  select code, id from public.accounts where business_id = (select business_a from ids);
grant select on acct to authenticated;

create function pg_temp.lines(p_dr text, p_cr text, p_dr_amt text, p_cr_amt text) returns jsonb language sql as $$
  select jsonb_build_array(
    jsonb_build_object('account_id', (select id from acct where code = p_dr), 'debit', p_dr_amt),
    jsonb_build_object('account_id', (select id from acct where code = p_cr), 'credit', p_cr_amt));
$$;

create temp table e1 as
  select public.post_manual_journal((select business_a from ids), current_date,
                                    'Owner capital', pg_temp.lines('1100', '3000', '60000.00', '60000.00'), 'cap-1') as id;
grant select on e1 to authenticated;

select isnt((select id from e1), null, 'balanced entry posts');
select is(public.post_manual_journal((select business_a from ids), current_date,
                                     'Owner capital', pg_temp.lines('1100', '3000', '60000.00', '60000.00'), 'cap-1'),
          (select id from e1), 'same idempotency key returns the same entry');
select is((select count(*)::int from public.journal_entries where idempotency_key = 'cap-1'), 1,
          'retry did not post twice');

select throws_ok(
  format($q$select public.post_manual_journal(%L, current_date, 'Bad', %L::jsonb, 'bad-1')$q$,
         (select business_a from ids),
         pg_temp.lines('1000', '4000', '10.00', '9.99')),
  '23514', null, 'unbalanced entry is rejected');

select throws_ok(
  format($q$select public.post_manual_journal(%L, current_date, 'Bad', %L::jsonb, 'bad-2')$q$,
         (select business_a from ids),
         pg_temp.lines('1000', '4000', '1.005', '1.005')),
  '22023', null, 'more than 2 decimal places is rejected');

-- No update policy exists, so this changes nothing.
update public.journal_entries set description = 'edited' where id = (select id from e1);
select is((select description from public.journal_entries where id = (select id from e1)),
          'Owner capital', 'posted entry is unchanged');

select throws_ok(
  format($q$insert into public.journal_entry_lines (business_id, entry_id, line_no, account_id, debit)
            values (%L, %L, 9, %L, 1)$q$,
         (select business_a from ids), (select id from e1),
         (select id from acct where code = '1000')),
  '42501', null, 'clients cannot add lines to the ledger');

-- Reversal
create temp table r1 as
  select public.reverse_journal_entry((select id from e1), current_date, 'Keyed in error', 'rev-1') as id;
grant select on r1 to authenticated;
select is((select reversed_by_entry_id from public.journal_entries where id = (select id from e1)),
          (select id from r1), 'original is linked to its reversal');
select is((select net from public.account_balances((select business_a from ids), current_date)
           where code = '1100'),
          0::numeric, 'bank nets to zero after reversal');
select throws_ok(
  format($q$select public.reverse_journal_entry(%L, current_date, 'again', 'rev-2')$q$, (select id from e1)),
  '22023', null, 'cannot reverse twice');

-- Trial balance stays balanced
select is((select sum(debit) - sum(credit) from public.trial_balance((select business_a from ids), current_date)),
          null::numeric, 'trial balance is empty after full reversal');

-- Closed periods
select lives_ok(
  format($q$select public.close_accounting_period(%L, date '2026-01-01', date '2026-01-31')$q$,
         (select business_a from ids)),
  'owner closes January');
select throws_ok(
  format($q$select public.post_manual_journal(%L, date '2026-01-15', 'Late', %L::jsonb, 'late-1')$q$,
         (select business_a from ids),
         pg_temp.lines('6000', '1100', '100.00', '100.00')),
  '42501', null, 'cannot post into a closed period');

-- ---------------------------------------------------------------------------
-- Cashier permissions
-- ---------------------------------------------------------------------------
select pg_temp.act_as('33333333-3333-4333-8333-333333333333', 'cashier.a@eazyaccounting.test');
select is((select count(*)::int from public.journal_entries), 0, 'cashier cannot read the journal');
select throws_ok(
  format($q$select public.post_manual_journal(%L, current_date, 'x', '[]'::jsonb, 'c-1')$q$,
         (select business_a from ids)),
  '42501', null, 'cashier cannot post journals');
select throws_ok(
  format($q$select * from public.account_balances(%L, current_date)$q$,
         (select business_a from ids)),
  '42501', null, 'cashier cannot read balances');

-- Audit log
select pg_temp.act_as('11111111-1111-4111-8111-111111111111', 'owner.a@eazyaccounting.test');
select ok((select count(*) from public.audit_logs where table_name = 'journal_entries') >= 2,
          'journal postings are audited');

select * from finish();
rollback;
