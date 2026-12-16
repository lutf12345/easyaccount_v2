-- Two shops. Burger Abang has a member for every role; Rival Burger's owner
-- is the outsider. Run as the superuser after the migrations up to 20261210;
-- the RPCs act as whoever request.jwt.claim.sub names.
\set ON_ERROR_STOP 1

-- Supabase grants these on storage.objects; the stub doesn't.
grant select, insert on storage.objects to authenticated;

insert into auth.users (email, email_confirmed_at) values
  ('owner@shop.my', now()), ('manager@shop.my', now()), ('accountant@shop.my', now()),
  ('cashier@shop.my', now()), ('stock@shop.my', now()), ('viewer@shop.my', now()),
  ('rival@other.my', now());
-- Sign-ups start pending (20261210); approve them all.
update public.profiles set status = 'active';

create function pg_temp.act_as(p_email text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', (select id::text from auth.users where email = p_email), false);
$$;

create function pg_temp.join_as(p_email text, p_role text) returns void language plpgsql as $$
declare
  v_code text;
begin
  perform pg_temp.act_as('owner@shop.my');
  v_code := public.create_invite((select id from public.companies where name = 'Burger Abang'), p_role);
  perform pg_temp.act_as(p_email);
  perform public.accept_invite(v_code);
end $$;

select pg_temp.act_as('owner@shop.my');
select public.create_company('Burger Abang');
select pg_temp.act_as('rival@other.my');
select public.create_company('Rival Burger');
select pg_temp.join_as('manager@shop.my', 'manager');
select pg_temp.join_as('accountant@shop.my', 'accountant');
select pg_temp.join_as('cashier@shop.my', 'cashier');
select pg_temp.join_as('stock@shop.my', 'inventory_staff');
select pg_temp.join_as('viewer@shop.my', 'viewer');

do $$ begin
  assert (select count(*) from public.company_members m join public.companies c on c.id = m.company_id
          where c.name = 'Burger Abang') = 6, 'every role joined Burger Abang';
end $$;
