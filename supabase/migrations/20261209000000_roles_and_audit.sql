-- BurgerBoss M6: roles, joining a shop with an invite code, and an audit log.
--
-- Roles (member_role): owner, manager, accountant, cashier, inventory_staff,
-- viewer. What each may do lives in one place, public.can(); the RPCs and
-- write policies below call it. Reads stay open to every member (the app
-- hides screens by role).

-- ---------------------------------------------------------------------------
-- 1. New roles. Not referenced as enum literals in this transaction (a new
--    enum value can't be used before commit); can() compares text.
-- ---------------------------------------------------------------------------
alter type public.member_role add value if not exists 'manager';
alter type public.member_role add value if not exists 'cashier';
alter type public.member_role add value if not exists 'inventory_staff';

-- ---------------------------------------------------------------------------
-- 2. can(): the permission matrix.
--   books      journal, chart of accounts, closing, owner money  owner, accountant
--   sell       ring up sales                                     owner, manager, accountant, cashier
--   undo_sale  void / refund                                     owner, manager, accountant
--   expenses   record / pay / cancel expenses                    owner, manager, accountant
--   pay        pay suppliers, card payouts                       owner, manager, accountant
--   stock      buy stock, waste, count, starting stock           owner, manager, accountant, inventory_staff
--   menu       products, recipes, items, categories, methods     owner, manager, accountant
--   audit      read the audit log                                owner, manager, accountant
--   members    invite, change roles, remove                      owner
-- ---------------------------------------------------------------------------
create function public.can(p_company_id uuid, p_action text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_role text;
begin
  select m.role::text into v_role
  from public.company_members m
  where m.company_id = p_company_id and m.user_id = auth.uid();
  if v_role is null then
    return false;
  end if;
  return v_role = any (case p_action
    when 'books'     then array['owner', 'accountant']
    when 'sell'      then array['owner', 'manager', 'accountant', 'cashier']
    when 'undo_sale' then array['owner', 'manager', 'accountant']
    when 'expenses'  then array['owner', 'manager', 'accountant']
    when 'pay'       then array['owner', 'manager', 'accountant']
    when 'stock'     then array['owner', 'manager', 'accountant', 'inventory_staff']
    when 'menu'      then array['owner', 'manager', 'accountant']
    when 'audit'     then array['owner', 'manager', 'accountant']
    when 'members'   then array['owner']
    else array[]::text[]
  end);
end;
$$;

revoke execute on function public.can(uuid, text) from public, anon;
grant execute on function public.can(uuid, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Members: email shown in the members list; invites by code.
-- ---------------------------------------------------------------------------
alter table public.company_members add column email text;
update public.company_members m set email = (select u.email from auth.users u where u.id = m.user_id);

create table public.company_invites (
  id         uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  code       text not null unique check (code ~ '^[A-Z0-9]{8}$'),
  role       public.member_role not null,
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '7 days',
  used_by    uuid references auth.users (id),
  used_at    timestamptz
);

alter table public.company_invites enable row level security;

create policy company_invites_select on public.company_invites
  for select to authenticated using (public.can(company_id, 'members'));

-- create_invite(): an 8-character code for one person to join with p_role.
create function public.create_invite(p_company_id uuid, p_role text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text;
begin
  if not public.can(p_company_id, 'members') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if p_role not in ('manager', 'accountant', 'cashier', 'inventory_staff', 'viewer') then
    raise exception 'invalid_role' using errcode = 'P0001';
  end if;
  loop
    -- No 0/O or 1/I: easy to read out loud.
    select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + floor(random() * 32)::int, 1), '')
    into v_code from generate_series(1, 8);
    exit when not exists (select 1 from public.company_invites i where i.code = v_code);
  end loop;
  insert into public.company_invites (company_id, code, role, created_by)
  values (p_company_id, v_code, p_role::public.member_role, auth.uid());
  return v_code;
end;
$$;

-- accept_invite(): the signed-in user (with no shop yet) joins with the code's role.
create function public.accept_invite(p_code text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user   uuid := auth.uid();
  v_invite public.company_invites;
begin
  if v_user is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  if exists (select 1 from public.company_members where user_id = v_user) then
    raise exception 'already_has_company' using errcode = 'P0001';
  end if;
  select * into v_invite from public.company_invites
  where code = upper(btrim(p_code)) for update;
  if not found or v_invite.used_by is not null or v_invite.expires_at < now() then
    raise exception 'invalid_invite' using errcode = 'P0001';
  end if;
  insert into public.company_members (company_id, user_id, role, email)
  values (v_invite.company_id, v_user, v_invite.role, (select u.email from auth.users u where u.id = v_user));
  update public.company_invites set used_by = v_user, used_at = now() where id = v_invite.id;
  return v_invite.company_id;
end;
$$;

-- set_member_role() / remove_member(): the owner manages everyone but themselves.
create function public.set_member_role(p_company_id uuid, p_user_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.can(p_company_id, 'members') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if p_role not in ('manager', 'accountant', 'cashier', 'inventory_staff', 'viewer') then
    raise exception 'invalid_role' using errcode = 'P0001';
  end if;
  update public.company_members
  set role = p_role::public.member_role
  where company_id = p_company_id and user_id = p_user_id and role::text <> 'owner';
  if not found then
    raise exception 'member_not_found' using errcode = 'P0001';
  end if;
end;
$$;

create function public.remove_member(p_company_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.can(p_company_id, 'members') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  delete from public.company_members
  where company_id = p_company_id and user_id = p_user_id and role::text <> 'owner';
  if not found then
    raise exception 'member_not_found' using errcode = 'P0001';
  end if;
end;
$$;

revoke execute on function public.create_invite(uuid, text) from public, anon;
revoke execute on function public.accept_invite(text) from public, anon;
revoke execute on function public.set_member_role(uuid, uuid, text) from public, anon;
revoke execute on function public.remove_member(uuid, uuid) from public, anon;
grant execute on function public.create_invite(uuid, text) to authenticated;
grant execute on function public.accept_invite(text) to authenticated;
grant execute on function public.set_member_role(uuid, uuid, text) to authenticated;
grant execute on function public.remove_member(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 4. RPCs re-issued with role checks through can() (bodies otherwise as in
--    M3–M5), and create_company() storing the owner's email.
-- ---------------------------------------------------------------------------
create or replace function public.record_sale(
  p_company_id uuid,
  p_date       date,
  p_items      jsonb,
  p_discount   numeric,
  p_payments   jsonb,
  p_note       text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id       uuid := gen_random_uuid();
  v_no       integer;
  v_subtotal numeric;
  v_total    numeric;
  v_paid     numeric;
  v_discount numeric := coalesce(p_discount, 0);
  v_lines    jsonb;
  v_entry    uuid;
  v_cogs     uuid;
  v_desc     text;
  v_use      record;
  v_value    numeric;
  v_by_acc   jsonb := '{}'::jsonb;
  v_cost     numeric := 0;
begin
  if not public.can(p_company_id, 'sell') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'empty_sale' using errcode = 'P0001';
  end if;
  if jsonb_typeof(coalesce(p_payments, '[]')) <> 'array' then
    raise exception 'invalid_payments' using errcode = 'P0001';
  end if;

  create temp table if not exists _sale_items (product_id uuid, name text, qty integer, unit_price numeric) on commit drop;
  truncate pg_temp._sale_items;
  insert into pg_temp._sale_items
  select p.id, p.name, sum((t.i ->> 'qty')::integer), p.price
  from jsonb_array_elements(p_items) t (i)
  left join public.products p
    on p.id = (t.i ->> 'product_id')::uuid and p.company_id = p_company_id and p.is_active
  group by p.id, p.name, p.price;
  if exists (select 1 from pg_temp._sale_items where product_id is null or qty is null or qty <= 0) then
    raise exception 'invalid_items' using errcode = 'P0001';
  end if;

  select sum(qty * unit_price) into v_subtotal from pg_temp._sale_items;
  if v_discount < 0 or v_discount > v_subtotal or v_discount <> round(v_discount, 2) then
    raise exception 'invalid_discount' using errcode = 'P0001';
  end if;
  v_total := v_subtotal - v_discount;

  if exists (
    select 1
    from jsonb_array_elements(coalesce(p_payments, '[]')) t (p)
    left join public.payment_methods m
      on m.id = (t.p ->> 'payment_method_id')::uuid and m.company_id = p_company_id and m.is_active
    where m.id is null
       or coalesce((t.p ->> 'amount')::numeric, 0) <= 0
       or (t.p ->> 'amount')::numeric <> round((t.p ->> 'amount')::numeric, 2)
  ) then
    raise exception 'invalid_payments' using errcode = 'P0001';
  end if;
  select coalesce(sum((t.p ->> 'amount')::numeric), 0) into v_paid
  from jsonb_array_elements(coalesce(p_payments, '[]')) t (p);
  if v_paid <> v_total then
    raise exception 'payments_not_total' using errcode = 'P0001';
  end if;

  perform 1 from public.companies c where c.id = p_company_id for update;
  select coalesce(max(s.sale_no), 0) + 1 into v_no from public.sales s where s.company_id = p_company_id;

  insert into public.sales (id, company_id, sale_no, sale_date, subtotal, discount, total, note, cashier_id)
  values (v_id, p_company_id, v_no, p_date, v_subtotal, v_discount, v_total, nullif(btrim(p_note), ''), auth.uid());

  -- Unit cost per product: its recipe at current average cost.
  insert into public.sale_items (sale_id, line_no, company_id, product_id, name, qty, unit_price, line_total, unit_cost)
  select v_id, row_number() over (order by i.name)::smallint, p_company_id, i.product_id, i.name, i.qty, i.unit_price,
         i.qty * i.unit_price,
         coalesce((select sum(r.qty * ii.avg_unit_cost) from public.recipes r
                   join public.inventory_items ii on ii.id = r.item_id where r.product_id = i.product_id), 0)
  from pg_temp._sale_items i;

  insert into public.sale_payments (sale_id, line_no, payment_method_id, account_id, amount)
  select v_id, t.ord::smallint, m.id, m.account_id, (t.p ->> 'amount')::numeric
  from jsonb_array_elements(coalesce(p_payments, '[]')) with ordinality t (p, ord)
  join public.payment_methods m on m.id = (t.p ->> 'payment_method_id')::uuid;

  select coalesce(jsonb_agg(jsonb_build_object('account_id', x.account_id, 'amount', x.amount)), '[]'::jsonb)
  into v_lines
  from (
    select sp.account_id, sum(sp.amount) as amount
    from public.sale_payments sp where sp.sale_id = v_id
    group by sp.account_id
  ) x;
  v_lines := v_lines
    || jsonb_build_array(
         jsonb_build_object('account_id', public.system_account(p_company_id, 'sales_discount'), 'amount', v_discount),
         jsonb_build_object('account_id', public.system_account(p_company_id, 'sales'), 'amount', -v_subtotal)
       );

  select left('Sale #' || v_no || ': ' || string_agg(i.qty || '× ' || i.name, ', ' order by i.name), 500)
  into v_desc from pg_temp._sale_items i;

  v_entry := public.post_system_entry(p_company_id, p_date, v_desc, 'sale', v_id, v_lines);
  update public.sales set journal_entry_id = v_entry where id = v_id;

  -- Ingredients out of stock, one movement per item (all products merged).
  for v_use in
    select r.item_id, ii.inventory_account_id acc, sum(r.qty * i.qty) qty
    from pg_temp._sale_items i
    join public.recipes r on r.product_id = i.product_id
    join public.inventory_items ii on ii.id = r.item_id
    group by r.item_id, ii.inventory_account_id
  loop
    v_value := public.stock_out(v_use.item_id, v_use.qty, 'sale', p_date, v_id, 'Sale #' || v_no);
    v_by_acc := jsonb_set(v_by_acc, array[v_use.acc::text],
                          to_jsonb(coalesce((v_by_acc ->> v_use.acc::text)::numeric, 0) + v_value));
    v_cost := v_cost + v_value;
  end loop;

  if v_cost > 0 then
    select jsonb_agg(jsonb_build_object('account_id', k, 'amount', -(v::numeric)))
    into v_lines from jsonb_each_text(v_by_acc) e (k, v);
    v_cogs := public.post_system_entry(
      p_company_id, p_date, left('Cost of sale #' || v_no, 500), 'sale_cogs', v_id,
      v_lines || jsonb_build_array(jsonb_build_object('account_id', public.system_account(p_company_id, 'cogs'), 'amount', v_cost))
    );
    update public.sales set cogs_entry_id = v_cogs where id = v_id;
    perform public.stock_link_entry(v_id, v_cogs);
  end if;

  return jsonb_build_object('id', v_id, 'sale_no', v_no, 'total', v_total, 'cost', v_cost);
end;
$$;

create or replace function public.void_sale(p_sale_id uuid, p_date date, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sale  public.sales;
  v_entry uuid;
  v_mv    record;
  v_back  uuid := gen_random_uuid();
begin
  select * into v_sale from public.sales where id = p_sale_id for update;
  if not found or not public.can(v_sale.company_id, 'undo_sale') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if v_sale.status <> 'completed' then
    raise exception 'sale_not_completed' using errcode = 'P0001';
  end if;
  if nullif(btrim(p_reason), '') is null then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  if p_date < v_sale.sale_date then
    raise exception 'reversal_before_original' using errcode = 'P0001';
  end if;

  if v_sale.journal_entry_id is not null then
    v_entry := public.post_system_entry(
      v_sale.company_id, p_date, 'Void sale #' || v_sale.sale_no, 'sale', v_sale.id,
      (select jsonb_agg(jsonb_build_object('account_id', l.account_id, 'amount', l.credit - l.debit) order by l.line_no)
       from public.journal_lines l where l.entry_id = v_sale.journal_entry_id)
    );
  end if;

  for v_mv in
    select m.item_id, -m.qty qty, m.unit_cost from public.stock_movements m
    where m.source_id = v_sale.id and m.kind = 'sale'
  loop
    perform public.stock_in(v_mv.item_id, v_mv.qty, v_mv.unit_cost, 'sale_void', p_date, v_back,
                            'Void sale #' || v_sale.sale_no);
  end loop;
  if v_sale.cogs_entry_id is not null then
    perform public.stock_link_entry(v_back, public.post_system_entry(
      v_sale.company_id, p_date, 'Void cost of sale #' || v_sale.sale_no, 'sale_cogs', v_sale.id,
      (select jsonb_agg(jsonb_build_object('account_id', l.account_id, 'amount', l.credit - l.debit) order by l.line_no)
       from public.journal_lines l where l.entry_id = v_sale.cogs_entry_id)
    ));
  end if;

  update public.sales
  set status = 'voided', undo_entry_id = v_entry, undo_reason = btrim(p_reason), undone_at = now()
  where id = p_sale_id;
end;
$$;

create or replace function public.refund_sale(p_sale_id uuid, p_date date, p_reason text, p_cash_account_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sale  public.sales;
  v_entry uuid;
begin
  select * into v_sale from public.sales where id = p_sale_id for update;
  if not found or not public.can(v_sale.company_id, 'undo_sale') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if v_sale.status <> 'completed' then
    raise exception 'sale_not_completed' using errcode = 'P0001';
  end if;
  if nullif(btrim(p_reason), '') is null then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  if p_date < v_sale.sale_date then
    raise exception 'reversal_before_original' using errcode = 'P0001';
  end if;
  if v_sale.total = 0 then
    raise exception 'nothing_to_refund' using errcode = 'P0001';
  end if;
  perform public.require_cash_account(v_sale.company_id, p_cash_account_id);

  v_entry := public.post_system_entry(
    v_sale.company_id, p_date, left('Refund sale #' || v_sale.sale_no || ': ' || btrim(p_reason), 500),
    'sale', v_sale.id,
    jsonb_build_array(
      jsonb_build_object('account_id', public.system_account(v_sale.company_id, 'sales_returns'), 'amount', v_sale.total),
      jsonb_build_object('account_id', p_cash_account_id, 'amount', -v_sale.total)
    )
  );
  update public.sales
  set status = 'refunded', undo_entry_id = v_entry, undo_reason = btrim(p_reason), undone_at = now()
  where id = p_sale_id;
end;
$$;

create or replace function public.record_card_payout(
  p_company_id      uuid,
  p_date            date,
  p_received        numeric,
  p_fee             numeric,
  p_bank_account_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.can(p_company_id, 'pay') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if coalesce(p_received, -1) < 0 or coalesce(p_fee, -1) < 0 or p_received + p_fee = 0
     or p_received <> round(p_received, 2) or p_fee <> round(p_fee, 2) then
    raise exception 'invalid_amount' using errcode = 'P0001';
  end if;
  perform public.require_cash_account(p_company_id, p_bank_account_id);
  return public.post_system_entry(
    p_company_id, p_date, 'Card payout', 'sale', null,
    jsonb_build_array(
      jsonb_build_object('account_id', p_bank_account_id, 'amount', p_received),
      jsonb_build_object('account_id', public.system_account(p_company_id, 'merchant_fees'), 'amount', p_fee),
      jsonb_build_object('account_id', public.system_account(p_company_id, 'card_clearing'), 'amount', -(p_received + p_fee))
    )
  );
end;
$$;

create or replace function public.expense_writer_check(p_company_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.can(p_company_id, 'expenses') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
end;
$$;

create or replace function public.stock_writer_check(p_company_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.can(p_company_id, 'stock') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
end;
$$;

create or replace function public.save_recipe(p_product_id uuid, p_lines jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company uuid;
begin
  select company_id into v_company from public.products where id = p_product_id;
  if v_company is null then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if not public.can(v_company, 'menu') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if exists (
    select 1 from jsonb_array_elements(coalesce(p_lines, '[]')) t (l)
    left join public.inventory_items i on i.id = (t.l ->> 'item_id')::uuid and i.company_id = v_company
    where i.id is null or coalesce((t.l ->> 'qty')::numeric, 0) <= 0
  ) then
    raise exception 'invalid_recipe' using errcode = 'P0001';
  end if;
  delete from public.recipes where product_id = p_product_id;
  insert into public.recipes (company_id, product_id, item_id, qty)
  select v_company, p_product_id, (t.l ->> 'item_id')::uuid, sum((t.l ->> 'qty')::numeric)
  from jsonb_array_elements(coalesce(p_lines, '[]')) t (l)
  group by 3;
end;
$$;

create or replace function public.pay_supplier(
  p_company_id      uuid,
  p_date            date,
  p_amount          numeric,
  p_cash_account_id uuid,
  p_supplier        text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.can(p_company_id, 'pay') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if p_amount is null or p_amount <= 0 or p_amount <> round(p_amount, 2) then
    raise exception 'invalid_amount' using errcode = 'P0001';
  end if;
  perform public.require_cash_account(p_company_id, p_cash_account_id);
  return public.post_system_entry(
    p_company_id, p_date,
    left('Paid supplier' || coalesce(' ' || nullif(btrim(p_supplier), ''), ''), 500),
    'stock_purchase', null,
    jsonb_build_array(
      jsonb_build_object('account_id', public.system_account(p_company_id, 'payables'), 'amount', p_amount),
      jsonb_build_object('account_id', p_cash_account_id, 'amount', -p_amount)
    )
  );
end;
$$;

create or replace function public.create_company(
  p_name                    text,
  p_registration_no         text default null,
  p_fiscal_year_start_month integer default 1
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id    uuid := auth.uid();
  v_company_id uuid;
begin
  if v_user_id is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;

  if exists (select 1 from public.company_members where user_id = v_user_id) then
    raise exception 'already_has_company' using errcode = 'P0001';
  end if;

  insert into public.companies (name, registration_no, fiscal_year_start_month, created_by)
  values (btrim(p_name), nullif(btrim(p_registration_no), ''), p_fiscal_year_start_month, v_user_id)
  returning id into v_company_id;

  insert into public.company_members (company_id, user_id, role, email)
  values (v_company_id, v_user_id, 'owner', (select u.email from auth.users u where u.id = v_user_id));

  perform public.seed_default_accounts(v_company_id);
  perform public.seed_payment_methods(v_company_id);
  perform public.seed_expense_categories(v_company_id);
  perform public.seed_products(v_company_id);
  perform public.seed_inventory(v_company_id);

  return v_company_id;
end;
$$;
-- ---------------------------------------------------------------------------
-- 5. Write policies through can().
-- ---------------------------------------------------------------------------
drop policy products_insert on public.products;
drop policy products_update on public.products;
drop policy product_categories_insert on public.product_categories;
drop policy product_categories_update on public.product_categories;
drop policy payment_methods_insert on public.payment_methods;
drop policy payment_methods_update on public.payment_methods;
drop policy expense_categories_insert on public.expense_categories;
drop policy expense_categories_update on public.expense_categories;
drop policy inventory_items_insert on public.inventory_items;
drop policy inventory_items_update on public.inventory_items;

create policy products_insert on public.products
  for insert to authenticated with check (public.can(company_id, 'menu'));
create policy products_update on public.products
  for update to authenticated using (public.can(company_id, 'menu')) with check (public.can(company_id, 'menu'));
create policy product_categories_insert on public.product_categories
  for insert to authenticated with check (public.can(company_id, 'menu'));
create policy product_categories_update on public.product_categories
  for update to authenticated using (public.can(company_id, 'menu')) with check (public.can(company_id, 'menu'));
create policy payment_methods_insert on public.payment_methods
  for insert to authenticated with check (public.can(company_id, 'menu'));
create policy payment_methods_update on public.payment_methods
  for update to authenticated using (public.can(company_id, 'menu')) with check (public.can(company_id, 'menu'));
create policy expense_categories_insert on public.expense_categories
  for insert to authenticated with check (public.can(company_id, 'menu'));
create policy expense_categories_update on public.expense_categories
  for update to authenticated using (public.can(company_id, 'menu')) with check (public.can(company_id, 'menu'));
create policy inventory_items_insert on public.inventory_items
  for insert to authenticated with check (public.can(company_id, 'menu'));
create policy inventory_items_update on public.inventory_items
  for update to authenticated using (public.can(company_id, 'menu')) with check (public.can(company_id, 'menu'));

-- ---------------------------------------------------------------------------
-- 6. Audit log: sensitive actions, written by triggers only.
-- ---------------------------------------------------------------------------
create table public.audit_logs (
  id          uuid primary key default gen_random_uuid(),
  company_id  uuid not null references public.companies (id) on delete cascade,
  actor_id    uuid,
  actor_email text,
  -- sale_voided, sale_refunded, expense_voided, expense_paid, price_changed,
  -- product_added, product_deactivated, stock_waste, stock_count, stock_opening,
  -- entry_reversed, year_closed, member_joined, role_changed, member_removed,
  -- account_added, account_changed, account_deleted, payment_method_changed
  action      text not null,
  summary     text not null,
  details     jsonb not null default '{}'::jsonb,
  created_at  timestamptz not null default now()
);

create index audit_logs_company_idx on public.audit_logs (company_id, created_at desc);

alter table public.audit_logs enable row level security;

create policy audit_logs_select on public.audit_logs
  for select to authenticated using (public.can(company_id, 'audit'));

create function public.audit(p_company_id uuid, p_action text, p_summary text, p_details jsonb default '{}'::jsonb)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.audit_logs (company_id, actor_id, actor_email, action, summary, details)
  values (p_company_id, auth.uid(), (select u.email from auth.users u where u.id = auth.uid()),
          p_action, left(p_summary, 300), coalesce(p_details, '{}'::jsonb));
$$;

revoke execute on function public.audit(uuid, text, text, jsonb) from public, anon, authenticated;

create function public.audit_sales()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status is distinct from old.status and new.status::text in ('voided', 'refunded') then
    perform public.audit(new.company_id, 'sale_' || new.status::text, 'Sale #' || new.sale_no,
      jsonb_build_object('total', new.total, 'reason', new.undo_reason, 'sale_id', new.id));
  end if;
  return new;
end;
$$;
create trigger audit_sales after update on public.sales for each row execute function public.audit_sales();

create function public.audit_expenses()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status is distinct from old.status then
    perform public.audit(new.company_id,
      case new.status::text when 'voided' then 'expense_voided' else 'expense_paid' end,
      coalesce((select c.name from public.expense_categories c where c.id = new.category_id), 'Expense')
        || coalesce(' – ' || new.payee, ''),
      jsonb_build_object('amount', new.amount, 'reason', new.void_reason, 'expense_id', new.id,
                         'date', new.expense_date));
  end if;
  return new;
end;
$$;
create trigger audit_expenses after update on public.expenses for each row execute function public.audit_expenses();

create function public.audit_products()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    perform public.audit(new.company_id, 'product_added', new.name, jsonb_build_object('price', new.price));
  elsif new.price <> old.price then
    perform public.audit(new.company_id, 'price_changed', new.name,
      jsonb_build_object('old_price', old.price, 'new_price', new.price));
  elsif old.is_active and not new.is_active then
    perform public.audit(new.company_id, 'product_deactivated', new.name, '{}'::jsonb);
  end if;
  return new;
end;
$$;
-- Seeding at company creation isn't a user action: only API roles are audited.
create trigger audit_products after insert or update on public.products
  for each row when (current_user in ('authenticated', 'anon')) execute function public.audit_products();

create function public.audit_stock()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform public.audit(new.company_id, 'stock_' || new.kind::text,
    (select i.name from public.inventory_items i where i.id = new.item_id),
    jsonb_build_object('qty', new.qty, 'value', new.value, 'reason', new.reason, 'qty_after', new.qty_after));
  return new;
end;
$$;
create trigger audit_stock after insert on public.stock_movements
  for each row when (new.kind::text in ('waste', 'count', 'opening')) execute function public.audit_stock();

create function public.audit_journal()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status::text = 'posted' and old.status::text <> 'posted' and new.entry_type::text = 'reversing' then
    perform public.audit(new.company_id, 'entry_reversed', new.description,
      jsonb_build_object('entry_no', new.entry_no, 'date', new.entry_date));
  end if;
  return new;
end;
$$;
create trigger audit_journal after update on public.journal_entries for each row execute function public.audit_journal();

create function public.audit_fiscal_years()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.is_closed and not old.is_closed then
    perform public.audit(new.company_id, 'year_closed', to_char(new.start_date, 'YYYY-MM-DD') || ' – ' || to_char(new.end_date, 'YYYY-MM-DD'),
      '{}'::jsonb);
  end if;
  return new;
end;
$$;
create trigger audit_fiscal_years after update on public.fiscal_years for each row execute function public.audit_fiscal_years();

create function public.audit_members()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    if new.role::text <> 'owner' then
      perform public.audit(new.company_id, 'member_joined', coalesce(new.email, ''), jsonb_build_object('role', new.role));
    end if;
    return new;
  elsif tg_op = 'UPDATE' then
    if new.role is distinct from old.role then
      perform public.audit(new.company_id, 'role_changed', coalesce(new.email, ''),
        jsonb_build_object('old_role', old.role, 'new_role', new.role));
    end if;
    return new;
  end if;
  perform public.audit(old.company_id, 'member_removed', coalesce(old.email, ''), jsonb_build_object('role', old.role));
  return old;
end;
$$;
create trigger audit_members after insert or update or delete on public.company_members
  for each row execute function public.audit_members();

create function public.audit_accounts()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    perform public.audit(new.company_id, 'account_added', new.code || ' ' || new.name, '{}'::jsonb);
    return new;
  elsif tg_op = 'UPDATE' then
    if (new.code, new.name, new.subtype, new.normal_balance, new.is_active)
       is distinct from (old.code, old.name, old.subtype, old.normal_balance, old.is_active) then
      perform public.audit(new.company_id, 'account_changed', new.code || ' ' || new.name,
        jsonb_build_object('old', jsonb_build_object('code', old.code, 'name', old.name, 'active', old.is_active),
                           'new', jsonb_build_object('code', new.code, 'name', new.name, 'active', new.is_active)));
    end if;
    return new;
  end if;
  perform public.audit(old.company_id, 'account_deleted', old.code || ' ' || old.name, '{}'::jsonb);
  return old;
end;
$$;
create trigger audit_accounts after insert or update or delete on public.accounts
  for each row when (current_user in ('authenticated', 'anon')) execute function public.audit_accounts();

create function public.audit_payment_methods()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (new.is_active, new.account_id) is distinct from (old.is_active, old.account_id) then
    perform public.audit(new.company_id, 'payment_method_changed', new.name,
      jsonb_build_object('active', new.is_active,
                         'account', (select a.name from public.accounts a where a.id = new.account_id)));
  end if;
  return new;
end;
$$;
create trigger audit_payment_methods after update on public.payment_methods
  for each row when (current_user in ('authenticated', 'anon')) execute function public.audit_payment_methods();
