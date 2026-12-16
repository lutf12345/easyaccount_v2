\set ON_ERROR_STOP 1
insert into auth.users (email, email_confirmed_at) values
  ('owner@shop.my', now()),
  ('admin@sys.my', now());
insert into auth.users (email) values ('old@shop.my'), ('lurker@shop.my');
select id as owner from auth.users where email = 'owner@shop.my' \gset
select id as old from auth.users where email = 'old@shop.my' \gset

set role authenticated;
select set_config('request.jwt.claim.sub', :'owner', false);
select public.create_company('Burger Abang');
select set_config('request.jwt.claim.sub', :'old', false);
select public.create_company('Old Burger');
reset role;
