-- eazyAccounting Phase 5: suppliers and payables, customers and
-- receivables. Mirrors PurchasingService and ReceivablesService
-- (lib/features/suppliers, lib/features/customers); constants are kept in
-- step by test/features/phase5_sql_sync_test.dart.
--
-- Receipts go through stock_in as 'unpaid', so Accounts Payable rises when
-- goods arrive. An invoice posts only its difference from the received
-- value (to cost of goods sold). Payments clear Accounts Payable.

-- ---------------------------------------------------------------------------
-- Suppliers and purchasing
-- ---------------------------------------------------------------------------

create table public.suppliers (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  name         text not null check (length(btrim(name)) between 1 and 120),
  contact      text not null default '',
  phone        text not null default '',
  email        text not null default '',
  terms_days   int not null default 30 check (terms_days between 0 and 365),
  is_active    boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create unique index suppliers_name_idx on public.suppliers (business_id, lower(btrim(name)));
create trigger suppliers_updated_at before update on public.suppliers
  for each row execute function public.set_updated_at();

create table public.supplier_prices (
  id             uuid primary key default gen_random_uuid(),
  business_id    uuid not null references public.businesses (id) on delete cascade,
  supplier_id    uuid not null references public.suppliers (id),
  ingredient_id  uuid not null references public.ingredients (id),
  unit_cost      numeric(14, 6) not null check (unit_cost >= 0),  -- per base unit
  price_date     date not null,
  created_at     timestamptz not null default now()
);
create index supplier_prices_idx on public.supplier_prices (business_id, ingredient_id, price_date desc);

create table public.purchase_orders (
  id               uuid primary key default gen_random_uuid(),
  business_id      uuid not null references public.businesses (id) on delete cascade,
  po_no            bigint not null,
  supplier_id      uuid not null references public.suppliers (id),
  order_date       date not null,
  cancelled        boolean not null default false,
  invoiced         numeric(14, 2) not null default 0,  -- received value matched to invoices
  idempotency_key  text not null,
  created_by       uuid references auth.users (id) default auth.uid(),
  created_at       timestamptz not null default now(),
  unique (business_id, po_no),
  unique (business_id, idempotency_key)
);

create table public.purchase_order_lines (
  purchase_order_id  uuid not null references public.purchase_orders (id) on delete cascade,
  line_no            int not null check (line_no > 0),
  ingredient_id      uuid not null references public.ingredients (id),
  quantity           numeric(14, 3) not null check (quantity > 0),  -- base units
  total              numeric(14, 2) not null check (total >= 0),
  received           numeric(14, 3) not null default 0 check (received >= 0 and received <= quantity),
  received_cost      numeric(14, 2) not null default 0,
  primary key (purchase_order_id, line_no)
);

create table public.goods_receipts (
  id                 uuid primary key default gen_random_uuid(),
  business_id        uuid not null references public.businesses (id) on delete cascade,
  gr_no              bigint not null,
  purchase_order_id  uuid not null references public.purchase_orders (id),
  receipt_date       date not null,
  lines              jsonb not null,  -- [{line_no, quantity, cost}]
  idempotency_key    text not null,
  created_at         timestamptz not null default now(),
  unique (business_id, gr_no),
  unique (business_id, idempotency_key)
);

create table public.supplier_invoices (
  id                 uuid primary key default gen_random_uuid(),
  business_id        uuid not null references public.businesses (id) on delete cascade,
  supplier_id        uuid not null references public.suppliers (id),
  purchase_order_id  uuid not null references public.purchase_orders (id),
  reference          text not null check (length(btrim(reference)) > 0),
  invoice_date       date not null,
  due_date           date not null,
  amount             numeric(14, 2) not null check (amount > 0),
  variance           numeric(14, 2) not null default 0,
  paid               numeric(14, 2) not null default 0 check (paid >= 0 and paid <= amount),
  journal_entry_id   uuid references public.journal_entries (id),
  idempotency_key    text not null,
  created_at         timestamptz not null default now(),
  unique (business_id, idempotency_key)
);

create table public.supplier_payments (
  id                uuid primary key default gen_random_uuid(),
  business_id       uuid not null references public.businesses (id) on delete cascade,
  invoice_id        uuid not null references public.supplier_invoices (id),
  payment_date      date not null,
  amount            numeric(14, 2) not null check (amount > 0),
  paid_from         text not null check (paid_from in ('cash', 'bank')),
  journal_entry_id  uuid not null references public.journal_entries (id),
  idempotency_key   text not null,
  created_at        timestamptz not null default now(),
  unique (business_id, idempotency_key)
);

create or replace function public.require_supplier_manage(p_business_id uuid)
returns void language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_permission(p_business_id, 'suppliers.manage');
end;
$$;
revoke execute on function public.require_supplier_manage(uuid) from public, anon, authenticated;

create or replace function public.save_supplier(
  p_business_id uuid, p_id uuid, p_name text, p_contact text, p_phone text, p_email text,
  p_terms_days int, p_is_active boolean)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
begin
  perform public.require_supplier_manage(p_business_id);
  if p_id is null then
    insert into public.suppliers (business_id, name, contact, phone, email, terms_days, is_active)
    values (p_business_id, btrim(p_name), btrim(coalesce(p_contact, '')), btrim(coalesce(p_phone, '')),
            btrim(coalesce(p_email, '')), p_terms_days, p_is_active)
    returning id into v_id;
  else
    update public.suppliers
    set name = btrim(p_name), contact = btrim(coalesce(p_contact, '')), phone = btrim(coalesce(p_phone, '')),
        email = btrim(coalesce(p_email, '')), terms_days = p_terms_days, is_active = p_is_active
    where id = p_id and business_id = p_business_id
    returning id into v_id;
    if v_id is null then raise exception 'Supplier not found' using errcode = 'P0002'; end if;
  end if;
  return v_id;
exception when unique_violation then
  raise exception 'There is already a supplier called %', btrim(p_name) using errcode = '23505';
end;
$$;

-- p_lines: [{ingredient_id, quantity, total}]
create or replace function public.create_purchase_order(
  p_business_id uuid, p_supplier_id uuid, p_lines jsonb, p_idempotency_key text)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
begin
  perform public.require_supplier_manage(p_business_id);
  perform public.require_idempotency_key(p_idempotency_key);
  perform pg_advisory_xact_lock(hashtextextended(p_business_id::text || ':po:' || p_idempotency_key, 0));
  select id into v_id from public.purchase_orders
  where business_id = p_business_id and idempotency_key = p_idempotency_key;
  if v_id is not null then return v_id; end if;
  if not exists (select 1 from public.suppliers where id = p_supplier_id and business_id = p_business_id and is_active) then
    raise exception 'Choose an active supplier' using errcode = 'P0002';
  end if;
  if jsonb_array_length(coalesce(p_lines, '[]'::jsonb)) = 0 then
    raise exception 'Add at least one item' using errcode = '22023';
  end if;
  if exists (select 1 from jsonb_array_elements(p_lines) x
             where not exists (select 1 from public.ingredients i
                               where i.id = (x ->> 'ingredient_id')::uuid and i.business_id = p_business_id)) then
    raise exception 'An item is not in the ingredient list' using errcode = 'P0002';
  end if;
  insert into public.purchase_orders (business_id, po_no, supplier_id, order_date, idempotency_key)
  values (p_business_id, public.next_number(p_business_id, 'purchase_order'), p_supplier_id,
          public.business_today(p_business_id), p_idempotency_key)
  returning id into v_id;
  insert into public.purchase_order_lines (purchase_order_id, line_no, ingredient_id, quantity, total)
  select v_id, ord::int, (x ->> 'ingredient_id')::uuid, (x ->> 'quantity')::numeric, (x ->> 'total')::numeric
  from jsonb_array_elements(p_lines) with ordinality as t(x, ord);
  return v_id;
end;
$$;

-- p_lines: [{line_no, quantity, expiry}]. Each line goes into stock at its
-- share of the order price (the last units take what is left), owed to
-- the supplier.
create or replace function public.receive_purchase_order(
  p_purchase_order_id uuid, p_lines jsonb, p_idempotency_key text)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_po public.purchase_orders;
  v_supplier text;
  v_line public.purchase_order_lines;
  v_qty numeric;
  v_cost numeric;
  v_done jsonb := '[]'::jsonb;
  v_id uuid;
  x jsonb;
begin
  select * into v_po from public.purchase_orders where id = p_purchase_order_id for update;
  if v_po.id is null then raise exception 'Purchase order not found' using errcode = 'P0002'; end if;
  perform public.require_supplier_manage(v_po.business_id);
  perform public.require_idempotency_key(p_idempotency_key);
  select id into v_id from public.goods_receipts
  where business_id = v_po.business_id and idempotency_key = p_idempotency_key;
  if v_id is not null then return v_id; end if;
  if v_po.cancelled then raise exception 'This order was cancelled' using errcode = '22023'; end if;
  select name into v_supplier from public.suppliers where id = v_po.supplier_id;

  for x in select * from jsonb_array_elements(p_lines) loop
    v_qty := (x ->> 'quantity')::numeric;
    if v_qty is null or v_qty = 0 then continue; end if;
    select * into v_line from public.purchase_order_lines
    where purchase_order_id = v_po.id and line_no = (x ->> 'line_no')::int for update;
    if v_line.line_no is null or v_qty < 0 or v_qty > v_line.quantity - v_line.received then
      raise exception 'Line %: receive between 0 and what is still to come', x ->> 'line_no' using errcode = '22023';
    end if;
    v_cost := case when v_line.received + v_qty >= v_line.quantity then v_line.total - v_line.received_cost
                   else round(v_line.total * v_qty / v_line.quantity, 2) end;
    perform public.stock_in(v_line.ingredient_id, v_qty, false, v_cost, 'unpaid',
                            v_supplier || ' (PO-' || v_po.po_no || ')', (x ->> 'expiry')::date,
                            'gr:' || p_idempotency_key || ':' || v_line.line_no);
    update public.purchase_order_lines
    set received = received + v_qty, received_cost = received_cost + v_cost
    where purchase_order_id = v_po.id and line_no = v_line.line_no;
    insert into public.supplier_prices (business_id, supplier_id, ingredient_id, unit_cost, price_date)
    values (v_po.business_id, v_po.supplier_id, v_line.ingredient_id, trunc(v_cost / v_qty, 6),
            public.business_today(v_po.business_id));
    v_done := v_done || jsonb_build_object('line_no', v_line.line_no, 'quantity', v_qty, 'cost', v_cost);
  end loop;
  if jsonb_array_length(v_done) = 0 then raise exception 'Enter what arrived' using errcode = '22023'; end if;
  insert into public.goods_receipts (business_id, gr_no, purchase_order_id, receipt_date, lines, idempotency_key)
  values (v_po.business_id, public.next_number(v_po.business_id, 'goods_receipt'), v_po.id,
          public.business_today(v_po.business_id), v_done, p_idempotency_key)
  returning id into v_id;
  return v_id;
end;
$$;

create or replace function public.record_supplier_invoice(
  p_purchase_order_id uuid, p_reference text, p_invoice_date date, p_amount numeric, p_idempotency_key text)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_po public.purchase_orders;
  v_covers numeric;
  v_variance numeric;
  v_account text;
  v_entry uuid;
  v_id uuid := gen_random_uuid();
  v_existing uuid;
begin
  select * into v_po from public.purchase_orders where id = p_purchase_order_id for update;
  if v_po.id is null then raise exception 'Purchase order not found' using errcode = 'P0002'; end if;
  perform public.require_supplier_manage(v_po.business_id);
  perform public.require_idempotency_key(p_idempotency_key);
  select id into v_existing from public.supplier_invoices
  where business_id = v_po.business_id and idempotency_key = p_idempotency_key;
  if v_existing is not null then return v_existing; end if;
  select coalesce(sum(received_cost), 0) - v_po.invoiced into v_covers
  from public.purchase_order_lines where purchase_order_id = v_po.id;
  if v_covers <= 0 then
    raise exception 'Nothing received on this order is waiting for an invoice' using errcode = '22023';
  end if;
  if p_amount is null or p_amount <= 0 or p_amount <> round(p_amount, 2) then
    raise exception 'The amount must be more than 0, in sen' using errcode = '22023';
  end if;
  v_variance := p_amount - v_covers;
  if v_variance <> 0 then
    select i.inventory_account_code into v_account
    from public.purchase_order_lines l join public.ingredients i on i.id = l.ingredient_id
    where l.purchase_order_id = v_po.id order by l.line_no limit 1;
    v_entry := public.post_journal(v_po.business_id, p_invoice_date,
      'Invoice ' || btrim(p_reference) || ' price difference (PO-' || v_po.po_no || ')',
      'supplier_invoice', v_id,
      public.journal_lines_by_code(v_po.business_id, jsonb_build_array(
        jsonb_build_object('code', public.inventory_cogs_code(v_account), 'amount', v_variance),
        jsonb_build_object('code', '2000', 'amount', -v_variance))),
      'supplier-invoice:' || p_idempotency_key);
  end if;
  insert into public.supplier_invoices (id, business_id, supplier_id, purchase_order_id, reference, invoice_date,
    due_date, amount, variance, journal_entry_id, idempotency_key)
  select v_id, v_po.business_id, v_po.supplier_id, v_po.id, btrim(p_reference), p_invoice_date,
         p_invoice_date + s.terms_days, p_amount, v_variance, v_entry, p_idempotency_key
  from public.suppliers s where s.id = v_po.supplier_id;
  update public.purchase_orders set invoiced = invoiced + v_covers where id = v_po.id;
  return v_id;
end;
$$;

create or replace function public.pay_supplier_invoice(
  p_invoice_id uuid, p_amount numeric, p_paid_from text, p_payment_date date, p_idempotency_key text)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_inv public.supplier_invoices;
  v_entry uuid;
  v_id uuid := gen_random_uuid();
  v_existing uuid;
begin
  select * into v_inv from public.supplier_invoices where id = p_invoice_id for update;
  if v_inv.id is null then raise exception 'Invoice not found' using errcode = 'P0002'; end if;
  perform public.require_supplier_manage(v_inv.business_id);
  perform public.require_idempotency_key(p_idempotency_key);
  select id into v_existing from public.supplier_payments
  where business_id = v_inv.business_id and idempotency_key = p_idempotency_key;
  if v_existing is not null then return v_existing; end if;
  if p_paid_from not in ('cash', 'bank') then
    raise exception 'Choose cash or bank' using errcode = '22023';
  end if;
  if p_amount is null or p_amount <= 0 or p_amount > v_inv.amount - v_inv.paid or p_amount <> round(p_amount, 2) then
    raise exception 'Pay more than 0 and at most %', v_inv.amount - v_inv.paid using errcode = '22023';
  end if;
  v_entry := public.post_journal(v_inv.business_id, p_payment_date,
    'Payment for supplier invoice ' || v_inv.reference, 'supplier_payment', v_id,
    public.journal_lines_by_code(v_inv.business_id, jsonb_build_array(
      jsonb_build_object('code', '2000', 'amount', p_amount),
      jsonb_build_object('code', case p_paid_from when 'cash' then '1000' else '1100' end, 'amount', -p_amount))),
    'supplier-payment:' || p_idempotency_key);
  insert into public.supplier_payments (id, business_id, invoice_id, payment_date, amount, paid_from,
    journal_entry_id, idempotency_key)
  values (v_id, v_inv.business_id, v_inv.id, p_payment_date, p_amount, p_paid_from, v_entry, p_idempotency_key);
  update public.supplier_invoices set paid = paid + p_amount where id = v_inv.id;
  return v_id;
end;
$$;

-- Unpaid invoices by days since the invoice date (0-30, 31-60, over 60).
create or replace function public.supplier_ageing(p_business_id uuid, p_as_of date)
returns table (supplier_id uuid, supplier text, days_0_30 numeric, days_31_60 numeric, over_60 numeric, total numeric)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not (public.has_permission(p_business_id, 'suppliers.manage')
          or public.has_permission(p_business_id, 'reports.financial')) then
    raise exception 'Permission suppliers.manage required' using errcode = '42501';
  end if;
  return query
  select s.id, s.name,
         coalesce(sum(i.amount - i.paid) filter (where p_as_of - i.invoice_date <= 30), 0),
         coalesce(sum(i.amount - i.paid) filter (where p_as_of - i.invoice_date between 31 and 60), 0),
         coalesce(sum(i.amount - i.paid) filter (where p_as_of - i.invoice_date > 60), 0),
         sum(i.amount - i.paid)
  from public.supplier_invoices i join public.suppliers s on s.id = i.supplier_id
  where i.business_id = p_business_id and i.paid < i.amount
  group by s.id, s.name
  order by s.name;
end;
$$;

-- ---------------------------------------------------------------------------
-- Row level security: read by permission; writes only through the RPCs
-- above.
-- ---------------------------------------------------------------------------

alter table public.suppliers enable row level security;
alter table public.supplier_prices enable row level security;
alter table public.purchase_orders enable row level security;
alter table public.purchase_order_lines enable row level security;
alter table public.goods_receipts enable row level security;
alter table public.supplier_invoices enable row level security;
alter table public.supplier_payments enable row level security;

create policy suppliers_select on public.suppliers for select to authenticated
  using (public.has_permission(business_id, 'suppliers.manage') or public.has_permission(business_id, 'inventory.manage'));
create policy supplier_prices_select on public.supplier_prices for select to authenticated
  using (public.has_permission(business_id, 'suppliers.manage'));
create policy purchase_orders_select on public.purchase_orders for select to authenticated
  using (public.has_permission(business_id, 'suppliers.manage'));
create policy purchase_order_lines_select on public.purchase_order_lines for select to authenticated
  using (exists (select 1 from public.purchase_orders o where o.id = purchase_order_id
                 and public.has_permission(o.business_id, 'suppliers.manage')));
create policy goods_receipts_select on public.goods_receipts for select to authenticated
  using (public.has_permission(business_id, 'suppliers.manage'));
create policy supplier_invoices_select on public.supplier_invoices for select to authenticated
  using (public.has_permission(business_id, 'suppliers.manage') or public.has_permission(business_id, 'accounting.view'));
create policy supplier_payments_select on public.supplier_payments for select to authenticated
  using (public.has_permission(business_id, 'suppliers.manage') or public.has_permission(business_id, 'accounting.view'));


create trigger audit_suppliers after insert or update or delete on public.suppliers
  for each row execute function public.audit_row();

-- ---------------------------------------------------------------------------
-- Customers on credit (receivables). Mirrors ReceivablesService
-- (lib/features/customers). Invoices post Dr 1200 Accounts Receivable,
-- Cr revenue and SST 2200; payments post Dr cash or bank, Cr 1200.
-- ---------------------------------------------------------------------------

create table public.customers (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  name         text not null check (length(btrim(name)) between 1 and 120),
  contact      text not null default '',
  phone        text not null default '',
  email        text not null default '',
  terms_days   int not null default 14 check (terms_days between 0 and 365),
  is_active    boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create unique index customers_name_idx on public.customers (business_id, lower(btrim(name)));
create trigger customers_updated_at before update on public.customers
  for each row execute function public.set_updated_at();

create table public.customer_invoices (
  id                uuid primary key default gen_random_uuid(),
  business_id       uuid not null references public.businesses (id) on delete cascade,
  invoice_no        bigint not null,
  customer_id       uuid not null references public.customers (id),
  invoice_date      date not null,
  due_date          date not null,
  lines             jsonb not null,  -- [{description, revenue_code, amount}]
  tax               numeric(14, 2) not null default 0,
  total             numeric(14, 2) not null check (total > 0),
  received          numeric(14, 2) not null default 0 check (received >= 0 and received <= total),
  journal_entry_id  uuid not null references public.journal_entries (id),
  idempotency_key   text not null,
  created_at        timestamptz not null default now(),
  unique (business_id, invoice_no),
  unique (business_id, idempotency_key)
);

create table public.customer_receipts (
  id                uuid primary key default gen_random_uuid(),
  business_id       uuid not null references public.businesses (id) on delete cascade,
  invoice_id        uuid not null references public.customer_invoices (id),
  receipt_date      date not null,
  amount            numeric(14, 2) not null check (amount > 0),
  paid_to           text not null check (paid_to in ('cash', 'bank')),
  journal_entry_id  uuid not null references public.journal_entries (id),
  idempotency_key   text not null,
  created_at        timestamptz not null default now(),
  unique (business_id, idempotency_key)
);

create or replace function public.save_customer(
  p_business_id uuid, p_id uuid, p_name text, p_contact text, p_phone text, p_email text,
  p_terms_days int, p_is_active boolean)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
begin
  perform public.require_permission(p_business_id, 'customers.manage');
  if p_id is null then
    insert into public.customers (business_id, name, contact, phone, email, terms_days, is_active)
    values (p_business_id, btrim(p_name), btrim(coalesce(p_contact, '')), btrim(coalesce(p_phone, '')),
            btrim(coalesce(p_email, '')), p_terms_days, p_is_active)
    returning id into v_id;
  else
    update public.customers
    set name = btrim(p_name), contact = btrim(coalesce(p_contact, '')), phone = btrim(coalesce(p_phone, '')),
        email = btrim(coalesce(p_email, '')), terms_days = p_terms_days, is_active = p_is_active
    where id = p_id and business_id = p_business_id
    returning id into v_id;
    if v_id is null then raise exception 'Customer not found' using errcode = 'P0002'; end if;
  end if;
  return v_id;
exception when unique_violation then
  raise exception 'There is already a customer called %', btrim(p_name) using errcode = '23505';
end;
$$;

-- p_lines: [{description, revenue_code ('4000' | '4100' | '4200'), amount}].
-- SST follows business_settings: added on top, or taken out of the price
-- (from the largest revenue line) when prices include tax.
create or replace function public.create_customer_invoice(
  p_business_id uuid, p_customer_id uuid, p_invoice_date date, p_lines jsonb, p_idempotency_key text)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_customer public.customers;
  v_settings public.business_settings;
  v_rate numeric;
  v_gross numeric;
  v_tax numeric := 0;
  v_rows jsonb;
  v_top text;
  v_no bigint;
  v_entry uuid;
  v_id uuid := gen_random_uuid();
  v_existing uuid;
begin
  perform public.require_permission(p_business_id, 'customers.manage');
  perform public.require_idempotency_key(p_idempotency_key);
  perform pg_advisory_xact_lock(hashtextextended(p_business_id::text || ':cinv:' || p_idempotency_key, 0));
  select id into v_existing from public.customer_invoices
  where business_id = p_business_id and idempotency_key = p_idempotency_key;
  if v_existing is not null then return v_existing; end if;
  select * into v_customer from public.customers where id = p_customer_id and business_id = p_business_id;
  if v_customer.id is null or not v_customer.is_active then
    raise exception 'Choose an active customer' using errcode = 'P0002';
  end if;
  if jsonb_array_length(coalesce(p_lines, '[]'::jsonb)) = 0 then
    raise exception 'Add at least one line' using errcode = '22023';
  end if;
  if exists (select 1 from jsonb_array_elements(p_lines) x
             where length(btrim(coalesce(x ->> 'description', ''))) = 0
                or (x ->> 'revenue_code') not in ('4000', '4100', '4200')
                or (x ->> 'amount')::numeric <= 0
                or (x ->> 'amount')::numeric <> round((x ->> 'amount')::numeric, 2)) then
    raise exception 'Each line needs a description, a kind and an amount in sen' using errcode = '22023';
  end if;
  select sum((x ->> 'amount')::numeric) into v_gross from jsonb_array_elements(p_lines) x;

  select * into v_settings from public.business_settings where business_id = p_business_id;
  v_rate := case when coalesce(v_settings.tax_enabled, false) then v_settings.tax_rate else 0 end;
  if v_rate > 0 then
    v_tax := case when v_settings.prices_include_tax then round(v_gross * v_rate / (100 + v_rate), 2)
                  else round(v_gross * v_rate / 100, 2) end;
  end if;

  select revenue_code into v_top from (
    select x ->> 'revenue_code' as revenue_code, sum((x ->> 'amount')::numeric) as amt
    from jsonb_array_elements(p_lines) x group by 1 order by 2 desc, 1 limit 1) t;
  select jsonb_agg(jsonb_build_object('code', code, 'amount', -amt)) into v_rows from (
    select x ->> 'revenue_code' as code,
           sum((x ->> 'amount')::numeric)
             - case when v_settings.prices_include_tax and x ->> 'revenue_code' = v_top then v_tax else 0 end as amt
    from jsonb_array_elements(p_lines) x group by 1) r;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('code', '1200', 'amount',
              case when v_rate > 0 and v_settings.prices_include_tax then v_gross else v_gross + v_tax end));
  if v_tax > 0 then v_rows := v_rows || jsonb_build_array(jsonb_build_object('code', '2200', 'amount', -v_tax)); end if;

  v_no := public.next_number(p_business_id, 'customer_invoice');
  v_entry := public.post_journal(p_business_id, p_invoice_date,
    'Invoice INV-' || v_no || ' to ' || v_customer.name, 'sale', v_id,
    public.journal_lines_by_code(p_business_id, v_rows), 'customer-invoice:' || p_idempotency_key);
  insert into public.customer_invoices (id, business_id, invoice_no, customer_id, invoice_date, due_date, lines,
    tax, total, journal_entry_id, idempotency_key)
  values (v_id, p_business_id, v_no, v_customer.id, p_invoice_date, p_invoice_date + v_customer.terms_days, p_lines,
    v_tax, case when v_rate > 0 and v_settings.prices_include_tax then v_gross else v_gross + v_tax end,
    v_entry, p_idempotency_key);
  return v_id;
end;
$$;

create or replace function public.receive_customer_payment(
  p_invoice_id uuid, p_amount numeric, p_paid_to text, p_receipt_date date, p_idempotency_key text)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_inv public.customer_invoices;
  v_name text;
  v_entry uuid;
  v_id uuid := gen_random_uuid();
  v_existing uuid;
begin
  select * into v_inv from public.customer_invoices where id = p_invoice_id for update;
  if v_inv.id is null then raise exception 'Invoice not found' using errcode = 'P0002'; end if;
  perform public.require_permission(v_inv.business_id, 'customers.manage');
  perform public.require_idempotency_key(p_idempotency_key);
  select id into v_existing from public.customer_receipts
  where business_id = v_inv.business_id and idempotency_key = p_idempotency_key;
  if v_existing is not null then return v_existing; end if;
  if p_paid_to not in ('cash', 'bank') then raise exception 'Choose cash or bank' using errcode = '22023'; end if;
  if p_amount is null or p_amount <= 0 or p_amount > v_inv.total - v_inv.received or p_amount <> round(p_amount, 2) then
    raise exception 'Receive more than 0 and at most %', v_inv.total - v_inv.received using errcode = '22023';
  end if;
  select name into v_name from public.customers where id = v_inv.customer_id;
  v_entry := public.post_journal(v_inv.business_id, p_receipt_date,
    'Payment from ' || v_name || ' for INV-' || v_inv.invoice_no, 'sale', v_id,
    public.journal_lines_by_code(v_inv.business_id, jsonb_build_array(
      jsonb_build_object('code', case p_paid_to when 'cash' then '1000' else '1100' end, 'amount', p_amount),
      jsonb_build_object('code', '1200', 'amount', -p_amount))),
    'customer-receipt:' || p_idempotency_key);
  insert into public.customer_receipts (id, business_id, invoice_id, receipt_date, amount, paid_to,
    journal_entry_id, idempotency_key)
  values (v_id, v_inv.business_id, v_inv.id, p_receipt_date, p_amount, p_paid_to, v_entry, p_idempotency_key);
  update public.customer_invoices set received = received + p_amount where id = v_inv.id;
  return v_id;
end;
$$;

-- Unpaid invoices by days past the due date.
create or replace function public.customer_ageing(p_business_id uuid, p_as_of date)
returns table (customer_id uuid, customer text, not_due numeric, overdue_1_30 numeric,
               overdue_31_60 numeric, overdue_over_60 numeric, total numeric)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not (public.has_permission(p_business_id, 'customers.manage')
          or public.has_permission(p_business_id, 'reports.financial')) then
    raise exception 'Permission customers.manage required' using errcode = '42501';
  end if;
  return query
  select c.id, c.name,
         coalesce(sum(i.total - i.received) filter (where p_as_of - i.due_date <= 0), 0),
         coalesce(sum(i.total - i.received) filter (where p_as_of - i.due_date between 1 and 30), 0),
         coalesce(sum(i.total - i.received) filter (where p_as_of - i.due_date between 31 and 60), 0),
         coalesce(sum(i.total - i.received) filter (where p_as_of - i.due_date > 60), 0),
         sum(i.total - i.received)
  from public.customer_invoices i join public.customers c on c.id = i.customer_id
  where i.business_id = p_business_id and i.received < i.total
  group by c.id, c.name
  order by c.name;
end;
$$;

alter table public.customers enable row level security;
alter table public.customer_invoices enable row level security;
alter table public.customer_receipts enable row level security;
create policy customers_select on public.customers for select to authenticated
  using (public.has_permission(business_id, 'customers.manage'));
create policy customer_invoices_select on public.customer_invoices for select to authenticated
  using (public.has_permission(business_id, 'customers.manage') or public.has_permission(business_id, 'accounting.view'));
create policy customer_receipts_select on public.customer_receipts for select to authenticated
  using (public.has_permission(business_id, 'customers.manage') or public.has_permission(business_id, 'accounting.view'));
create trigger audit_customers after insert or update or delete on public.customers
  for each row execute function public.audit_row();
