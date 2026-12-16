-- The bug, before 20261211: managers may record expenses but not upload receipts.
\set ON_ERROR_STOP 1
select set_config('request.jwt.claim.sub', (select id::text from auth.users where email = 'manager@shop.my'), false);
do $$ begin
  assert public.can((select id from public.companies where name = 'Burger Abang'), 'expenses'), 'manager has expenses';
end $$;
select pg_temp.expect('manager@shop.my', false, 'old policy refuses a manager''s receipt');
select pg_temp.expect('owner@shop.my', true, 'old policy allows the owner');
\echo BEFORE: manager receipt upload refused, as reported
