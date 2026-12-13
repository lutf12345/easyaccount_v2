-- eazyAccounting Phase 3: ingredients, stock movements, recipes and stock costing.
-- docs/superpowers/specs/2026-12-13-phase-3-design.md
--
-- Mirrors lib/features/inventory/application/inventory_service.dart and the
-- stock parts of SalesService. Stock is valued at weighted average cost,
-- kept as quantity and value (whole sen) per ingredient, so the Inventory
-- accounts always equal the sum of ingredient values.
--
-- Sales deduct their recipes through a trigger on sale_items, which
-- complete_sale inserts before it posts the sale entry; the sale entry
-- picks up the cost of goods sold from those movements. A void puts the
-- stock back through a trigger on sales. refund_sale is replaced to add
-- restocking of sealed items to the refund entry.
--
-- NOT YET RUN against a database: the Supabase project is set up last.
-- test/features/phase3_sql_sync_test.dart keeps the account codes and
-- movement types here in step with the Dart code.

-- ---------------------------------------------------------------------------
-- Accounts
-- ---------------------------------------------------------------------------

-- Inventory account → cost of goods sold account.
-- Same as InventoryAccount in lib/features/inventory/domain/inventory.dart.
create or replace function public.inventory_cogs_code(p_inventory_code text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_inventory_code
    when '1300' then '5000'
    when '1310' then '5010'
    when '1320' then '5020'
  end;
$$;

-- Other sides of stock movements. Same as StockAccounts in inventory.dart.
create or replace function public.stock_contra_code(p_kind text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_kind
    when 'opening' then '3900'
    when 'waste' then '5100'
    when 'shrinkage' then '5110'
  end;
$$;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------
alter table public.product_categories
  add column restock_on_refund boolean not null default false;

create table public.ingredients (
  id                      uuid primary key default gen_random_uuid(),
  business_id             uuid not null references public.businesses (id) on delete cascade,
  name                    text not null check (length(btrim(name)) between 1 and 80),
  base_unit               text not null check (base_unit in ('g', 'ml', 'pcs')),
  purchase_unit_name      text check (length(btrim(purchase_unit_name)) > 0),
  purchase_unit_factor    numeric(14, 3) check (purchase_unit_factor > 0),
  inventory_account_code  text not null
                            check (public.inventory_cogs_code(inventory_account_code) is not null),
  min_stock               numeric(14, 3) not null default 0 check (min_stock >= 0),
  reorder_qty             numeric(14, 3) not null default 0 check (reorder_qty >= 0),
  tracks_expiry           boolean not null default false,
  -- Maintained only by the stock functions below.
  qty_on_hand             numeric(14, 3) not null default 0,
  stock_value             numeric(14, 2) not null default 0,
  last_average            numeric(18, 6) not null default 0,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  check ((purchase_unit_name is null) = (purchase_unit_factor is null))
);
create unique index ingredients_name_idx on public.ingredients (business_id, lower(name));
create trigger ingredients_updated_at before update on public.ingredients
  for each row execute function public.set_updated_at();

-- Unit and account are fixed once created: changing them would change the
-- meaning of past quantities or move value between accounts unposted.
create or replace function public.ingredients_fixed_columns()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.base_unit <> old.base_unit or new.inventory_account_code <> old.inventory_account_code
     or new.business_id <> old.business_id then
    raise exception 'An ingredient''s unit and account cannot change' using errcode = '42501';
  end if;
  return new;
end;
$$;
create trigger ingredients_fixed before update on public.ingredients
  for each row execute function public.ingredients_fixed_columns();

-- Stock received with an expiry date. For expiry warnings only; cost
-- stays weighted average.
create table public.stock_batches (
  id             uuid primary key default gen_random_uuid(),
  business_id    uuid not null references public.businesses (id) on delete cascade,
  ingredient_id  uuid not null references public.ingredients (id) on delete cascade,
  received       numeric(14, 3) not null check (received > 0),
  remaining      numeric(14, 3) not null check (remaining between 0 and received),
  expiry_date    date not null,
  received_on    date not null,
  created_at     timestamptz not null default now()
);
create index stock_batches_idx on public.stock_batches (ingredient_id, expiry_date) where remaining > 0;

create table public.inventory_movements (
  id                uuid primary key default gen_random_uuid(),
  business_id       uuid not null references public.businesses (id) on delete cascade,
  ingredient_id     uuid not null references public.ingredients (id),
  type              text not null check (type in (
                      'opening', 'stock_in', 'sale', 'void_return', 'refund_return', 'count', 'waste')),
  quantity          numeric(14, 3) not null check (quantity <> 0),  -- signed, base unit
  cost              numeric(14, 2) not null,                        -- signed change in stock value
  variance          numeric(14, 2) not null default 0,  -- shortfall settled to COGS (see stock_put_in)
  movement_date     date not null,
  source_id         uuid,           -- the sale for sale, void and refund movements
  sale_line_no      int,
  journal_entry_id  uuid references public.journal_entries (id),
  reason            text not null default '',
  operation_key     text not null,  -- the idempotency key of the operation
  created_by        uuid references auth.users (id) default auth.uid(),
  created_at        timestamptz not null default now(),
  check ((type in ('opening', 'stock_in', 'void_return', 'refund_return')) = (quantity > 0)
         or type = 'count'),
  check (type not in ('sale', 'void_return', 'refund_return')
         or (source_id is not null and sale_line_no is not null))
);
create index inventory_movements_ingredient_idx
  on public.inventory_movements (business_id, ingredient_id, created_at desc);
create index inventory_movements_source_idx on public.inventory_movements (business_id, source_id);
create index inventory_movements_key_idx on public.inventory_movements (business_id, operation_key);
-- One movement per key for the single-ingredient operations.
create unique index inventory_movements_once_idx on public.inventory_movements (business_id, operation_key)
  where type in ('opening', 'stock_in', 'count', 'waste');

-- Keys of counts that matched the books and so recorded no movement, so a
-- retry after a sale does not post a phantom adjustment.
create table public.stock_operation_keys (
  business_id    uuid not null references public.businesses (id) on delete cascade,
  operation_key  text not null,
  created_at     timestamptz not null default now(),
  primary key (business_id, operation_key)
);
alter table public.stock_operation_keys enable row level security;

create or replace function public.inventory_rows_are_append_only()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'Stock movements and recipes cannot be changed; record a new one'
    using errcode = '42501';
end;
$$;
create trigger inventory_movements_append_only before update or delete on public.inventory_movements
  for each row execute function public.inventory_rows_are_append_only();

-- Recipes are versioned: saving a change adds a version; sale lines keep
-- the version they used.
create table public.product_recipes (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  product_id   uuid not null references public.products (id) on delete cascade,
  version      int not null check (version > 0),
  created_by   uuid references auth.users (id) default auth.uid(),
  created_at   timestamptz not null default now(),
  unique (product_id, version)
);

create table public.recipe_items (
  id             uuid primary key default gen_random_uuid(),
  business_id    uuid not null references public.businesses (id) on delete cascade,
  recipe_id      uuid not null references public.product_recipes (id) on delete cascade,
  ingredient_id  uuid not null references public.ingredients (id),
  quantity       numeric(14, 3) not null check (quantity > 0),
  waste_percent  numeric(5, 2) check (waste_percent between 0 and 100),
  unique (recipe_id, ingredient_id)
);
create trigger product_recipes_append_only before update on public.product_recipes
  for each row execute function public.inventory_rows_are_append_only();
create trigger recipe_items_append_only before update or delete on public.recipe_items
  for each row execute function public.inventory_rows_are_append_only();

alter table public.sale_items
  add column cost numeric(12, 2),
  add column recipe_version int,
  -- From the category when sold, so later changes do not alter refunds.
  add column restock_on_refund boolean not null default false;
alter table public.sales
  add column stock_shortages text[] not null default '{}';
alter table public.refunds
  add column restocked_cost numeric(12, 2) not null default 0 check (restocked_cost >= 0);

-- ---------------------------------------------------------------------------
-- Stock costing (same rules as StockLevel in lib/features/inventory/domain/stock.dart)
-- ---------------------------------------------------------------------------

-- Quantity used per product sold: quantity plus waste, to 3 decimals.
create or replace function public.recipe_quantity_used(p_quantity numeric, p_waste_percent numeric)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select case when p_waste_percent is null then p_quantity
              else trunc(p_quantity * (100 + p_waste_percent) / 100, 3) end;
$$;

-- Average cost per base unit now (6 decimals).
create or replace function public.ingredient_average(p_ingredient public.ingredients)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select case when p_ingredient.qty_on_hand > 0
              then trunc(p_ingredient.stock_value / p_ingredient.qty_on_hand, 6)
              else p_ingredient.last_average end;
$$;

-- Adds p_qty that cost p_cost and returns the cost variance (same as
-- StockLevel.receive). When stock was below zero, the units sold short
-- were costed at the last average; they are settled at the incoming unit
-- cost: what is left on hand is valued at that cost and the difference
-- (positive: they cost more than recorded) goes to cost of goods sold. So
-- value never has the opposite sign to quantity.
create or replace function public.stock_put_in(p_ingredient_id uuid, p_qty numeric, p_cost numeric)
returns numeric
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.ingredients;
  v_q numeric;
  v_value numeric;
begin
  if p_qty <= 0 or p_cost < 0 then
    raise exception 'Stock in must be a positive quantity at zero or more cost' using errcode = '22023';
  end if;
  select * into v from public.ingredients where id = p_ingredient_id for update;
  v_q := v.qty_on_hand + p_qty;
  v_value := case when v.qty_on_hand >= 0 then v.stock_value + p_cost
                  when v_q = 0 then 0
                  else round(v_q * p_cost / p_qty, 2) end;
  update public.ingredients i
  set qty_on_hand = v_q,
      stock_value = v_value,
      last_average = case when v_q > 0 then trunc(v_value / v_q, 6) else i.last_average end
  where i.id = p_ingredient_id;
  return v.stock_value + p_cost - v_value;
end;
$$;

-- Posts a settlement variance from stock_put_in: Dr Cost of Goods Sold,
-- Cr Inventory (or the reverse when negative). For returns, whose entry
-- was posted before the stock came back.
create or replace function public.post_stock_variance(
  p_business_id uuid, p_inventory_code text, p_variance numeric, p_source_type text,
  p_source_id uuid, p_description text, p_key text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(p_variance, 0) = 0 then return; end if;
  perform public.post_journal(
    p_business_id, public.business_today(p_business_id), p_description, p_source_type, p_source_id,
    public.journal_lines_by_code(p_business_id, jsonb_build_array(
      jsonb_build_object('code', public.inventory_cogs_code(p_inventory_code), 'amount', p_variance),
      jsonb_build_object('code', p_inventory_code, 'amount', -p_variance))),
    p_key);
end;
$$;
revoke execute on function public.post_stock_variance(uuid, text, numeric, text, uuid, text, text)
  from public, anon, authenticated;
revoke execute on function public.stock_put_in(uuid, numeric, numeric) from public, anon, authenticated;

-- Takes p_qty out and returns its cost: all the remaining value when it
-- empties the stock, the rounded share otherwise, the last average when
-- stock is already zero or below. Uses up batches soonest expiry first.
create or replace function public.stock_take_out(p_ingredient_id uuid, p_qty numeric)
returns numeric
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.ingredients;
  v_cost numeric;
  v_left numeric := p_qty;
  v_batch record;
  v_take numeric;
begin
  if p_qty <= 0 then
    raise exception 'Stock out must be a positive quantity' using errcode = '22023';
  end if;
  select * into v from public.ingredients where id = p_ingredient_id for update;
  if p_qty = v.qty_on_hand then
    v_cost := v.stock_value;
  elsif v.qty_on_hand > 0 then
    v_cost := round(p_qty * v.stock_value / v.qty_on_hand, 2);
  else
    v_cost := round(p_qty * v.last_average, 2);
  end if;
  update public.ingredients i
  set qty_on_hand = i.qty_on_hand - p_qty,
      stock_value = i.stock_value - v_cost,
      last_average = case when i.qty_on_hand - p_qty > 0
                          then trunc((i.stock_value - v_cost) / (i.qty_on_hand - p_qty), 6)
                          else i.last_average end
  where i.id = p_ingredient_id;

  for v_batch in
    select b.id, b.remaining from public.stock_batches b
    where b.ingredient_id = p_ingredient_id and b.remaining > 0
    order by b.expiry_date, b.created_at
    for update
  loop
    exit when v_left <= 0;
    v_take := least(v_batch.remaining, v_left);
    update public.stock_batches set remaining = remaining - v_take where id = v_batch.id;
    v_left := v_left - v_take;
  end loop;
  return v_cost;
end;
$$;
revoke execute on function public.stock_take_out(uuid, numeric) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Ingredients and stock RPCs
-- ---------------------------------------------------------------------------

create or replace function public.require_stock_quantity(p_qty numeric)
returns void
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_qty is null or p_qty <= 0 or p_qty <> round(p_qty, 3) then
    raise exception 'Enter a quantity above zero, with up to 3 decimals' using errcode = '22023';
  end if;
end;
$$;

create or replace function public.save_ingredient(
  p_business_id           uuid,
  p_id                    uuid,
  p_name                  text,
  p_base_unit             text,
  p_purchase_unit_name    text,
  p_purchase_unit_factor  numeric,
  p_account_code          text,
  p_min_stock             numeric,
  p_reorder_qty           numeric,
  p_tracks_expiry         boolean
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  perform public.require_permission(p_business_id, 'inventory.manage');
  if (p_purchase_unit_name is null) <> (p_purchase_unit_factor is null)
     or (p_purchase_unit_factor is not null and p_purchase_unit_factor <> round(p_purchase_unit_factor, 3)) then
    raise exception 'Give the purchase unit a name and how many base units are in one'
      using errcode = '22023';
  end if;
  if p_id is null then
    insert into public.ingredients (
      business_id, name, base_unit, purchase_unit_name, purchase_unit_factor,
      inventory_account_code, min_stock, reorder_qty, tracks_expiry)
    values (
      p_business_id, btrim(p_name), p_base_unit, nullif(btrim(p_purchase_unit_name), ''),
      p_purchase_unit_factor, p_account_code, p_min_stock, p_reorder_qty, p_tracks_expiry)
    returning id into v_id;
  else
    update public.ingredients
    set name = btrim(p_name),
        purchase_unit_name = nullif(btrim(p_purchase_unit_name), ''),
        purchase_unit_factor = p_purchase_unit_factor,
        min_stock = p_min_stock,
        reorder_qty = p_reorder_qty,
        tracks_expiry = p_tracks_expiry
    where id = p_id and business_id = p_business_id
    returning id into v_id;
    if v_id is null then
      raise exception 'Ingredient not found' using errcode = 'P0002';
    end if;
  end if;
  return v_id;
exception when unique_violation then
  raise exception 'There is already an ingredient called %', btrim(p_name) using errcode = '23505';
end;
$$;

-- Posts and records one stock movement for opening stock, stock in,
-- count and waste. p_qty is signed; p_cost is the value of stock coming
-- in (ignored for stock going out, which is costed at the average).
-- p_contra is the account on the other side.
create or replace function public.record_stock_movement(
  p_ingredient_id  uuid,
  p_type           text,
  p_qty            numeric,
  p_cost           numeric,
  p_contra         text,
  p_date           date,
  p_description    text,
  p_source_type    text,
  p_reason         text,
  p_expiry         date,
  p_key            text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.ingredients;
  v_value numeric;          -- change in stock value
  v_variance numeric := 0;  -- settlement of a shortfall, to cost of goods sold
  v_paid numeric;           -- the other side
  v_entry uuid;
  v_done uuid;
  v_id uuid := gen_random_uuid();
begin
  -- Two calls with the same key wait for each other here; the second then
  -- finds the first one's movement and moves nothing.
  select * into v from public.ingredients where id = p_ingredient_id;
  perform pg_advisory_xact_lock(hashtextextended(v.business_id::text || ':' || p_key, 0));
  select m.id into v_done from public.inventory_movements m
  where m.business_id = v.business_id and m.operation_key = p_key limit 1;
  if v_done is not null then return v_done; end if;

  select * into v from public.ingredients where id = p_ingredient_id for update;
  if p_qty > 0 then
    v_variance := public.stock_put_in(v.id, p_qty, p_cost);
    v_value := p_cost - v_variance;
    v_paid := p_cost;
    if p_expiry is not null then
      insert into public.stock_batches (business_id, ingredient_id, received, remaining, expiry_date, received_on)
      values (v.business_id, v.id, p_qty, p_qty, p_expiry, p_date);
    end if;
  else
    v_paid := public.stock_take_out(v.id, -p_qty);
    v_value := -v_paid;
    v_paid := -v_paid;
  end if;

  if v_value <> 0 or v_variance <> 0 then
    v_entry := public.post_journal(
      v.business_id, p_date, p_description, p_source_type, v_id,
      public.journal_lines_by_code(v.business_id, jsonb_build_array(
        jsonb_build_object('code', v.inventory_account_code, 'amount', v_value),
        jsonb_build_object('code', public.inventory_cogs_code(v.inventory_account_code), 'amount', v_variance),
        jsonb_build_object('code', p_contra, 'amount', -v_paid))),
      'stock:' || p_key);
  end if;

  insert into public.inventory_movements (
    id, business_id, ingredient_id, type, quantity, cost, variance, movement_date,
    journal_entry_id, reason, operation_key)
  values (
    v_id, v.business_id, v.id, p_type, p_qty, v_value, v_variance, p_date,
    v_entry, coalesce(btrim(p_reason), ''), p_key);

  -- Counts and waste worth more than RM 200 are flagged for the owner.
  if p_type in ('count', 'waste') and abs(v_value) > 200 then
    insert into public.audit_logs (business_id, action, table_name, record_id, new_data)
    values (v.business_id, 'stock.unusual_movement', 'inventory_movements', v_id::text,
            jsonb_build_object('type', p_type, 'quantity', p_qty, 'value', v_value, 'reason', p_reason));
  end if;
  return v_id;
end;
$$;
revoke execute on function public.record_stock_movement(uuid, text, numeric, numeric, text, date, text, text, text, date, text)
  from public, anon, authenticated;

-- Looks up an earlier movement for this key, or checks the caller may
-- manage this ingredient's stock. Returns the earlier movement's id.
create or replace function public.begin_stock_change(p_ingredient_id uuid, p_key text, out o_business uuid, out o_done uuid)
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.require_idempotency_key(p_key);
  select business_id into o_business from public.ingredients where id = p_ingredient_id;
  if o_business is null or not public.is_member(o_business) then
    raise exception 'Ingredient not found' using errcode = 'P0002';
  end if;
  select m.id into o_done from public.inventory_movements m
  where m.business_id = o_business and m.operation_key = p_key
  limit 1;
  if o_done is null then
    perform public.require_permission(o_business, 'inventory.manage');
  end if;
end;
$$;
revoke execute on function public.begin_stock_change(uuid, text) from public, anon, authenticated;

create or replace function public.opening_stock(
  p_ingredient_id uuid, p_quantity numeric, p_value numeric, p_date date, p_expiry date, p_idempotency_key text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business uuid;
  v_done uuid;
  v_name text;
  v_tracks boolean;
begin
  select o_business, o_done into v_business, v_done
  from public.begin_stock_change(p_ingredient_id, 'opening:' || p_idempotency_key);
  if v_done is not null then return v_done; end if;
  perform public.require_stock_quantity(p_quantity);
  if p_value is null or p_value < 0 or p_value <> round(p_value, 2) then
    raise exception 'Enter the value in RM, zero or more, in whole sen' using errcode = '22023';
  end if;
  if p_date > public.business_today(v_business) then
    raise exception 'The date cannot be in the future' using errcode = '22023';
  end if;
  select name, tracks_expiry into v_name, v_tracks from public.ingredients where id = p_ingredient_id;
  if v_tracks and p_expiry is null then
    raise exception 'Enter the expiry date for %', v_name using errcode = '22023';
  end if;
  return public.record_stock_movement(
    p_ingredient_id, 'opening', p_quantity, p_value, public.stock_contra_code('opening'),
    coalesce(p_date, public.business_today(v_business)), 'Opening stock: ' || v_name,
    'opening', '', p_expiry, 'opening:' || p_idempotency_key);
end;
$$;

-- p_cost is the total paid. With p_in_purchase_units, p_quantity is in
-- the ingredient's purchase unit. p_paid_from: cash, bank or unpaid.
create or replace function public.stock_in(
  p_ingredient_id      uuid,
  p_quantity           numeric,
  p_in_purchase_units  boolean,
  p_cost               numeric,
  p_paid_from          text,
  p_supplier           text,
  p_expiry             date,
  p_idempotency_key    text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business uuid;
  v_done uuid;
  v public.ingredients;
  v_qty numeric := p_quantity;
begin
  select o_business, o_done into v_business, v_done
  from public.begin_stock_change(p_ingredient_id, 'in:' || p_idempotency_key);
  if v_done is not null then return v_done; end if;
  select * into v from public.ingredients where id = p_ingredient_id;
  perform public.require_stock_quantity(p_quantity);
  if p_in_purchase_units then
    if v.purchase_unit_factor is null then
      raise exception '% has no purchase unit; enter %', v.name, v.base_unit using errcode = '22023';
    end if;
    v_qty := p_quantity * v.purchase_unit_factor;
    perform public.require_stock_quantity(v_qty);
  end if;
  if p_cost is null or p_cost < 0 or p_cost <> round(p_cost, 2) then
    raise exception 'Enter the cost in RM, zero or more, in whole sen' using errcode = '22023';
  end if;
  if public.expense_paid_from_code(p_paid_from) is null then
    raise exception 'Choose where it was paid from' using errcode = '22023';
  end if;
  if v.tracks_expiry and p_expiry is null then
    raise exception 'Enter the expiry date for %', v.name using errcode = '22023';
  end if;
  return public.record_stock_movement(
    v.id, 'stock_in', v_qty, p_cost, public.expense_paid_from_code(p_paid_from),
    public.business_today(v_business),
    'Stock in: ' || v.name || case when coalesce(btrim(p_supplier), '') = '' then ''
                                   else ' from ' || btrim(p_supplier) end,
    'stock_in', coalesce(btrim(p_supplier), ''), p_expiry, 'in:' || p_idempotency_key);
end;
$$;

-- Sets stock to what was counted. Returns null when the count matches.
create or replace function public.count_stock(
  p_ingredient_id uuid, p_counted numeric, p_reason text, p_idempotency_key text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business uuid;
  v_done uuid;
  v public.ingredients;
  v_diff numeric;
begin
  select o_business, o_done into v_business, v_done
  from public.begin_stock_change(p_ingredient_id, 'count:' || p_idempotency_key);
  if v_done is not null then return v_done; end if;
  if exists (select 1 from public.stock_operation_keys k
             where k.business_id = v_business and k.operation_key = 'count:' || p_idempotency_key) then
    return null;
  end if;
  if p_counted is null or p_counted < 0 or p_counted <> round(p_counted, 3) then
    raise exception 'Enter the counted quantity (zero or more, up to 3 decimals)' using errcode = '22023';
  end if;
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'Give a reason' using errcode = '22023';
  end if;
  select * into v from public.ingredients where id = p_ingredient_id for update;
  v_diff := p_counted - v.qty_on_hand;
  if v_diff = 0 then
    insert into public.stock_operation_keys (business_id, operation_key)
    values (v_business, 'count:' || p_idempotency_key) on conflict do nothing;
    return null;
  end if;
  return public.record_stock_movement(
    v.id, 'count', v_diff,
    case when v_diff > 0 then round(v_diff * public.ingredient_average(v), 2) end,
    public.stock_contra_code('shrinkage'), public.business_today(v_business),
    'Stock count: ' || v.name || ' (' || btrim(p_reason) || ')',
    'adjustment', btrim(p_reason), null, 'count:' || p_idempotency_key);
end;
$$;

create or replace function public.record_waste(
  p_ingredient_id uuid, p_quantity numeric, p_reason text, p_idempotency_key text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business uuid;
  v_done uuid;
  v_name text;
begin
  select o_business, o_done into v_business, v_done
  from public.begin_stock_change(p_ingredient_id, 'waste:' || p_idempotency_key);
  if v_done is not null then return v_done; end if;
  perform public.require_stock_quantity(p_quantity);
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'Give a reason' using errcode = '22023';
  end if;
  select name into v_name from public.ingredients where id = p_ingredient_id;
  if p_quantity > (select qty_on_hand from public.ingredients where id = p_ingredient_id) then
    raise exception 'Only % of % is on hand. Count it first if that is wrong.',
      (select qty_on_hand from public.ingredients where id = p_ingredient_id), v_name using errcode = '22023';
  end if;
  return public.record_stock_movement(
    p_ingredient_id, 'waste', -p_quantity, null, public.stock_contra_code('waste'),
    public.business_today(v_business), 'Waste: ' || v_name || ' (' || btrim(p_reason) || ')',
    'waste', btrim(p_reason), null, 'waste:' || p_idempotency_key);
end;
$$;

-- ---------------------------------------------------------------------------
-- Recipes
-- ---------------------------------------------------------------------------

-- p_lines: [{"ingredient_id": uuid, "quantity": "20", "waste_percent": "10" or null}]
create or replace function public.save_recipe(p_product_id uuid, p_lines jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business uuid;
  v_recipe uuid;
  v_version int;
begin
  select business_id into v_business from public.products where id = p_product_id;
  if v_business is null then
    raise exception 'Product not found' using errcode = 'P0002';
  end if;
  perform public.require_permission(v_business, 'products.manage');
  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) = 0 then
    raise exception 'Add at least one ingredient' using errcode = '22023';
  end if;
  if exists (select 1 from jsonb_array_elements(p_lines) x
             where not exists (select 1 from public.ingredients i
                               where i.id = (x ->> 'ingredient_id')::uuid and i.business_id = v_business)) then
    raise exception 'Choose an ingredient for every line' using errcode = '22023';
  end if;
  if exists (select 1 from jsonb_array_elements(p_lines) x
             where (x ->> 'quantity')::numeric <= 0
                or (x ->> 'quantity')::numeric <> round((x ->> 'quantity')::numeric, 3)) then
    raise exception 'Every quantity must be more than 0, with up to 3 decimals' using errcode = '22023';
  end if;
  if exists (select 1 from jsonb_array_elements(p_lines) x
             where nullif(x ->> 'waste_percent', '') is not null
               and ((x ->> 'waste_percent')::numeric not between 0 and 100
                    or (x ->> 'waste_percent')::numeric <> round((x ->> 'waste_percent')::numeric, 2))) then
    raise exception 'Waste must be 0-100%%, up to 2 decimals' using errcode = '22023';
  end if;

  perform 1 from public.products where id = p_product_id for update;
  select coalesce(max(version), 0) + 1 into v_version
  from public.product_recipes where product_id = p_product_id;
  insert into public.product_recipes (business_id, product_id, version)
  values (v_business, p_product_id, v_version)
  returning id into v_recipe;
  insert into public.recipe_items (business_id, recipe_id, ingredient_id, quantity, waste_percent)
  select v_business, v_recipe, (x ->> 'ingredient_id')::uuid, (x ->> 'quantity')::numeric,
         nullif(x ->> 'waste_percent', '')::numeric
  from jsonb_array_elements(p_lines) x;
  update public.products set track_inventory = true where id = p_product_id and not track_inventory;
  return v_recipe;
exception when unique_violation then
  raise exception 'An ingredient is in the recipe twice' using errcode = '23505';
end;
$$;

create or replace function public.active_recipe_id(p_product_id uuid)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select r.id from public.product_recipes r
  where r.product_id = p_product_id
  order by r.version desc
  limit 1;
$$;
revoke execute on function public.active_recipe_id(uuid) from public, anon, authenticated;

-- Theoretical cost of one product from its active recipe at today's
-- average costs, and food cost as a percentage of its price.
create or replace function public.recipe_cost(p_product_id uuid)
returns table (cost numeric, food_cost_percent numeric)
language sql
stable
security definer
set search_path = ''
as $$
  select round(sum(public.recipe_quantity_used(ri.quantity, ri.waste_percent)
                   * public.ingredient_average(i)), 2),
         case when p.selling_price > 0 then
           round(round(sum(public.recipe_quantity_used(ri.quantity, ri.waste_percent)
                           * public.ingredient_average(i)), 2) * 100 / p.selling_price, 1) end
  from public.products p
  join public.recipe_items ri on ri.recipe_id = public.active_recipe_id(p.id)
  join public.ingredients i on i.id = ri.ingredient_id
  where p.id = p_product_id
    and (public.has_permission(p.business_id, 'products.manage')
         or public.has_permission(p.business_id, 'inventory.manage'))
  group by p.selling_price;
$$;

-- ---------------------------------------------------------------------------
-- Sales
-- ---------------------------------------------------------------------------

-- complete_sale inserts each sale line before posting the sale; this takes
-- the line's recipe out of stock at the average cost and records the
-- cost on the line. Stock may go below zero (open question Q4: warn and
-- allow); the sale lists the ingredients that ran short.
create or replace function public.consume_sale_line()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_recipe uuid := public.active_recipe_id(new.product_id);
  v_sale public.sales;
  v_item record;
  v_qty numeric;
  v_cost numeric;
  v_total numeric := 0;
begin
  update public.sale_items si
  set restock_on_refund = coalesce((
        select c.restock_on_refund from public.products p
        join public.product_categories c on c.id = p.category_id
        where p.id = new.product_id), false)
  where si.id = new.id;
  if v_recipe is null then return null; end if;
  select * into v_sale from public.sales where id = new.sale_id;
  for v_item in
    select ri.ingredient_id, ri.quantity, ri.waste_percent, i.name
    from public.recipe_items ri join public.ingredients i on i.id = ri.ingredient_id
    where ri.recipe_id = v_recipe
    order by ri.id
  loop
    v_qty := public.recipe_quantity_used(v_item.quantity, v_item.waste_percent) * new.quantity;
    v_cost := public.stock_take_out(v_item.ingredient_id, v_qty);
    v_total := v_total + v_cost;
    insert into public.inventory_movements (
      business_id, ingredient_id, type, quantity, cost, movement_date, source_id, sale_line_no,
      operation_key)
    values (
      new.business_id, v_item.ingredient_id, 'sale', -v_qty, -v_cost, v_sale.business_date,
      new.sale_id, new.line_no, 'sale:' || v_sale.idempotency_key);
    if (select qty_on_hand from public.ingredients where id = v_item.ingredient_id) < 0 then
      update public.sales
      set stock_shortages = array_append(stock_shortages, v_item.name)
      where id = new.sale_id and not (v_item.name = any (stock_shortages));
    end if;
  end loop;
  update public.sale_items
  set cost = v_total,
      recipe_version = (select version from public.product_recipes where id = v_recipe)
  where id = new.id;
  return null;
end;
$$;
create trigger sale_items_consume_stock after insert on public.sale_items
  for each row execute function public.consume_sale_line();

-- The sale entry's posting rows, now with cost of goods sold for the stock
-- its lines took. void_sale posts these negated, so a void returns the
-- cost to the sen.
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
         || coalesce((
           select jsonb_agg(r.row)
           from (
             select jsonb_build_object('code', public.inventory_cogs_code(i.inventory_account_code),
                                       'amount', -sum(m.cost)) as row
             from public.inventory_movements m
             join public.ingredients i on i.id = m.ingredient_id
             where m.source_id = s.id and m.type = 'sale'
             group by i.inventory_account_code
             union all
             select jsonb_build_object('code', i.inventory_account_code, 'amount', sum(m.cost))
             from public.inventory_movements m
             join public.ingredients i on i.id = m.ingredient_id
             where m.source_id = s.id and m.type = 'sale'
             group by i.inventory_account_code
           ) r), '[]'::jsonb)
  from public.sales s
  where s.id = p_sale_id;
$$;
revoke execute on function public.sale_posting_rows(uuid) from public, anon, authenticated;

-- When void_sale marks a sale voided, every ingredient goes back at the
-- cost it left at. The void entry already reversed the cost of goods sold.
create or replace function public.return_voided_sale_stock()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  m record;
  v_var numeric;
begin
  create temp table if not exists void_variance (account_code text, amount numeric) on commit drop;
  delete from void_variance;
  for m in
    select sm.*, i.inventory_account_code from public.inventory_movements sm
    join public.ingredients i on i.id = sm.ingredient_id
    where sm.source_id = new.id and sm.type = 'sale'
    order by sm.created_at, sm.id
  loop
    v_var := public.stock_put_in(m.ingredient_id, -m.quantity, -m.cost);
    insert into void_variance values (m.inventory_account_code, v_var);
    insert into public.inventory_movements (
      business_id, ingredient_id, type, quantity, cost, variance, movement_date, source_id, sale_line_no,
      journal_entry_id, reason, operation_key)
    values (
      m.business_id, m.ingredient_id, 'void_return', -m.quantity, -m.cost - v_var, v_var,
      public.business_today(m.business_id), new.id, m.sale_line_no, new.void_journal_entry_id,
      'Void of ' || new.sale_no, 'void:' || new.void_idempotency_key);
  end loop;
  -- Stock that came back while below zero settles the shortfall.
  perform public.post_stock_variance(new.business_id, account_code, sum(amount), 'void', new.id,
           'Stock settlement for void of ' || new.sale_no,
           'void-settle:' || account_code || ':' || new.void_idempotency_key)
  from void_variance group by account_code having sum(amount) <> 0;
  return null;
end;
$$;
create trigger sales_return_voided_stock after update of status on public.sales
  for each row when (new.status = 'voided' and old.status <> 'voided')
  execute function public.return_voided_sale_stock();

-- Refunds (replaces the Phase 2 version). Sealed items (lines whose
-- category had restock_on_refund when sold) go back into stock at the cost they left at,
-- in the same entry as the money: Dr Inventory, Cr Cost of Goods Sold.
-- The last units of a line return whatever is left of its cost.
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
  v_restock numeric := 0;
  v_all boolean;
  v_approver uuid;
  v_refund_no text;
  v_entry uuid;
  v_rows jsonb;
  v_var numeric;
  m record;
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
    sale_item_id uuid, line_no int, quantity int, sold int, refunded_before int,
    total numeric, tax numeric, restock boolean) on commit drop;
  delete from refund_work;
  create temp table if not exists restock_work (
    ingredient_id uuid, account_code text, line_no int, quantity numeric, cost numeric) on commit drop;
  delete from restock_work;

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
    insert into refund_work values (
      v_line.id, v_line.line_no, v_req.quantity, v_line.quantity, v_line.refunded_quantity,
      v_total, v_tax, v_line.restock_on_refund);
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

  -- Stock to put back, per sale movement of the restocked lines.
  for m in
    select sm.ingredient_id, i.inventory_account_code, sm.sale_line_no,
           -sm.quantity as taken_qty, -sm.cost as taken_cost,
           w.quantity as now_qty, w.sold, w.refunded_before,
           coalesce((select sum(r.quantity) from public.inventory_movements r
                     where r.source_id = v_sale.id and r.type = 'refund_return'
                       and r.sale_line_no = sm.sale_line_no and r.ingredient_id = sm.ingredient_id), 0) as back_qty,
           coalesce((select sum(r.cost + r.variance) from public.inventory_movements r
                     where r.source_id = v_sale.id and r.type = 'refund_return'
                       and r.sale_line_no = sm.sale_line_no and r.ingredient_id = sm.ingredient_id), 0) as back_cost
    from public.inventory_movements sm
    join refund_work w on w.line_no = sm.sale_line_no and w.restock
    join public.ingredients i on i.id = sm.ingredient_id
    where sm.source_id = v_sale.id and sm.type = 'sale'
  loop
    if m.refunded_before + m.now_qty >= m.sold then
      insert into restock_work values (m.ingredient_id, m.inventory_account_code, m.sale_line_no,
        m.taken_qty - m.back_qty, m.taken_cost - m.back_cost);
    else
      insert into restock_work values (m.ingredient_id, m.inventory_account_code, m.sale_line_no,
        round(m.taken_qty * m.now_qty / m.sold, 3), round(m.taken_cost * m.now_qty / m.sold, 2));
    end if;
  end loop;
  delete from restock_work where quantity <= 0;
  select coalesce(sum(cost), 0) into v_restock from restock_work;

  v_refund_no := 'R-' || lpad(public.next_number(v_sale.business_id, 'refund')::text, 6, '0');
  v_refund_id := gen_random_uuid();
  v_rows := jsonb_build_array(
    jsonb_build_object('code', '4900', 'amount', v_before - v_tax_back),
    jsonb_build_object('code', '2200', 'amount', v_tax_back),
    jsonb_build_object('code', public.payment_account_code(v_sale.payment_method), 'amount', -v_paid),
    jsonb_build_object('code', '7200', 'amount', v_paid - v_before))
    || coalesce((
      select jsonb_agg(r.row) from (
        select jsonb_build_object('code', account_code, 'amount', sum(cost)) as row
        from restock_work group by account_code
        union all
        select jsonb_build_object('code', public.inventory_cogs_code(account_code), 'amount', -sum(cost))
        from restock_work group by account_code
      ) r), '[]'::jsonb);
  -- Nothing to post when only RM 0.00 changes hands.
  if v_before <> 0 or v_paid <> 0 or v_restock <> 0 then
    v_entry := public.post_journal(
      v_sale.business_id, public.business_today(v_sale.business_id),
      'Refund ' || v_refund_no || ' for sale ' || v_sale.sale_no || ': ' || btrim(p_reason),
      'refund', v_refund_id,
      public.journal_lines_by_code(v_sale.business_id, v_rows),
      'refund:' || p_idempotency_key);
  end if;

  insert into public.refunds (
    id, business_id, refund_no, sale_id, created_by, approved_by, reason,
    amount_before_rounding, amount_paid, journal_entry_id, idempotency_key, restocked_cost)
  values (
    v_refund_id, v_sale.business_id, v_refund_no, v_sale.id, auth.uid(), v_approver,
    btrim(p_reason), v_before, v_paid, v_entry, p_idempotency_key, v_restock);
  insert into public.refund_items (business_id, refund_id, sale_item_id, quantity, total, tax)
  select v_sale.business_id, v_refund_id, w.sale_item_id, w.quantity, w.total, w.tax
  from refund_work w;

  for m in select * from restock_work loop
    v_var := public.stock_put_in(m.ingredient_id, m.quantity, m.cost);
    if v_var <> 0 then
      perform public.post_stock_variance(v_sale.business_id, m.account_code, v_var, 'refund', v_refund_id,
        'Stock settlement for refund ' || v_refund_no,
        'refund-settle:' || m.ingredient_id || ':' || m.line_no || ':' || p_idempotency_key);
    end if;
    insert into public.inventory_movements (
      business_id, ingredient_id, type, quantity, cost, variance, movement_date, source_id, sale_line_no,
      journal_entry_id, reason, operation_key)
    values (
      v_sale.business_id, m.ingredient_id, 'refund_return', m.quantity, m.cost - v_var, v_var,
      public.business_today(v_sale.business_id), v_sale.id, m.line_no, v_entry,
      'Refund ' || v_refund_no, 'refund:' || p_idempotency_key);
  end loop;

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
-- Alerts and valuation (computed on read)
-- ---------------------------------------------------------------------------

-- Out of stock, low stock, expired and expiring within 3 days.
create or replace view public.stock_alerts
with (security_invoker = true) as
  select i.business_id, i.id as ingredient_id, i.name,
         case when i.qty_on_hand <= 0 then 'out_of_stock' else 'low_stock' end as alert_type,
         null::date as expiry_date
  from public.ingredients i
  where i.qty_on_hand <= i.min_stock
  union all
  select i.business_id, i.id, i.name,
         case when b.expiry_date < public.business_today(i.business_id) then 'expired' else 'expiring' end,
         b.expiry_date
  from public.ingredients i
  join lateral (
    select sb.expiry_date from public.stock_batches sb
    where sb.ingredient_id = i.id and sb.remaining > 0
    order by sb.expiry_date limit 1
  ) b on true
  where i.tracks_expiry and i.qty_on_hand > 0
    and b.expiry_date <= public.business_today(i.business_id) + 3;

-- Stock value per inventory account; equals the ledger balances.
create or replace view public.stock_valuation
with (security_invoker = true) as
  select business_id, inventory_account_code, sum(stock_value) as value
  from public.ingredients
  group by business_id, inventory_account_code;

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------
alter table public.ingredients          enable row level security;
alter table public.stock_batches        enable row level security;
alter table public.inventory_movements  enable row level security;
alter table public.product_recipes      enable row level security;
alter table public.recipe_items         enable row level security;

-- Stock: managers and the owner read it; every write goes through the
-- functions above. The recipe editor needs ingredient names and costs,
-- so products.manage reads ingredients too.
create policy ingredients_select on public.ingredients for select to authenticated
  using (public.has_permission(business_id, 'inventory.manage')
      or public.has_permission(business_id, 'products.manage'));
create policy stock_batches_select on public.stock_batches for select to authenticated
  using (public.has_permission(business_id, 'inventory.manage'));
create policy inventory_movements_select on public.inventory_movements for select to authenticated
  using (public.has_permission(business_id, 'inventory.manage'));
create policy product_recipes_select on public.product_recipes for select to authenticated
  using (public.has_permission(business_id, 'products.manage')
      or public.has_permission(business_id, 'inventory.manage'));
create policy recipe_items_select on public.recipe_items for select to authenticated
  using (public.has_permission(business_id, 'products.manage')
      or public.has_permission(business_id, 'inventory.manage'));

-- ---------------------------------------------------------------------------
-- Audit trail (movements are their own log)
-- ---------------------------------------------------------------------------
-- Stock columns change on every sale, so only edits a person makes are audited.
create trigger audit_ingredients after insert or delete or update of
    name, purchase_unit_name, purchase_unit_factor, min_stock, reorder_qty, tracks_expiry
  on public.ingredients for each row execute function public.audit_row();
create trigger audit_product_recipes after insert or update or delete on public.product_recipes for each row execute function public.audit_row();
