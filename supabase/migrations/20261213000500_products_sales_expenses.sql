-- eazyAccounting Phase 2: products, POS sales (void, refund) and expenses.
-- docs/superpowers/specs/2026-12-13-phase-2-design.md
--
-- Mirrors the demo-mode services in lib/features/{products,sales,expenses}.
-- Every write goes through a SECURITY DEFINER function that checks the
-- caller's permission, validates everything, posts one balanced journal
-- entry and stores the record in the same transaction. Every write is
-- idempotent on a client-supplied key; each operation prefixes the key so
-- operations never share one.
--
-- NOT YET RUN against a database: the Supabase project is set up last.
-- test/features/phase2_sql_sync_test.dart keeps the account codes here in
-- step with the Dart code.

-- ---------------------------------------------------------------------------
-- Shared helpers
-- ---------------------------------------------------------------------------

-- Today's date in the business's time zone (Asia/Kuala_Lumpur by default).
create or replace function public.business_today(p_business_id uuid)
returns date
language sql
stable
security definer
set search_path = ''
as $$
  select (now() at time zone b.timezone)::date
  from public.businesses b
  where b.id = p_business_id;
$$;

create or replace function public.require_idempotency_key(p_key text)
returns void
language plpgsql
immutable
set search_path = ''
as $$
begin
  if coalesce(btrim(p_key), '') = '' then
    raise exception 'An idempotency key is required' using errcode = '22023';
  end if;
end;
$$;

-- Turns signed amounts by account code (positive = debit, negative =
-- credit) into post_journal lines: one line per account, zeros dropped.
-- p_rows: [{"code": "1000", "amount": "12.50"}, ...]
create or replace function public.journal_lines_by_code(p_business_id uuid, p_rows jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_lines jsonb;
  v_missing text;
begin
  select string_agg(distinct r ->> 'code', ', ') into v_missing
  from jsonb_array_elements(p_rows) r
  where not exists (
    select 1 from public.accounts a
    where a.business_id = p_business_id and a.code = r ->> 'code');
  if v_missing is not null then
    raise exception 'Account % is missing from the chart of accounts', v_missing
      using errcode = '22023';
  end if;

  select coalesce(jsonb_agg(
           case when t.net > 0
             then jsonb_build_object('account_id', a.id, 'debit', t.net)
             else jsonb_build_object('account_id', a.id, 'credit', -t.net)
           end order by t.code), '[]'::jsonb)
  into v_lines
  from (
    select r ->> 'code' as code, sum((r ->> 'amount')::numeric) as net
    from jsonb_array_elements(p_rows) r
    group by r ->> 'code'
  ) t
  join public.accounts a on a.business_id = p_business_id and a.code = t.code
  where t.net <> 0;
  return v_lines;
end;
$$;
revoke execute on function public.journal_lines_by_code(uuid, jsonb) from public, anon, authenticated;

-- Negates every amount: the posting that undoes p_rows.
create or replace function public.negate_rows(p_rows jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'code', r ->> 'code', 'amount', -((r ->> 'amount')::numeric))), '[]'::jsonb)
  from jsonb_array_elements(p_rows) r;
$$;

-- Splits p_amount (whole sen) across p_weights so the parts add up exactly;
-- leftover sen go to the largest remainders, earlier lines winning ties.
-- All-zero weights split evenly. Same rule as allocate() in
-- lib/features/sales/domain/sale_calculator.dart.
create or replace function public.allocate_sen(p_amount numeric, p_weights numeric[])
returns numeric[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_n int := coalesce(array_length(p_weights, 1), 0);
  v_sen bigint := round(p_amount * 100);
  v_total numeric;
  v_weights numeric[] := p_weights;
  v_shares bigint[] := '{}';
  v_left bigint;
  v_i int;
  v_result numeric[] := '{}';
begin
  if p_amount < 0 or exists (select 1 from unnest(p_weights) w where w < 0) then
    raise exception 'Allocation amounts and weights must not be negative' using errcode = '22023';
  end if;
  if v_n = 0 then
    if v_sen = 0 then return '{}'; end if;
    raise exception 'Nothing to allocate across' using errcode = '22023';
  end if;
  select sum(w) into v_total from unnest(v_weights) w;
  if v_total = 0 then
    v_weights := array_fill(1::numeric, array[v_n]);
    v_total := v_n;
  end if;

  for v_i in 1 .. v_n loop
    v_shares := v_shares || trunc(v_sen * v_weights[v_i] / v_total)::bigint;
  end loop;
  v_left := v_sen - (select sum(s) from unnest(v_shares) s);

  for v_i in
    select o.i
    from generate_series(1, v_n) o(i)
    order by (v_sen * v_weights[o.i] / v_total) - trunc(v_sen * v_weights[o.i] / v_total) desc, o.i
  loop
    exit when v_left <= 0;
    v_shares[v_i] := v_shares[v_i] + 1;
    v_left := v_left - 1;
  end loop;

  for v_i in 1 .. v_n loop
    v_result := v_result || (v_shares[v_i]::numeric / 100);
  end loop;
  return v_result;
end;
$$;

-- Points the original entry at the entry that reverses it (the one change
-- the ledger's immutability trigger allows on a posted entry).
create or replace function public.link_reversal(p_original uuid, p_reversal uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.journal_entries set reversed_by_entry_id = p_reversal where id = p_original;
$$;
revoke execute on function public.link_reversal(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Approval PINs (void, refund at the counter)
-- ---------------------------------------------------------------------------
-- PIN hashes live in their own table with row level security on and no
-- policies, so no client can read them, and they are bcrypt hashes
-- (pgcrypto), not the fast hash the in-memory demo uses. The column added
-- in Phase 1 is dropped so nothing can leak through business_members.
create extension if not exists pgcrypto with schema extensions;

alter table public.business_members drop column if exists approval_pin_hash;

create table public.approval_pins (
  business_id  uuid not null references public.businesses (id) on delete cascade,
  user_id      uuid not null references auth.users (id) on delete cascade,
  pin_hash     text not null,
  updated_at   timestamptz not null default now(),
  primary key (business_id, user_id)
);

-- Wrong PINs, per business and per person asking. Five in 15 minutes lock
-- that person out of PIN approvals (same rule as ApprovalService).
create table public.approval_failures (
  id            bigint generated always as identity primary key,
  business_id   uuid not null references public.businesses (id) on delete cascade,
  requested_by  uuid not null references auth.users (id) on delete cascade,
  failed_at     timestamptz not null default now()
);
create index approval_failures_idx
  on public.approval_failures (business_id, requested_by, failed_at desc);

-- One-use approvals issued by request_approval and spent by void_sale or
-- refund_sale within two minutes.
create table public.approval_grants (
  id            uuid primary key default gen_random_uuid(),
  business_id   uuid not null references public.businesses (id) on delete cascade,
  requested_by  uuid not null references auth.users (id) on delete cascade,
  approver_id   uuid not null references auth.users (id) on delete cascade,
  permission    text not null references public.permissions (code),
  expires_at    timestamptz not null default now() + interval '2 minutes',
  used_at       timestamptz
);

alter table public.approval_pins     enable row level security;
alter table public.approval_failures enable row level security;
alter table public.approval_grants   enable row level security;
-- No policies on purpose: only the functions below touch these tables.

-- The signed-in member sets their own approval PIN (4 to 8 digits).
create or replace function public.set_approval_pin(p_business_id uuid, p_pin text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  if not public.is_member(p_business_id) then
    raise exception 'Not a member of this business' using errcode = '42501';
  end if;
  if p_pin !~ '^[0-9]{4,8}$' then
    raise exception 'The PIN must be 4 to 8 digits' using errcode = '22023';
  end if;
  insert into public.approval_pins (business_id, user_id, pin_hash)
  values (p_business_id, auth.uid(), extensions.crypt(p_pin, extensions.gen_salt('bf', 10)))
  on conflict (business_id, user_id)
  do update set pin_hash = excluded.pin_hash, updated_at = now();
end;
$$;

-- A manager or the owner types their PIN on the caller's device. Returns a
-- one-use approval for p_permission, or null when the PIN is wrong. It
-- returns null rather than raising so that the failed attempt is kept.
create or replace function public.request_approval(
  p_business_id uuid, p_permission text, p_pin text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_approver uuid;
  v_grant uuid;
begin
  if auth.uid() is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  if not public.is_member(p_business_id) then
    raise exception 'Not a member of this business' using errcode = '42501';
  end if;
  if (select count(*) from public.approval_failures f
      where f.business_id = p_business_id and f.requested_by = auth.uid()
        and f.failed_at > now() - interval '15 minutes') >= 5 then
    raise exception 'Too many wrong PINs. Try again in 15 minutes.' using errcode = '42501';
  end if;

  select m.user_id into v_approver
  from public.business_members m
  join public.approval_pins ap on ap.business_id = m.business_id and ap.user_id = m.user_id
  where m.business_id = p_business_id
    and m.status = 'active'
    and ap.pin_hash = extensions.crypt(coalesce(btrim(p_pin), ''), ap.pin_hash)
    and (m.role = 'owner' or exists (
          select 1 from public.role_permissions rp
          where rp.business_id = m.business_id and rp.role = m.role
            and rp.permission = p_permission))
  limit 1;

  if v_approver is null then
    insert into public.approval_failures (business_id, requested_by)
    values (p_business_id, auth.uid());
    return null;
  end if;
  insert into public.approval_grants (business_id, requested_by, approver_id, permission)
  values (p_business_id, auth.uid(), v_approver, p_permission)
  returning id into v_grant;
  return v_grant;
end;
$$;

-- Returns who authorised the action: the caller if they hold the
-- permission, otherwise the approver of an unused, unexpired grant that the
-- caller obtained from request_approval. Spends the grant.
create or replace function public.authorise_action(
  p_business_id uuid, p_permission text, p_approval uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_approver uuid;
begin
  if public.has_permission(p_business_id, p_permission) then
    return auth.uid();
  end if;
  update public.approval_grants g
  set used_at = now()
  where g.id = p_approval
    and g.business_id = p_business_id
    and g.requested_by = auth.uid()
    and g.permission = p_permission
    and g.used_at is null
    and g.expires_at > now()
  returning g.approver_id into v_approver;
  if v_approver is null then
    raise exception 'A manager or the owner must approve this' using errcode = '42501';
  end if;
  return v_approver;
end;
$$;
revoke execute on function public.authorise_action(uuid, text, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Products
-- ---------------------------------------------------------------------------
create table public.product_categories (
  id                    uuid primary key default gen_random_uuid(),
  business_id           uuid not null references public.businesses (id) on delete cascade,
  name                  text not null check (length(btrim(name)) between 1 and 60),
  revenue_account_code  text not null check (revenue_account_code in ('4000', '4100', '4200')),
  sort_order            int not null default 0,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  unique (business_id, name)
);

create table public.products (
  id               uuid primary key default gen_random_uuid(),
  business_id      uuid not null references public.businesses (id) on delete cascade,
  category_id      uuid not null references public.product_categories (id),
  name             text not null check (length(btrim(name)) between 1 and 80),
  sku              text not null check (sku = upper(btrim(sku)) and length(sku) between 1 and 40),
  description      text not null default '',
  selling_price    numeric(12, 2) not null check (selling_price >= 0),
  cost_price       numeric(12, 2) check (cost_price >= 0),
  is_available     boolean not null default true,
  track_inventory  boolean not null default false,
  is_archived      boolean not null default false,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  unique (business_id, sku),
  check (not is_archived or not is_available)
);
create index products_category_idx on public.products (business_id, category_id);

create trigger product_categories_updated_at before update on public.product_categories
  for each row execute function public.set_updated_at();
create trigger products_updated_at before update on public.products
  for each row execute function public.set_updated_at();

-- A product's category must belong to the same business.
create or replace function public.check_product_category()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.product_categories c
    where c.id = new.category_id and c.business_id = new.business_id) then
    raise exception 'Choose a category of this business' using errcode = '23503';
  end if;
  return new;
end;
$$;
create trigger products_category_check before insert or update on public.products
  for each row execute function public.check_product_category();

-- ---------------------------------------------------------------------------
-- Sales
-- ---------------------------------------------------------------------------

-- Payment method → the account the money lands in.
-- Same as PaymentMethod in lib/features/sales/domain/sale_calculator.dart.
create or replace function public.payment_account_code(p_method text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_method
    when 'cash' then '1000'
    when 'duitnow_qr' then '1120'
    when 'card' then '1110'
    when 'online_transfer' then '1100'
    when 'other' then '1100'
  end;
$$;

-- Cash is always rounded to the nearest 5 sen, as in calculateSale();
-- business_settings.cash_rounding_enabled is reserved and not read yet.
create or replace function public.cash_round(p_amount numeric)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select round(p_amount * 20) / 20;
$$;

create table public.sales (
  id                      uuid primary key default gen_random_uuid(),
  business_id             uuid not null references public.businesses (id) on delete cascade,
  sale_no                 text not null,
  business_date           date not null,
  cashier_id              uuid not null references auth.users (id),
  subtotal                numeric(12, 2) not null check (subtotal >= 0),
  discount                numeric(12, 2) not null check (discount >= 0 and discount <= subtotal),
  tax                     numeric(12, 2) not null check (tax >= 0),
  prices_include_tax      boolean not null,
  rounding_adjustment     numeric(12, 2) not null check (abs(rounding_adjustment) < 0.05),
  total                   numeric(12, 2) not null check (total >= 0),
  payment_method          text not null check (public.payment_account_code(payment_method) is not null),
  status                  text not null default 'completed'
                            check (status in ('completed', 'voided', 'partially_refunded', 'refunded')),
  journal_entry_id        uuid references public.journal_entries (id),
  voided_by               uuid references auth.users (id),
  void_reason             text,
  void_journal_entry_id   uuid references public.journal_entries (id),
  void_idempotency_key    text,
  amount_refunded         numeric(12, 2) not null default 0 check (amount_refunded between 0 and total),
  idempotency_key         text not null,
  created_at              timestamptz not null default now(),
  unique (business_id, sale_no),
  unique (business_id, idempotency_key),
  check (status <> 'voided' or (void_reason is not null and void_journal_entry_id is not null))
);
create index sales_business_date_idx on public.sales (business_id, business_date desc);
create index sales_cashier_idx on public.sales (business_id, cashier_id, business_date desc);

create table public.sale_items (
  id                    uuid primary key default gen_random_uuid(),
  business_id           uuid not null references public.businesses (id) on delete cascade,
  sale_id               uuid not null references public.sales (id) on delete cascade,
  line_no               int not null check (line_no > 0),
  product_id            uuid not null references public.products (id),
  product_name          text not null,
  revenue_account_code  text not null,
  quantity              int not null check (quantity > 0),
  unit_price            numeric(12, 2) not null check (unit_price >= 0),
  gross                 numeric(12, 2) not null,
  discount              numeric(12, 2) not null check (discount >= 0),
  tax                   numeric(12, 2) not null check (tax >= 0),
  revenue               numeric(12, 2) not null,
  total                 numeric(12, 2) not null,
  refunded_quantity     int not null default 0 check (refunded_quantity between 0 and quantity),
  refunded_total        numeric(12, 2) not null default 0,
  refunded_tax          numeric(12, 2) not null default 0,
  unique (sale_id, line_no),
  check (gross = unit_price * quantity)
);
create index sale_items_product_idx on public.sale_items (business_id, product_id);

create table public.payments (
  id              uuid primary key default gen_random_uuid(),
  business_id     uuid not null references public.businesses (id) on delete cascade,
  sale_id         uuid not null references public.sales (id) on delete cascade,
  method          text not null check (public.payment_account_code(method) is not null),
  amount          numeric(12, 2) not null check (amount >= 0),
  tendered        numeric(12, 2) not null check (tendered >= amount),
  change_given    numeric(12, 2) not null check (change_given = tendered - amount),
  created_at      timestamptz not null default now()
);
create index payments_sale_idx on public.payments (sale_id);

-- A refund can pay out RM 0.00 (a free item, or the last sen already paid
-- back by cash rounding) but always covers at least one item. Refunds of
-- nothing but RM 0.00 post no journal entry.
create table public.refunds (
  id                      uuid primary key default gen_random_uuid(),
  business_id             uuid not null references public.businesses (id) on delete cascade,
  refund_no               text not null,
  sale_id                 uuid not null references public.sales (id),
  created_by              uuid not null references auth.users (id),
  approved_by             uuid not null references auth.users (id),
  reason                  text not null check (length(btrim(reason)) > 0),
  amount_before_rounding  numeric(12, 2) not null check (amount_before_rounding >= 0),
  amount_paid             numeric(12, 2) not null check (amount_paid >= 0),
  journal_entry_id        uuid references public.journal_entries (id),
  idempotency_key         text not null,
  created_at              timestamptz not null default now(),
  unique (business_id, refund_no),
  unique (business_id, idempotency_key),
  check (journal_entry_id is not null or (amount_before_rounding = 0 and amount_paid = 0))
);
create index refunds_sale_idx on public.refunds (sale_id);

create table public.refund_items (
  id            uuid primary key default gen_random_uuid(),
  business_id   uuid not null references public.businesses (id) on delete cascade,
  refund_id     uuid not null references public.refunds (id) on delete cascade,
  sale_item_id  uuid not null references public.sale_items (id),
  quantity      int not null check (quantity > 0),
  total         numeric(12, 2) not null check (total >= 0),
  tax           numeric(12, 2) not null check (tax >= 0)
);

-- Payments and refunds are written once, only by the functions below.
create or replace function public.sales_rows_are_append_only()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'Payments and refunds cannot be changed' using errcode = '42501';
end;
$$;
create trigger payments_append_only before update or delete on public.payments
  for each row execute function public.sales_rows_are_append_only();
create trigger refunds_append_only before update or delete on public.refunds
  for each row execute function public.sales_rows_are_append_only();
create trigger refund_items_append_only before update or delete on public.refund_items
  for each row execute function public.sales_rows_are_append_only();

-- Deletes a product with no sales; archives one that has sales.
create or replace function public.delete_product(p_product_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business uuid;
begin
  select business_id into v_business from public.products where id = p_product_id;
  if v_business is null then
    raise exception 'Product not found' using errcode = 'P0002';
  end if;
  perform public.require_permission(v_business, 'products.manage');
  if exists (select 1 from public.sale_items si where si.product_id = p_product_id) then
    update public.products set is_archived = true, is_available = false where id = p_product_id;
    return 'archived';
  end if;
  delete from public.products where id = p_product_id;
  return 'deleted';
end;
$$;

-- Signed posting rows (positive = debit) for a stored sale. A void posts
-- the same rows negated.
create or replace function public.sale_posting_rows(p_sale_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_array(
           jsonb_build_object('code', public.payment_account_code(s.payment_method), 'amount', s.total),
           jsonb_build_object('code', '4800', 'amount', s.discount),
           jsonb_build_object('code', '2200', 'amount', -s.tax),
           jsonb_build_object('code', '7200', 'amount', -s.rounding_adjustment))
         || coalesce((
           select jsonb_agg(jsonb_build_object('code', si.revenue_account_code, 'amount', -si.revenue))
           from public.sale_items si where si.sale_id = s.id), '[]'::jsonb)
  from public.sales s
  where s.id = p_sale_id;
$$;
revoke execute on function public.sale_posting_rows(uuid) from public, anon, authenticated;

-- Records a sale. p_items: [{"product_id": uuid, "quantity": int}, ...] in
-- cart order. p_discount_type: 'none', 'fixed' (RM) or 'percent'.
-- Prices, tax and rounding are worked out here from the stored menu and
-- settings, never trusted from the device. p_expected_total is the amount
-- the cashier was shown; if it differs the sale is refused, so the money
-- taken always matches the books.
create or replace function public.complete_sale(
  p_business_id      uuid,
  p_items            jsonb,
  p_payment_method   text,
  p_tendered         numeric,
  p_discount_type    text,
  p_discount_value   numeric,
  p_expected_total   numeric,
  p_idempotency_key  text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sale_id uuid;
  v_settings public.business_settings;
  v_item record;
  v_product public.products;
  v_category public.product_categories;
  v_product_ids uuid[] := '{}';
  v_names text[] := '{}';
  v_codes text[] := '{}';
  v_qty int[] := '{}';
  v_prices numeric[] := '{}';
  v_gross numeric[] := '{}';
  v_nets numeric[] := '{}';
  v_line_discounts numeric[];
  v_line_taxes numeric[];
  v_subtotal numeric := 0;
  v_discount numeric := 0;
  v_net numeric;
  v_tax numeric := 0;
  v_rate numeric;
  v_inclusive boolean;
  v_before numeric;
  v_payable numeric;
  v_tendered numeric;
  v_sale_no text;
  v_entry uuid;
  v_i int;
  v_n int;
begin
  perform public.require_idempotency_key(p_idempotency_key);
  select id into v_sale_id from public.sales
  where business_id = p_business_id and idempotency_key = p_idempotency_key;
  if found then return v_sale_id; end if;

  perform public.require_permission(p_business_id, 'sales.create');
  if public.payment_account_code(p_payment_method) is null then
    raise exception 'Unknown payment method %', p_payment_method using errcode = '22023';
  end if;
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'The cart is empty' using errcode = '22023';
  end if;

  for v_item in
    select (x ->> 'product_id')::uuid as product_id, (x ->> 'quantity')::int as quantity
    from jsonb_array_elements(p_items) with ordinality as t(x, n)
    order by n
  loop
    select * into v_product from public.products
    where id = v_item.product_id and business_id = p_business_id;
    if not found or v_product.is_archived then
      raise exception 'A product in the cart is no longer on the menu' using errcode = '22023';
    end if;
    if not v_product.is_available then
      raise exception '% is not available', v_product.name using errcode = '22023';
    end if;
    if v_item.quantity is null or v_item.quantity <= 0 then
      raise exception 'Quantity for % must be at least 1', v_product.name using errcode = '22023';
    end if;
    select * into v_category from public.product_categories where id = v_product.category_id;
    v_product_ids := v_product_ids || v_product.id;
    v_names := v_names || v_product.name;
    v_codes := v_codes || v_category.revenue_account_code;
    v_qty := v_qty || v_item.quantity;
    v_prices := v_prices || v_product.selling_price;
    v_gross := v_gross || (v_product.selling_price * v_item.quantity);
    v_subtotal := v_subtotal + v_product.selling_price * v_item.quantity;
  end loop;
  v_n := array_length(v_product_ids, 1);

  -- Discount: fixed RM or percent of subtotal, capped at the subtotal.
  case coalesce(p_discount_type, 'none')
    when 'none' then v_discount := 0;
    when 'fixed' then v_discount := coalesce(p_discount_value, 0);
    when 'percent' then
      if p_discount_value is null or p_discount_value < 0 or p_discount_value > 100 then
        raise exception 'A percentage discount must be 0-100%%' using errcode = '22023';
      end if;
      v_discount := round(v_subtotal * p_discount_value / 100, 2);
    else
      raise exception 'Unknown discount type %', p_discount_type using errcode = '22023';
  end case;
  if v_discount < 0 or v_discount <> round(v_discount, 2) then
    raise exception 'A discount must be a positive amount in whole sen' using errcode = '22023';
  end if;
  v_discount := least(v_discount, v_subtotal);
  v_line_discounts := public.allocate_sen(v_discount, v_gross);
  for v_i in 1 .. v_n loop
    v_nets := v_nets || (v_gross[v_i] - v_line_discounts[v_i]);
  end loop;
  v_net := v_subtotal - v_discount;

  -- SST (off unless the owner turned it on).
  select * into v_settings from public.business_settings where business_id = p_business_id;
  v_rate := case when coalesce(v_settings.tax_enabled, false) then v_settings.tax_rate else 0 end;
  v_inclusive := v_rate > 0 and v_settings.prices_include_tax;
  if v_rate > 0 then
    v_tax := round(v_net * v_rate / (case when v_inclusive then 100 + v_rate else 100 end), 2);
  end if;
  v_line_taxes := public.allocate_sen(v_tax, v_nets);

  v_before := case when v_rate > 0 and not v_inclusive then v_net + v_tax else v_net end;
  v_payable := case when p_payment_method = 'cash' then public.cash_round(v_before) else v_before end;
  if p_expected_total is not null and p_expected_total <> v_payable then
    raise exception 'Prices or tax changed. The total is now RM %; check it with the customer.',
      to_char(v_payable, 'FM999,999,990.00') using errcode = '22023';
  end if;
  if p_payment_method = 'cash' then
    if p_tendered is null or p_tendered < v_payable or p_tendered <> round(p_tendered, 2) then
      raise exception 'Cash received must be at least RM %', to_char(v_payable, 'FM999,999,990.00')
        using errcode = '22023';
    end if;
    v_tendered := p_tendered;
  else
    v_tendered := v_payable;
  end if;

  v_sale_no := 'S-' || lpad(public.next_number(p_business_id, 'sale')::text, 6, '0');
  begin
    insert into public.sales (
      business_id, sale_no, business_date, cashier_id, subtotal, discount, tax,
      prices_include_tax, rounding_adjustment, total, payment_method, idempotency_key)
    values (
      p_business_id, v_sale_no, public.business_today(p_business_id), auth.uid(),
      v_subtotal, v_discount, v_tax, v_inclusive, v_payable - v_before, v_payable,
      p_payment_method, p_idempotency_key)
    returning id into v_sale_id;
  exception when unique_violation then
    select id into v_sale_id from public.sales
    where business_id = p_business_id and idempotency_key = p_idempotency_key;
    if found then return v_sale_id; end if;
    raise;
  end;

  for v_i in 1 .. v_n loop
    insert into public.sale_items (
      business_id, sale_id, line_no, product_id, product_name, revenue_account_code,
      quantity, unit_price, gross, discount, tax, revenue, total)
    values (
      p_business_id, v_sale_id, v_i, v_product_ids[v_i], v_names[v_i], v_codes[v_i],
      v_qty[v_i], v_prices[v_i], v_gross[v_i], v_line_discounts[v_i], v_line_taxes[v_i],
      case when v_inclusive then v_gross[v_i] - v_line_taxes[v_i] else v_gross[v_i] end,
      case when v_rate > 0 and not v_inclusive then v_nets[v_i] + v_line_taxes[v_i] else v_nets[v_i] end);
  end loop;

  insert into public.payments (business_id, sale_id, method, amount, tendered, change_given)
  values (p_business_id, v_sale_id, p_payment_method, v_payable, v_tendered, v_tendered - v_payable);

  v_entry := public.post_journal(
    p_business_id, public.business_today(p_business_id),
    'Sale ' || v_sale_no, 'sale', v_sale_id,
    public.journal_lines_by_code(p_business_id, public.sale_posting_rows(v_sale_id)),
    'sale:' || p_idempotency_key);
  update public.sales set journal_entry_id = v_entry where id = v_sale_id;
  return v_sale_id;
end;
$$;

-- Cancels a sale on the day it was made, reversing its journal entry.
-- A user without sales.void passes an approval from request_approval.
create or replace function public.void_sale(
  p_sale_id          uuid,
  p_reason           text,
  p_approval         uuid,
  p_idempotency_key  text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sale public.sales;
  v_approver uuid;
  v_entry uuid;
begin
  perform public.require_idempotency_key(p_idempotency_key);
  select * into v_sale from public.sales where id = p_sale_id for update;
  if not found or not public.is_member(v_sale.business_id) then
    raise exception 'Sale not found' using errcode = 'P0002';
  end if;
  if v_sale.status = 'voided' and v_sale.void_idempotency_key = p_idempotency_key then
    return v_sale.id;
  end if;
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'Give a reason for the void' using errcode = '22023';
  end if;
  if v_sale.status <> 'completed' then
    raise exception 'Only completed sales can be voided. Use a refund instead.' using errcode = '22023';
  end if;
  if v_sale.business_date <> public.business_today(v_sale.business_id) then
    raise exception 'Sales can only be voided on the day they were made. Use a refund instead.'
      using errcode = '22023';
  end if;
  v_approver := public.authorise_action(v_sale.business_id, 'sales.void', p_approval);

  v_entry := public.post_journal(
    v_sale.business_id, public.business_today(v_sale.business_id),
    'Void of sale ' || v_sale.sale_no || ': ' || btrim(p_reason), 'void', v_sale.id,
    public.journal_lines_by_code(v_sale.business_id,
                                 public.negate_rows(public.sale_posting_rows(v_sale.id))),
    'void:' || p_idempotency_key,
    v_sale.journal_entry_id);
  perform public.link_reversal(v_sale.journal_entry_id, v_entry);

  update public.sales
  set status = 'voided', voided_by = v_approver, void_reason = btrim(p_reason),
      void_journal_entry_id = v_entry, void_idempotency_key = p_idempotency_key
  where id = v_sale.id;
  return v_sale.id;
end;
$$;

-- Refunds some or all items. p_items: [{"line_no": int, "quantity": int}].
-- The last units of a line take what is left of it; the refund that
-- empties the sale pays back exactly what is left of the total. Same rules
-- as SalesService.quoteRefund.
create or replace function public.refund_sale(
  p_sale_id          uuid,
  p_items            jsonb,
  p_reason           text,
  p_approval         uuid,
  p_idempotency_key  text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sale public.sales;
  v_refund_id uuid;
  v_req record;
  v_line public.sale_items;
  v_total numeric;
  v_tax numeric;
  v_before numeric := 0;
  v_tax_back numeric := 0;
  v_paid numeric;
  v_all boolean;
  v_approver uuid;
  v_refund_no text;
  v_entry uuid;
begin
  perform public.require_idempotency_key(p_idempotency_key);
  select * into v_sale from public.sales where id = p_sale_id for update;
  if not found or not public.is_member(v_sale.business_id) then
    raise exception 'Sale not found' using errcode = 'P0002';
  end if;
  select id into v_refund_id from public.refunds
  where business_id = v_sale.business_id and idempotency_key = p_idempotency_key;
  if found then return v_refund_id; end if;

  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'Give a reason for the refund' using errcode = '22023';
  end if;
  if v_sale.status in ('voided', 'refunded') then
    raise exception 'This sale is % and cannot be refunded', v_sale.status using errcode = '22023';
  end if;

  create temp table if not exists refund_work (
    sale_item_id uuid, quantity int, total numeric, tax numeric) on commit drop;
  delete from refund_work;

  for v_req in
    select (x ->> 'line_no')::int as line_no, sum((x ->> 'quantity')::int) as quantity
    from jsonb_array_elements(p_items) x
    group by 1
    having sum((x ->> 'quantity')::int) <> 0
  loop
    select * into v_line from public.sale_items
    where sale_id = v_sale.id and line_no = v_req.line_no;
    if not found then
      raise exception 'That item is not on this sale' using errcode = '22023';
    end if;
    if v_req.quantity < 0 or v_req.quantity > v_line.quantity - v_line.refunded_quantity then
      raise exception 'Only % x % can still be refunded',
        v_line.quantity - v_line.refunded_quantity, v_line.product_name using errcode = '22023';
    end if;
    if v_req.quantity = v_line.quantity - v_line.refunded_quantity then
      v_total := v_line.total - v_line.refunded_total;
      v_tax := v_line.tax - v_line.refunded_tax;
    else
      v_total := round(v_line.total * v_req.quantity / v_line.quantity, 2);
      v_tax := round(v_line.tax * v_req.quantity / v_line.quantity, 2);
    end if;
    insert into refund_work values (v_line.id, v_req.quantity, v_total, v_tax);
    v_before := v_before + v_total;
    v_tax_back := v_tax_back + v_tax;
  end loop;
  if not exists (select 1 from refund_work) then
    raise exception 'Choose at least one item to refund' using errcode = '22023';
  end if;

  v_approver := public.authorise_action(v_sale.business_id, 'sales.refund', p_approval);

  select bool_and(si.quantity - si.refunded_quantity = coalesce(w.quantity, 0)) into v_all
  from public.sale_items si
  left join refund_work w on w.sale_item_id = si.id
  where si.sale_id = v_sale.id;
  v_paid := case
    when v_all then v_sale.total - v_sale.amount_refunded
    when v_sale.payment_method = 'cash' then public.cash_round(v_before)
    else v_before end;

  v_refund_no := 'R-' || lpad(public.next_number(v_sale.business_id, 'refund')::text, 6, '0');
  v_refund_id := gen_random_uuid();
  -- Nothing to post when only RM 0.00 changes hands.
  if v_before <> 0 or v_paid <> 0 then
    v_entry := public.post_journal(
      v_sale.business_id, public.business_today(v_sale.business_id),
      'Refund ' || v_refund_no || ' for sale ' || v_sale.sale_no || ': ' || btrim(p_reason),
      'refund', v_refund_id,
      public.journal_lines_by_code(v_sale.business_id, jsonb_build_array(
        jsonb_build_object('code', '4900', 'amount', v_before - v_tax_back),
        jsonb_build_object('code', '2200', 'amount', v_tax_back),
        jsonb_build_object('code', public.payment_account_code(v_sale.payment_method), 'amount', -v_paid),
        jsonb_build_object('code', '7200', 'amount', v_paid - v_before))),
      'refund:' || p_idempotency_key);
  end if;

  insert into public.refunds (
    id, business_id, refund_no, sale_id, created_by, approved_by, reason,
    amount_before_rounding, amount_paid, journal_entry_id, idempotency_key)
  values (
    v_refund_id, v_sale.business_id, v_refund_no, v_sale.id, auth.uid(), v_approver,
    btrim(p_reason), v_before, v_paid, v_entry, p_idempotency_key);
  insert into public.refund_items (business_id, refund_id, sale_item_id, quantity, total, tax)
  select v_sale.business_id, v_refund_id, w.sale_item_id, w.quantity, w.total, w.tax
  from refund_work w;

  update public.sale_items si
  set refunded_quantity = si.refunded_quantity + w.quantity,
      refunded_total = si.refunded_total + w.total,
      refunded_tax = si.refunded_tax + w.tax
  from refund_work w
  where w.sale_item_id = si.id;

  update public.sales s
  set amount_refunded = s.amount_refunded + v_paid,
      status = case when v_all then 'refunded' else 'partially_refunded' end
  where s.id = v_sale.id;
  return v_refund_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- Expenses
-- ---------------------------------------------------------------------------
create table public.expense_categories (
  id            uuid primary key default gen_random_uuid(),
  business_id   uuid not null references public.businesses (id) on delete cascade,
  name          text not null check (length(btrim(name)) between 1 and 60),
  account_code  text not null check (account_code ~ '^[56][0-9]{3}$'),
  created_at    timestamptz not null default now(),
  unique (business_id, name)
);

-- Default categories and the accounts they post to.
-- Same as defaultExpenseCategories in lib/features/expenses/domain/expense.dart.
create or replace function public.seed_expense_categories(p_business_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.expense_categories (business_id, name, account_code)
  select p_business_id, c.name, c.code
  from (values
    ('Ingredients', '5000'),
    ('Rent', '6000'),
    ('Electricity', '6100'),
    ('Water', '6110'),
    ('Salaries', '6200'),
    ('Packaging', '6600'),
    ('Transportation', '6400'),
    ('Maintenance', '6500'),
    ('Marketing', '6300'),
    ('Miscellaneous', '6990')
  ) as c(name, code)
  on conflict (business_id, name) do nothing;
$$;
revoke execute on function public.seed_expense_categories(uuid) from public, anon, authenticated;

create or replace function public.seed_expense_categories_on_business()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.seed_expense_categories(new.id);
  return new;
end;
$$;
create trigger businesses_seed_expense_categories after insert on public.businesses
  for each row execute function public.seed_expense_categories_on_business();
select public.seed_expense_categories(b.id) from public.businesses b;

-- Where an expense was paid from → the account credited.
-- Same as ExpensePaidFrom in lib/features/expenses/domain/expense.dart.
create or replace function public.expense_paid_from_code(p_paid_from text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_paid_from
    when 'cash' then '1000'
    when 'bank' then '1100'
    when 'unpaid' then '2000'
  end;
$$;

create table public.expenses (
  id                  uuid primary key default gen_random_uuid(),
  business_id         uuid not null references public.businesses (id) on delete cascade,
  expense_no          text not null,
  name                text not null check (length(btrim(name)) between 1 and 120),
  category_id         uuid not null references public.expense_categories (id),
  amount              numeric(12, 2) not null check (amount > 0),
  expense_date        date not null,
  paid_from           text not null check (public.expense_paid_from_code(paid_from) is not null),
  supplier_name       text not null default '',
  description         text not null default '',
  created_by          uuid not null references auth.users (id),
  status              text not null default 'pending_approval'
                        check (status in ('pending_approval', 'approved', 'rejected', 'reversed')),
  approved_by         uuid references auth.users (id),
  approved_at         timestamptz,
  rejected_by         uuid references auth.users (id),
  rejection_reason    text,
  journal_entry_id    uuid references public.journal_entries (id),
  reversed_by         uuid references auth.users (id),
  reversal_entry_id   uuid references public.journal_entries (id),
  reversal_reason     text,
  idempotency_key     text not null,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  unique (business_id, expense_no),
  unique (business_id, idempotency_key),
  check (status not in ('approved', 'reversed') or journal_entry_id is not null),
  check (status <> 'reversed' or reversal_entry_id is not null),
  check (status <> 'rejected' or rejection_reason is not null)
);
create index expenses_business_date_idx on public.expenses (business_id, expense_date desc);
create trigger expenses_updated_at before update on public.expenses
  for each row execute function public.set_updated_at();

-- Posts an expense: debit its category's account, credit where it was
-- paid from. p_key is the full, already-prefixed journal key.
create or replace function public.post_expense_approval(p_expense public.expenses, p_key text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text;
  v_entry uuid;
begin
  select account_code into v_code from public.expense_categories where id = p_expense.category_id;
  v_entry := public.post_journal(
    p_expense.business_id, p_expense.expense_date,
    'Expense ' || p_expense.expense_no || ': ' || p_expense.name, 'expense', p_expense.id,
    public.journal_lines_by_code(p_expense.business_id, jsonb_build_array(
      jsonb_build_object('code', v_code, 'amount', p_expense.amount),
      jsonb_build_object('code', public.expense_paid_from_code(p_expense.paid_from),
                         'amount', -p_expense.amount))),
    p_key);
  update public.expenses
  set status = 'approved', approved_by = auth.uid(), approved_at = now(), journal_entry_id = v_entry
  where id = p_expense.id;
  return v_entry;
end;
$$;
revoke execute on function public.post_expense_approval(public.expenses, text)
  from public, anon, authenticated;

create or replace function public.submit_expense(
  p_business_id      uuid,
  p_name             text,
  p_category_id      uuid,
  p_amount           numeric,
  p_expense_date     date,
  p_paid_from        text,
  p_supplier_name    text,
  p_description      text,
  p_approve_now      boolean,
  p_idempotency_key  text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_expense public.expenses;
begin
  perform public.require_idempotency_key(p_idempotency_key);
  select * into v_expense from public.expenses
  where business_id = p_business_id and idempotency_key = 'submit:' || p_idempotency_key;
  if found then return v_expense.id; end if;

  perform public.require_permission(p_business_id, 'expenses.create');
  if p_approve_now then
    perform public.require_permission(p_business_id, 'expenses.approve');
  end if;
  if coalesce(btrim(p_name), '') = '' then
    raise exception 'Enter what the expense was for' using errcode = '22023';
  end if;
  if not exists (select 1 from public.expense_categories
                 where id = p_category_id and business_id = p_business_id) then
    raise exception 'Choose a category' using errcode = '22023';
  end if;
  if p_amount is null or p_amount <= 0 or p_amount <> round(p_amount, 2) then
    raise exception 'The amount must be more than RM 0.00, in whole sen' using errcode = '22023';
  end if;
  if p_expense_date is null or p_expense_date > public.business_today(p_business_id) then
    raise exception 'The date cannot be in the future' using errcode = '22023';
  end if;
  if public.expense_paid_from_code(p_paid_from) is null then
    raise exception 'Choose where it was paid from' using errcode = '22023';
  end if;

  insert into public.expenses (
    business_id, expense_no, name, category_id, amount, expense_date, paid_from,
    supplier_name, description, created_by, idempotency_key)
  values (
    p_business_id,
    'E-' || lpad(public.next_number(p_business_id, 'expense')::text, 6, '0'),
    btrim(p_name), p_category_id, p_amount, p_expense_date, p_paid_from,
    coalesce(btrim(p_supplier_name), ''), coalesce(btrim(p_description), ''),
    auth.uid(), 'submit:' || p_idempotency_key)
  returning * into v_expense;

  if p_approve_now then
    perform public.post_expense_approval(v_expense, 'expense:approve-now:' || p_idempotency_key);
  end if;
  return v_expense.id;
end;
$$;

create or replace function public.approve_expense(p_expense_id uuid, p_idempotency_key text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_expense public.expenses;
begin
  perform public.require_idempotency_key(p_idempotency_key);
  select * into v_expense from public.expenses where id = p_expense_id for update;
  if not found or not public.is_member(v_expense.business_id) then
    raise exception 'Expense not found' using errcode = 'P0002';
  end if;
  perform public.require_permission(v_expense.business_id, 'expenses.approve');
  if v_expense.status = 'approved' and exists (
       select 1 from public.journal_entries e
       where e.id = v_expense.journal_entry_id
         and e.idempotency_key = 'expense:approve:' || p_idempotency_key) then
    return v_expense.id;
  end if;
  if v_expense.status <> 'pending_approval' then
    raise exception 'Only expenses waiting for approval can be approved' using errcode = '22023';
  end if;
  perform public.post_expense_approval(v_expense, 'expense:approve:' || p_idempotency_key);
  return v_expense.id;
end;
$$;

create or replace function public.reject_expense(p_expense_id uuid, p_reason text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_expense public.expenses;
begin
  select * into v_expense from public.expenses where id = p_expense_id for update;
  if not found or not public.is_member(v_expense.business_id) then
    raise exception 'Expense not found' using errcode = 'P0002';
  end if;
  perform public.require_permission(v_expense.business_id, 'expenses.approve');
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'Give a reason for rejecting it' using errcode = '22023';
  end if;
  if v_expense.status <> 'pending_approval' then
    raise exception 'Only expenses waiting for approval can be rejected' using errcode = '22023';
  end if;
  update public.expenses
  set status = 'rejected', rejected_by = auth.uid(), rejection_reason = btrim(p_reason)
  where id = p_expense_id;
  return p_expense_id;
end;
$$;

-- Corrects an approved expense by posting the opposite entry.
create or replace function public.reverse_expense(
  p_expense_id uuid, p_reason text, p_idempotency_key text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_expense public.expenses;
  v_code text;
  v_entry uuid;
begin
  perform public.require_idempotency_key(p_idempotency_key);
  select * into v_expense from public.expenses where id = p_expense_id for update;
  if not found or not public.is_member(v_expense.business_id) then
    raise exception 'Expense not found' using errcode = 'P0002';
  end if;
  perform public.require_permission(v_expense.business_id, 'expenses.approve');
  if v_expense.status = 'reversed' and exists (
       select 1 from public.journal_entries e
       where e.id = v_expense.reversal_entry_id
         and e.idempotency_key = 'expense:reverse:' || p_idempotency_key) then
    return v_expense.id;
  end if;
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'Give a reason for the reversal' using errcode = '22023';
  end if;
  if v_expense.status <> 'approved' then
    raise exception 'Only approved expenses can be reversed' using errcode = '22023';
  end if;
  select account_code into v_code from public.expense_categories where id = v_expense.category_id;
  v_entry := public.post_journal(
    v_expense.business_id, public.business_today(v_expense.business_id),
    'Reversal of expense ' || v_expense.expense_no || ': ' || btrim(p_reason),
    'expense', v_expense.id,
    public.journal_lines_by_code(v_expense.business_id, jsonb_build_array(
      jsonb_build_object('code', v_code, 'amount', -v_expense.amount),
      jsonb_build_object('code', public.expense_paid_from_code(v_expense.paid_from),
                         'amount', v_expense.amount))),
    'expense:reverse:' || p_idempotency_key,
    v_expense.journal_entry_id);
  perform public.link_reversal(v_expense.journal_entry_id, v_entry);
  update public.expenses
  set status = 'reversed', reversed_by = auth.uid(), reversal_entry_id = v_entry,
      reversal_reason = btrim(p_reason)
  where id = p_expense_id;
  return p_expense_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------
alter table public.product_categories enable row level security;
alter table public.products           enable row level security;
alter table public.sales              enable row level security;
alter table public.sale_items         enable row level security;
alter table public.payments           enable row level security;
alter table public.refunds            enable row level security;
alter table public.refund_items       enable row level security;
alter table public.expense_categories enable row level security;
alter table public.expenses           enable row level security;

-- Menu: every member reads it (the POS needs it); products.manage edits.
create policy product_categories_select on public.product_categories for select to authenticated
  using (public.is_member(business_id));
create policy product_categories_insert on public.product_categories for insert to authenticated
  with check (public.has_permission(business_id, 'products.manage'));
create policy product_categories_update on public.product_categories for update to authenticated
  using (public.has_permission(business_id, 'products.manage'))
  with check (public.has_permission(business_id, 'products.manage'));
create policy products_select on public.products for select to authenticated
  using (public.is_member(business_id));
create policy products_insert on public.products for insert to authenticated
  with check (public.has_permission(business_id, 'products.manage'));
create policy products_update on public.products for update to authenticated
  using (public.has_permission(business_id, 'products.manage'))
  with check (public.has_permission(business_id, 'products.manage'));
-- No delete policy: delete_product() decides between delete and archive.

-- Sales: sales.view_all sees every sale; a cashier sees their own.
-- Nobody writes directly; complete_sale, void_sale and refund_sale do.
create or replace function public.can_see_sale(p_business_id uuid, p_cashier_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.has_permission(p_business_id, 'sales.view_all')
      or (p_cashier_id = auth.uid() and public.has_permission(p_business_id, 'sales.create'));
$$;

create policy sales_select on public.sales for select to authenticated
  using (public.can_see_sale(business_id, cashier_id));
create policy sale_items_select on public.sale_items for select to authenticated
  using (exists (select 1 from public.sales s
                 where s.id = sale_id and public.can_see_sale(s.business_id, s.cashier_id)));
create policy payments_select on public.payments for select to authenticated
  using (exists (select 1 from public.sales s
                 where s.id = sale_id and public.can_see_sale(s.business_id, s.cashier_id)));
create policy refunds_select on public.refunds for select to authenticated
  using (exists (select 1 from public.sales s
                 where s.id = sale_id and public.can_see_sale(s.business_id, s.cashier_id)));
create policy refund_items_select on public.refund_items for select to authenticated
  using (exists (select 1 from public.refunds r join public.sales s on s.id = r.sale_id
                 where r.id = refund_id and public.can_see_sale(s.business_id, s.cashier_id)));

-- Expenses: whoever records or approves expenses reads them; writes go
-- through the functions above.
create policy expense_categories_select on public.expense_categories for select to authenticated
  using (public.has_permission(business_id, 'expenses.create')
      or public.has_permission(business_id, 'expenses.approve'));
create policy expenses_select on public.expenses for select to authenticated
  using (public.has_permission(business_id, 'expenses.create')
      or public.has_permission(business_id, 'expenses.approve'));

-- ---------------------------------------------------------------------------
-- Audit trail
-- ---------------------------------------------------------------------------
create trigger audit_product_categories after insert or update or delete on public.product_categories for each row execute function public.audit_row();
create trigger audit_products           after insert or update or delete on public.products           for each row execute function public.audit_row();
create trigger audit_sales              after insert or update or delete on public.sales              for each row execute function public.audit_row();
create trigger audit_refunds            after insert or update or delete on public.refunds            for each row execute function public.audit_row();
create trigger audit_expenses           after insert or update or delete on public.expenses           for each row execute function public.audit_row();
