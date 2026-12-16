-- BurgerBoss M4: products and selling. Product categories and products,
-- sales with items and (split) payments, void (mistake) and refund (money
-- given back), card payouts, and a sales report. Cost of sales is posted from
-- recipes in M5.

-- ---------------------------------------------------------------------------
-- 1. Product categories and products
-- ---------------------------------------------------------------------------
create table public.product_categories (
  id         uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  key        text check (key is null or key ~ '^[a-z_]{1,40}$'),
  name       text not null check (length(btrim(name)) between 1 and 60),
  sort       smallint not null default 100,
  is_active  boolean not null default true,
  created_at timestamptz not null default now(),
  unique (company_id, name),
  unique (company_id, id)
);

create table public.products (
  id          uuid primary key default gen_random_uuid(),
  company_id  uuid not null references public.companies (id) on delete cascade,
  category_id uuid not null,
  name        text not null check (length(btrim(name)) between 1 and 80),
  price       numeric(18, 2) not null check (price >= 0),
  is_active   boolean not null default true,
  sort        smallint not null default 100,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (company_id, name),
  unique (company_id, id),
  foreign key (company_id, category_id) references public.product_categories (company_id, id)
);

create index products_company_idx on public.products (company_id, category_id, sort, name);

create trigger products_set_updated_at
  before update on public.products
  for each row execute function public.set_updated_at();

-- Built-in category keys are set by seeding only and never change.
create function public.product_categories_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and (new.company_id <> old.company_id or new.key is distinct from old.key) then
    raise exception 'category_locked' using errcode = '42501';
  end if;
  if tg_op = 'INSERT' and new.key is not null and current_user in ('authenticated', 'anon') then
    raise exception 'category_locked' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger product_categories_guard
  before insert or update on public.product_categories
  for each row execute function public.product_categories_guard();

create function public.products_keep_company()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.company_id <> old.company_id then
    raise exception 'company_id cannot change' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger products_keep_company
  before update on public.products
  for each row execute function public.products_keep_company();

alter table public.product_categories enable row level security;
alter table public.products           enable row level security;

create policy product_categories_select on public.product_categories
  for select to authenticated using (public.is_company_member(company_id));
create policy product_categories_insert on public.product_categories
  for insert to authenticated
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));
create policy product_categories_update on public.product_categories
  for update to authenticated
  using (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]))
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));

create policy products_select on public.products
  for select to authenticated using (public.is_company_member(company_id));
create policy products_insert on public.products
  for insert to authenticated
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));
create policy products_update on public.products
  for update to authenticated
  using (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]))
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));

-- Internal: starter categories, and the brief's sample menu (editable).
create function public.seed_products(p_company_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.product_categories (company_id, key, name, sort)
  values (p_company_id, 'burgers', 'Burgers', 10),
         (p_company_id, 'sides',   'Sides',   20),
         (p_company_id, 'drinks',  'Drinks',  30),
         (p_company_id, 'add_ons', 'Add-ons', 40)
  on conflict do nothing;

  insert into public.products (company_id, category_id, name, price, sort)
  select p_company_id, c.id, v.name, v.price, v.sort
  from (values
    ('burgers', 'Beef Burger',    6.00, 10),
    ('burgers', 'Chicken Burger', 5.00, 20),
    ('burgers', 'Cheese Burger',  7.00, 30),
    ('sides',   'Fries',          4.00, 10)
  ) as v (cat, name, price, sort)
  join public.product_categories c on c.company_id = p_company_id and c.key = v.cat
  on conflict do nothing;
$$;

revoke execute on function public.seed_products(uuid) from public, anon, authenticated;

select public.seed_products(c.id) from public.companies c;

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

  insert into public.company_members (company_id, user_id, role)
  values (v_company_id, v_user_id, 'owner');

  perform public.seed_default_accounts(v_company_id);
  perform public.seed_payment_methods(v_company_id);
  perform public.seed_expense_categories(v_company_id);
  perform public.seed_products(v_company_id);

  return v_company_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- 2. Sales. Written only through the RPCs below.
-- ---------------------------------------------------------------------------
create type public.sale_status as enum ('completed', 'voided', 'refunded');

create table public.sales (
  id               uuid primary key default gen_random_uuid(),
  company_id       uuid not null references public.companies (id) on delete cascade,
  -- 1, 2, 3… per company.
  sale_no          integer not null,
  sale_date        date not null,
  sold_at          timestamptz not null default now(),
  subtotal         numeric(18, 2) not null check (subtotal >= 0),
  discount         numeric(18, 2) not null default 0 check (discount >= 0 and discount <= subtotal),
  total            numeric(18, 2) not null check (total = subtotal - discount),
  status           public.sale_status not null default 'completed',
  note             text check (note is null or length(note) <= 200),
  cashier_id       uuid not null references auth.users (id),
  journal_entry_id uuid references public.journal_entries (id),
  -- Void: the opposite entry. Refund: the refund entry.
  undo_entry_id    uuid references public.journal_entries (id),
  undo_reason      text check (undo_reason is null or length(undo_reason) <= 300),
  undone_at        timestamptz,
  unique (company_id, sale_no),
  unique (company_id, id)
);

create index sales_company_date_idx on public.sales (company_id, sale_date desc, sale_no desc);

create table public.sale_items (
  sale_id    uuid not null references public.sales (id) on delete cascade,
  line_no    smallint not null check (line_no > 0),
  company_id uuid not null,
  product_id uuid not null,
  -- Snapshot: the name and price as sold, whatever the product says later.
  name       text not null,
  qty        integer not null check (qty > 0),
  unit_price numeric(18, 2) not null check (unit_price >= 0),
  line_total numeric(18, 2) not null check (line_total = qty * unit_price),
  primary key (sale_id, line_no),
  foreign key (company_id, product_id) references public.products (company_id, id)
);

create index sale_items_product_idx on public.sale_items (company_id, product_id);

create table public.sale_payments (
  sale_id           uuid not null references public.sales (id) on delete cascade,
  line_no           smallint not null check (line_no > 0),
  payment_method_id uuid not null references public.payment_methods (id),
  -- The account the money landed in when sold.
  account_id        uuid not null references public.accounts (id),
  amount            numeric(18, 2) not null check (amount > 0),
  primary key (sale_id, line_no)
);

alter table public.sales         enable row level security;
alter table public.sale_items    enable row level security;
alter table public.sale_payments enable row level security;

create policy sales_select on public.sales
  for select to authenticated using (public.is_company_member(company_id));
create policy sale_items_select on public.sale_items
  for select to authenticated using (public.is_company_member(company_id));
create policy sale_payments_select on public.sale_payments
  for select to authenticated
  using (exists (select 1 from public.sales s where s.id = sale_id and public.is_company_member(s.company_id)));

-- ---------------------------------------------------------------------------
-- record_sale(): prices come from the products table, not the device.
--   p_items:    [{"product_id", "qty"}]  (same product may repeat; merged)
--   p_payments: [{"payment_method_id", "amount"}]  must add up to the total
--   Posts Dr each payment's account, Dr Sales Discounts / Cr Sales.
-- Returns {"id", "sale_no", "total"}.
-- ---------------------------------------------------------------------------
create function public.record_sale(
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
  v_desc     text;
begin
  if not public.has_company_role(p_company_id, array['owner', 'accountant']::public.member_role[]) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'empty_sale' using errcode = 'P0001';
  end if;
  if jsonb_typeof(coalesce(p_payments, '[]')) <> 'array' then
    raise exception 'invalid_payments' using errcode = 'P0001';
  end if;

  -- Items: each product active in this company; quantities whole and positive.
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

  -- Payments: active methods of this company, positive amounts adding up to the total.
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

  insert into public.sale_items (sale_id, line_no, company_id, product_id, name, qty, unit_price, line_total)
  select v_id, row_number() over (order by i.name)::smallint, p_company_id, i.product_id, i.name, i.qty, i.unit_price,
         i.qty * i.unit_price
  from pg_temp._sale_items i;

  insert into public.sale_payments (sale_id, line_no, payment_method_id, account_id, amount)
  select v_id, t.ord::smallint, m.id, m.account_id, (t.p ->> 'amount')::numeric
  from jsonb_array_elements(coalesce(p_payments, '[]')) with ordinality t (p, ord)
  join public.payment_methods m on m.id = (t.p ->> 'payment_method_id')::uuid;

  -- Dr each account money landed in (merged), Dr discount, Cr Sales.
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

  -- A free sale (100% discount) still posts Dr discount / Cr Sales; nothing
  -- posts only when the subtotal is zero.
  v_entry := public.post_system_entry(p_company_id, p_date, v_desc, 'sale', v_id, v_lines);
  update public.sales set journal_entry_id = v_entry where id = v_id;

  return jsonb_build_object('id', v_id, 'sale_no', v_no, 'total', v_total);
end;
$$;

-- ---------------------------------------------------------------------------
-- void_sale(): a sale recorded by mistake. Posts the opposite of its entry.
-- refund_sale(): the customer got their money back. Dr Sales Returns and
--   Refunds / Cr the cash or bank account the money left from.
-- Both keep the sale (with the reason) for the audit trail.
-- ---------------------------------------------------------------------------
create function public.void_sale(p_sale_id uuid, p_date date, p_reason text)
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
  if not found or not public.has_company_role(v_sale.company_id, array['owner', 'accountant']::public.member_role[]) then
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
  update public.sales
  set status = 'voided', undo_entry_id = v_entry, undo_reason = btrim(p_reason), undone_at = now()
  where id = p_sale_id;
end;
$$;

create function public.refund_sale(p_sale_id uuid, p_date date, p_reason text, p_cash_account_id uuid)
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
  if not found or not public.has_company_role(v_sale.company_id, array['owner', 'accountant']::public.member_role[]) then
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

-- ---------------------------------------------------------------------------
-- record_card_payout(): the bank paid out card sales less the fee.
--   Dr Bank (received), Dr Merchant Fees (fee) / Cr Card Settlement.
-- ---------------------------------------------------------------------------
create function public.record_card_payout(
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
  if not public.has_company_role(p_company_id, array['owner', 'accountant']::public.member_role[]) then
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

revoke execute on function public.record_sale(uuid, date, jsonb, numeric, jsonb, text) from public, anon;
revoke execute on function public.void_sale(uuid, date, text) from public, anon;
revoke execute on function public.refund_sale(uuid, date, text, uuid) from public, anon;
revoke execute on function public.record_card_payout(uuid, date, numeric, numeric, uuid) from public, anon;
grant execute on function public.record_sale(uuid, date, jsonb, numeric, jsonb, text) to authenticated;
grant execute on function public.void_sale(uuid, date, text) to authenticated;
grant execute on function public.refund_sale(uuid, date, text, uuid) to authenticated;
grant execute on function public.record_card_payout(uuid, date, numeric, numeric, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 3. sales_report(): completed and refunded sales between two dates
--    (voided ones never happened; refunds are listed on their own).
-- Returns {"count", "gross", "discounts", "net", "refunds",
--   "by_day": [{date, count, net}], "by_product": [{product_id, name, qty, amount}],
--   "by_payment": [{payment_method_id, name, kind, amount}],
--   "by_hour": [{hour, count, net}]}
-- ---------------------------------------------------------------------------
create function public.sales_report(p_company_id uuid, p_from date, p_to date)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  with s as (
    select * from public.sales
    where company_id = p_company_id and sale_date between p_from and p_to and status <> 'voided'
  )
  select jsonb_build_object(
    'count',     (select count(*) from s),
    'gross',     (select coalesce(sum(subtotal), 0) from s),
    'discounts', (select coalesce(sum(discount), 0) from s),
    'net',       (select coalesce(sum(total), 0) from s),
    'refunds',   (select coalesce(sum(total), 0) from s where status = 'refunded'),
    'by_day', coalesce((
      select jsonb_agg(jsonb_build_object('date', d.sale_date, 'count', d.n, 'net', d.net) order by d.sale_date)
      from (select sale_date, count(*) n, sum(total) net from s group by sale_date) d
    ), '[]'::jsonb),
    'by_product', coalesce((
      select jsonb_agg(jsonb_build_object('product_id', p.product_id, 'name', p.name, 'qty', p.qty, 'amount', p.amount)
                       order by p.qty desc, p.amount desc)
      from (
        select i.product_id, max(i.name) as name, sum(i.qty) qty, sum(i.line_total) amount
        from public.sale_items i join s on s.id = i.sale_id
        group by i.product_id
      ) p
    ), '[]'::jsonb),
    'by_payment', coalesce((
      select jsonb_agg(jsonb_build_object('payment_method_id', x.id, 'name', x.name, 'kind', x.kind, 'amount', x.amount)
                       order by x.amount desc)
      from (
        select m.id, m.name, m.kind, sum(sp.amount) amount
        from public.sale_payments sp
        join s on s.id = sp.sale_id
        join public.payment_methods m on m.id = sp.payment_method_id
        group by m.id
      ) x
    ), '[]'::jsonb),
    'by_hour', coalesce((
      select jsonb_agg(jsonb_build_object('hour', h.hr, 'count', h.n, 'net', h.net) order by h.hr)
      from (
        select extract(hour from sold_at at time zone 'Asia/Kuala_Lumpur')::int hr, count(*) n, sum(total) net
        from s group by 1
      ) h
    ), '[]'::jsonb)
  );
$$;

revoke execute on function public.sales_report(uuid, date, date) from public, anon;
grant execute on function public.sales_report(uuid, date, date) to authenticated;
