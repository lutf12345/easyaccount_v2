-- Run after the migrations up to 20261209 and seed.sql, then the new migration.
\set ON_ERROR_STOP 1
create or replace function pg_temp.as_user(p_email text) returns void language plpgsql security definer as $$
begin
  perform set_config('request.jwt.claim.sub', (select id::text from auth.users where email = p_email), false);
end $$;
create or replace function pg_temp.expect_error(p_sql text, p_msg text) returns void language plpgsql as $$
begin
  execute p_sql;
  raise exception 'expected % from: %', p_msg, p_sql;
exception when others then
  if sqlerrm <> p_msg then raise exception 'expected %, got % from: %', p_msg, sqlerrm, p_sql; end if;
end $$;
grant execute on all functions in schema pg_temp to authenticated;

-- Backfill.
select email, status, is_admin from public.profiles order by email;
do $$ begin
  assert (select status from public.profiles where email = 'owner@shop.my') = 'active', 'confirmed owner active';
  assert (select status from public.profiles where email = 'old@shop.my') = 'active', 'unconfirmed with shop active';
  assert (select status from public.profiles where email = 'lurker@shop.my') = 'pending', 'unconfirmed no shop pending';
end $$;

-- First admin by hand.
update public.profiles set is_admin = true, status = 'active' where email = 'admin@sys.my';

-- New sign-up after the migration: pending via trigger, name from metadata.
insert into auth.users (email, raw_user_meta_data) values ('new@shop.my', '{"full_name":" Siti "}');
do $$ begin
  assert (select status from public.profiles where email = 'new@shop.my') = 'pending';
  assert (select full_name from public.profiles where email = 'new@shop.my') = 'Siti';
end $$;

-- Existing owner still works.
set role authenticated;
select pg_temp.as_user('owner@shop.my');
do $$ begin
  assert (select count(*) from public.companies) = 1, 'owner sees own shop';
  assert (select count(*) from public.accounts) > 0, 'owner sees accounts';
  assert (public.my_account() ->> 'status') = 'active';
  assert (public.my_account() ->> 'is_admin') = 'false';
  assert (select count(*) from public.profiles) = 1, 'sees only own profile';
end $$;
select pg_temp.expect_error('select * from public.admin_list_users()', 'not_allowed');

-- Owner makes an invite for the new user.
select public.create_invite((select id from public.companies limit 1), 'cashier') as code \gset

-- Pending user: blocked from shops.
select pg_temp.as_user('new@shop.my');
do $$ begin
  assert (public.my_account() ->> 'status') = 'pending';
end $$;
select pg_temp.expect_error($q$select public.create_company('Pending Burger')$q$, 'account_not_active');
select pg_temp.expect_error(format('select public.accept_invite(%L)', :'code'), 'account_not_active');

-- Admin approves.
select pg_temp.as_user('admin@sys.my');
do $$ begin
  assert (public.my_account() ->> 'is_admin') = 'true';
  assert (select count(*) from public.admin_list_users()) = 5;
  assert (select count(*) from public.profiles) = 5, 'admin sees all profiles';
end $$;
select email, status, company_name, role from public.admin_list_users();
select public.admin_set_status((select user_id from public.profiles where email = 'new@shop.my'), 'active');
select pg_temp.expect_error($q$select public.admin_set_status(auth.uid(), 'disabled')$q$, 'cannot_change_self');
select pg_temp.expect_error($q$select public.admin_set_admin(auth.uid(), false)$q$, 'cannot_change_self');
select pg_temp.expect_error($q$select public.admin_set_admin((select user_id from public.profiles where email = 'lurker@shop.my'), true)$q$, 'account_not_active');
select pg_temp.expect_error($q$select public.admin_set_status((select user_id from public.profiles where email = 'new@shop.my'), 'pending')$q$, 'invalid_status');

-- Approved user joins with the code.
select pg_temp.as_user('new@shop.my');
select public.accept_invite(:'code') is not null as joined;
do $$ begin
  assert (select count(*) from public.companies) = 1, 'joined user sees the shop';
end $$;

-- Admin disables the owner.
select pg_temp.as_user('admin@sys.my');
select public.admin_set_status((select user_id from public.profiles where email = 'owner@shop.my'), 'disabled', ' Left the shop ');
select pg_temp.as_user('owner@shop.my');
do $$ begin
  assert (public.my_account() ->> 'status') = 'disabled';
  assert (public.my_account() ->> 'reason') = 'Left the shop';
  assert (select count(*) from public.companies) = 0, 'disabled sees no shop';
  assert (select count(*) from public.accounts) = 0, 'disabled sees no accounts';
  assert (select count(*) from public.company_members) = 0, 'disabled sees no members';
end $$;
select pg_temp.expect_error($q$select public.create_invite((select company_id from public.company_members limit 1), 'viewer')$q$, 'not_allowed');

-- Re-enable; admin flag round trip; the log.
select pg_temp.as_user('admin@sys.my');
select public.admin_set_status((select user_id from public.profiles where email = 'owner@shop.my'), 'active');
select public.admin_set_admin((select user_id from public.profiles where email = 'owner@shop.my'), true);
select public.admin_set_admin((select user_id from public.profiles where email = 'owner@shop.my'), false);
select action, target_email, reason from public.admin_audit_logs order by created_at, action;
do $$ begin
  assert (select count(*) from public.admin_audit_logs) = 5;
  assert (select status_reason from public.profiles where email = 'owner@shop.my') is null;
end $$;
select pg_temp.as_user('owner@shop.my');
do $$ begin
  assert (select count(*) from public.companies) = 1, 'owner back in';
  assert (select count(*) from public.admin_audit_logs) = 0, 'log hidden from non-admins';
end $$;

-- Direct writes to profiles are refused.
update public.profiles set is_admin = true where email = 'owner@shop.my';
do $$ begin
  assert not (select is_admin from public.profiles where email = 'owner@shop.my'), 'no self-promotion';
end $$;
reset role;

-- Email change follows.
update auth.users set email = 'boss@shop.my' where email = 'owner@shop.my';
do $$ begin
  assert exists (select 1 from public.profiles where email = 'boss@shop.my');
end $$;
\echo ALL CHECKS PASSED
