-- After 20261211: receipt uploads follow can(…, 'expenses').
\set ON_ERROR_STOP 1

-- The roles that may record expenses may attach receipts.
select pg_temp.expect('owner@shop.my', true, 'owner uploads');
select pg_temp.expect('accountant@shop.my', true, 'accountant uploads');
select pg_temp.expect('manager@shop.my', true, 'manager uploads (the fix)');

-- The rest may not.
select pg_temp.expect('cashier@shop.my', false, 'cashier refused');
select pg_temp.expect('stock@shop.my', false, 'inventory staff refused');
select pg_temp.expect('viewer@shop.my', false, 'viewer refused');

-- Only into their own shop's folder.
select pg_temp.expect('rival@other.my', false, 'other shop''s owner refused');
select pg_temp.expect('manager@shop.my', false, 'manager refused in another shop', 'Rival Burger');
select pg_temp.expect('manager@shop.my', false, 'folder that is not a shop id refused', null, 'not-a-uuid');

-- A disabled account loses the right (can() checks is_active()).
update public.profiles set status = 'disabled' where email = 'manager@shop.my';
select pg_temp.expect('manager@shop.my', false, 'disabled manager refused');
update public.profiles set status = 'active' where email = 'manager@shop.my';

-- Other buckets are untouched: no insert policy lets anyone in.
do $$ begin
  perform set_config('request.jwt.claim.sub', (select id::text from auth.users where email = 'owner@shop.my'), true);
  set local role authenticated;
  begin
    insert into storage.objects (bucket_id, name)
    values ('avatars', (select id::text from public.companies where name = 'Burger Abang') || '/x.jpg');
    raise exception 'other bucket accepted an upload';
  exception when sqlstate '42501' then null;
  end;
  reset role;
end $$;

\echo ALL CHECKS PASSED
