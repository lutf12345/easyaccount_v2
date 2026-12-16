-- BurgerBoss M5: perpetual inventory at weighted-average cost.
-- Items (ingredients, packaging), recipes, buying stock (paid or owed),
-- paying suppliers, starting stock, waste, stock counts, and cost of sales
-- posted from recipes on every sale (returned to stock when a sale is voided).

-- ---------------------------------------------------------------------------
-- 1. Items and recipes
-- ---------------------------------------------------------------------------
create type public.stock_unit as enum ('unit', 'piece', 'pack', 'kg', 'g', 'l', 'ml');
create type public.stock_movement_kind as enum ('opening', 'purchase', 'sale', 'sale_void', 'waste', 'count');

create table public.inventory_items (
  id                   uuid primary key default gen_random_uuid(),
  company_id           uuid not null references public.companies (id) on delete cascade,
  name                 text not null check (length(btrim(name)) between 1 and 80),
  unit                 public.stock_unit not null default 'unit',
  -- Inventory - Ingredients or Inventory - Packaging (any non-cash current asset).
  inventory_account_id uuid not null,
  min_level            numeric(14, 3) not null default 0 check (min_level >= 0),
  -- Maintained by the stock RPCs only. May go negative (stock is not always
  -- recorded perfectly); a stock count puts it right.
  qty_on_hand          numeric(14, 3) not null default 0,
  avg_unit_cost        numeric(18, 4) not null default 0 check (avg_unit_cost >= 0),
  is_active            boolean not null default true,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  unique (company_id, name),
  unique (company_id, id),
  foreign key (company_id, inventory_account_id) references public.accounts (company_id, id)
);

create trigger inventory_items_set_updated_at
  before update on public.inventory_items
  for each row execute function public.set_updated_at();

create function public.inventory_items_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_api boolean := current_user in ('authenticated', 'anon');
begin
  if tg_op = 'UPDATE' and new.company_id <> old.company_id then
    raise exception 'company_id cannot change' using errcode = '42501';
  end if;
  if v_api and (
       (tg_op = 'INSERT' and (new.qty_on_hand <> 0 or new.avg_unit_cost <> 0))
       or (tg_op = 'UPDATE' and (new.qty_on_hand <> old.qty_on_hand or new.avg_unit_cost <> old.avg_unit_cost))
     ) then
    raise exception 'stock_by_movement_only' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.accounts a
    where a.id = new.inventory_account_id and a.company_id = new.company_id
      and a.subtype = 'current_asset' and not a.is_cash
  ) then
    raise exception 'inventory_account_invalid' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

create trigger inventory_items_guard
  before insert or update on public.inventory_items
  for each row execute function public.inventory_items_guard();

create table public.recipes (
  company_id uuid not null,
  product_id uuid not null,
  item_id    uuid not null,
  qty        numeric(14, 3) not null check (qty > 0),
  primary key (product_id, item_id),
  foreign key (company_id, product_id) references public.products (company_id, id) on delete cascade,
  foreign key (company_id, item_id) references public.inventory_items (company_id, id) on delete restrict
);

create table public.stock_movements (
  id               uuid primary key default gen_random_uuid(),
  company_id       uuid not null,
  item_id          uuid not null,
  kind             public.stock_movement_kind not null,
  movement_date    date not null,
  qty              numeric(14, 3) not null check (qty <> 0),
  unit_cost        numeric(18, 4) not null check (unit_cost >= 0),
  -- qty × unit_cost, rounded to sen: what moved in or out of Inventory.
  value            numeric(18, 2) not null,
  qty_after        numeric(14, 3) not null,
  source_id        uuid,
  journal_entry_id uuid references public.journal_entries (id),
  reason           text check (reason is null or length(reason) <= 300),
  created_by       uuid references auth.users (id),
  created_at       timestamptz not null default now(),
  foreign key (company_id, item_id) references public.inventory_items (company_id, id)
);

create index stock_movements_item_idx on public.stock_movements (item_id, created_at desc);
create index stock_movements_source_idx on public.stock_movements (source_id) where source_id is not null;

create table public.stock_purchases (
  id                   uuid primary key default gen_random_uuid(),
  company_id           uuid not null references public.companies (id) on delete cascade,
  purchase_date        date not null,
  supplier             text check (supplier is null or length(supplier) <= 100),
  total                numeric(18, 2) not null check (total > 0),
  -- Null: bought on credit (Trade Payables).
  paid_from_account_id uuid references public.accounts (id),
  note                 text check (note is null or length(note) <= 300),
  journal_entry_id     uuid references public.journal_entries (id),
  created_by           uuid not null references auth.users (id),
  created_at           timestamptz not null default now()
);

create table public.stock_purchase_items (
  purchase_id uuid not null references public.stock_purchases (id) on delete cascade,
  line_no     smallint not null,
  item_id     uuid not null references public.inventory_items (id),
  qty         numeric(14, 3) not null check (qty > 0),
  total_cost  numeric(18, 2) not null check (total_cost >= 0),
  primary key (purchase_id, line_no)
);

alter table public.sales add column cogs_entry_id uuid references public.journal_entries (id);
-- Cost of one unit as sold (from the recipe at average cost).
alter table public.sale_items add column unit_cost numeric(18, 4) not null default 0;

alter table public.inventory_items      enable row level security;
alter table public.recipes              enable row level security;
alter table public.stock_movements      enable row level security;
alter table public.stock_purchases      enable row level security;
alter table public.stock_purchase_items enable row level security;

create policy inventory_items_select on public.inventory_items
  for select to authenticated using (public.is_company_member(company_id));
create policy inventory_items_insert on public.inventory_items
  for insert to authenticated
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));
create policy inventory_items_update on public.inventory_items
  for update to authenticated
  using (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]))
  with check (public.has_company_role(company_id, array['owner', 'accountant']::public.member_role[]));

create policy recipes_select on public.recipes
  for select to authenticated using (public.is_company_member(company_id));
create policy stock_movements_select on public.stock_movements
  for select to authenticated using (public.is_company_member(company_id));
create policy stock_purchases_select on public.stock_purchases
  for select to authenticated using (public.is_company_member(company_id));
create policy stock_purchase_items_select on public.stock_purchase_items
  for select to authenticated
  using (exists (select 1 from public.stock_purchases p where p.id = purchase_id and public.is_company_member(p.company_id)));

-- ---------------------------------------------------------------------------
-- 2. Internal stock helpers
-- ---------------------------------------------------------------------------
create function public.stock_writer_check(p_company_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.has_company_role(p_company_id, array['owner', 'accountant']::public.member_role[]) then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
end;
$$;

-- Stock in at p_unit_cost: re-averages the cost over what is on hand
-- (negative stock counts as none). Returns the value added (rounded).
create function public.stock_in(
  p_item_id   uuid,
  p_qty       numeric,
  p_unit_cost numeric,
  p_kind      public.stock_movement_kind,
  p_date      date,
  p_source_id uuid,
  p_reason    text default null,
  -- Exact value when known (a purchase line total), else qty × cost rounded.
  p_value     numeric default null
)
returns numeric
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item  public.inventory_items;
  v_have  numeric;
  v_value numeric := coalesce(p_value, round(p_qty * p_unit_cost, 2));
begin
  select * into v_item from public.inventory_items where id = p_item_id for update;
  v_have := greatest(v_item.qty_on_hand, 0);
  update public.inventory_items
  set avg_unit_cost = case when v_have + p_qty > 0
                           then round((v_have * avg_unit_cost + p_qty * p_unit_cost) / (v_have + p_qty), 4)
                           else p_unit_cost end,
      qty_on_hand = qty_on_hand + p_qty
  where id = p_item_id;
  insert into public.stock_movements
    (company_id, item_id, kind, movement_date, qty, unit_cost, value, qty_after, source_id, reason, created_by)
  values (v_item.company_id, p_item_id, p_kind, p_date, p_qty, p_unit_cost, v_value,
          v_item.qty_on_hand + p_qty, p_source_id, p_reason, auth.uid());
  return v_value;
end;
$$;

-- Stock out at the current average cost. Returns the value taken out (rounded, positive).
create function public.stock_out(
  p_item_id   uuid,
  p_qty       numeric,
  p_kind      public.stock_movement_kind,
  p_date      date,
  p_source_id uuid,
  p_reason    text default null
)
returns numeric
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item  public.inventory_items;
  v_value numeric;
begin
  select * into v_item from public.inventory_items where id = p_item_id for update;
  v_value := round(p_qty * v_item.avg_unit_cost, 2);
  update public.inventory_items set qty_on_hand = qty_on_hand - p_qty where id = p_item_id;
  insert into public.stock_movements
    (company_id, item_id, kind, movement_date, qty, unit_cost, value, qty_after, source_id, reason, created_by)
  values (v_item.company_id, p_item_id, p_kind, p_date, -p_qty, v_item.avg_unit_cost, -v_value,
          v_item.qty_on_hand - p_qty, p_source_id, p_reason, auth.uid());
  return v_value;
end;
$$;

-- Links the movements of a source to the journal entry posted for them.
create function public.stock_link_entry(p_source_id uuid, p_entry uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.stock_movements set journal_entry_id = p_entry
  where source_id = p_source_id and journal_entry_id is null;
$$;

revoke execute on function public.stock_writer_check(uuid) from public, anon, authenticated;
revoke execute on function public.stock_in(uuid, numeric, numeric, public.stock_movement_kind, date, uuid, text, numeric) from public, anon, authenticated;
revoke execute on function public.stock_out(uuid, numeric, public.stock_movement_kind, date, uuid, text) from public, anon, authenticated;
revoke execute on function public.stock_link_entry(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. Recipes: replace a product's ingredients in one go.
-- ---------------------------------------------------------------------------
create function public.save_recipe(p_product_id uuid, p_lines jsonb)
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
  perform public.stock_writer_check(v_company);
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

-- ---------------------------------------------------------------------------
-- 4. Buying stock and paying suppliers
--   record_stock_purchase(): Dr each item's inventory account / Cr cash or
--   bank, or Cr Trade Payables when bought on credit.
--   p_items: [{"item_id", "qty", "total_cost"}]
-- ---------------------------------------------------------------------------
create function public.record_stock_purchase(
  p_company_id           uuid,
  p_date                 date,
  p_items                jsonb,
  p_paid_from_account_id uuid,
  p_supplier             text default null,
  p_note                 text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id     uuid := gen_random_uuid();
  v_total  numeric;
  v_line   record;
  v_lines  jsonb;
  v_credit uuid;
  v_entry  uuid;
begin
  perform public.stock_writer_check(p_company_id);
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'empty_purchase' using errcode = 'P0001';
  end if;
  if exists (
    select 1 from jsonb_array_elements(p_items) t (l)
    left join public.inventory_items i
      on i.id = (t.l ->> 'item_id')::uuid and i.company_id = p_company_id and i.is_active
    where i.id is null
       or coalesce((t.l ->> 'qty')::numeric, 0) <= 0
       or coalesce((t.l ->> 'total_cost')::numeric, -1) < 0
       or (t.l ->> 'total_cost')::numeric <> round((t.l ->> 'total_cost')::numeric, 2)
       or (t.l ->> 'qty')::numeric <> round((t.l ->> 'qty')::numeric, 3)
  ) then
    raise exception 'invalid_items' using errcode = 'P0001';
  end if;
  select sum((t.l ->> 'total_cost')::numeric) into v_total from jsonb_array_elements(p_items) t (l);
  if v_total <= 0 then
    raise exception 'invalid_amount' using errcode = 'P0001';
  end if;

  if p_paid_from_account_id is null then
    v_credit := public.system_account(p_company_id, 'payables');
  else
    perform public.require_cash_account(p_company_id, p_paid_from_account_id);
    v_credit := p_paid_from_account_id;
  end if;

  insert into public.stock_purchases (id, company_id, purchase_date, supplier, total, paid_from_account_id, note, created_by)
  values (v_id, p_company_id, p_date, nullif(btrim(p_supplier), ''), v_total, p_paid_from_account_id,
          nullif(btrim(p_note), ''), auth.uid());

  for v_line in
    select t.ord, (t.l ->> 'item_id')::uuid item_id, (t.l ->> 'qty')::numeric qty, (t.l ->> 'total_cost')::numeric cost
    from jsonb_array_elements(p_items) with ordinality t (l, ord)
  loop
    insert into public.stock_purchase_items (purchase_id, line_no, item_id, qty, total_cost)
    values (v_id, v_line.ord, v_line.item_id, v_line.qty, v_line.cost);
    -- Unit cost from the line total; the movement value is the line total exactly.
    perform public.stock_in(v_line.item_id, v_line.qty, v_line.cost / v_line.qty, 'purchase', p_date, v_id,
                            null, v_line.cost);
  end loop;

  select jsonb_agg(jsonb_build_object('account_id', x.acc, 'amount', x.amt))
  into v_lines
  from (
    select i.inventory_account_id acc, sum((t.l ->> 'total_cost')::numeric) amt
    from jsonb_array_elements(p_items) t (l)
    join public.inventory_items i on i.id = (t.l ->> 'item_id')::uuid
    group by 1
  ) x;
  v_lines := v_lines || jsonb_build_array(jsonb_build_object('account_id', v_credit, 'amount', -v_total));

  v_entry := public.post_system_entry(
    p_company_id, p_date,
    left('Stock bought' || coalesce(' from ' || nullif(btrim(p_supplier), ''), ''), 500),
    'stock_purchase', v_id, v_lines
  );
  update public.stock_purchases set journal_entry_id = v_entry where id = v_id;
  perform public.stock_link_entry(v_id, v_entry);
  return v_id;
end;
$$;

-- pay_supplier(): Dr Trade Payables / Cr cash or bank.
create function public.pay_supplier(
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
  perform public.stock_writer_check(p_company_id);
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

-- ---------------------------------------------------------------------------
-- 5. Starting stock, waste, stock count
-- ---------------------------------------------------------------------------
-- Stock the shop already had when it started recording an item: Dr Inventory
-- / Cr Capital (the owner brought it in). Only before the item's first movement.
create function public.set_opening_stock(p_item_id uuid, p_date date, p_qty numeric, p_unit_cost numeric)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item  public.inventory_items;
  v_value numeric;
  v_entry uuid;
begin
  select * into v_item from public.inventory_items where id = p_item_id;
  if not found then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  perform public.stock_writer_check(v_item.company_id);
  if exists (select 1 from public.stock_movements m where m.item_id = p_item_id) then
    raise exception 'item_has_movements' using errcode = 'P0001';
  end if;
  if coalesce(p_qty, 0) <= 0 or coalesce(p_unit_cost, -1) < 0 or p_qty <> round(p_qty, 3) then
    raise exception 'invalid_amount' using errcode = 'P0001';
  end if;
  v_value := public.stock_in(p_item_id, p_qty, p_unit_cost, 'opening', p_date, p_item_id, 'Starting stock');
  v_entry := public.post_system_entry(
    v_item.company_id, p_date, left('Starting stock: ' || v_item.name, 500), 'stock_adjustment', p_item_id,
    jsonb_build_array(
      jsonb_build_object('account_id', v_item.inventory_account_id, 'amount', v_value),
      jsonb_build_object('account_id', public.system_account(v_item.company_id, 'capital'), 'amount', -v_value)
    )
  );
  perform public.stock_link_entry(p_item_id, v_entry);
end;
$$;

-- Spoiled, expired or dropped: Dr Inventory Shrinkage / Cr Inventory at average cost.
create function public.record_waste(p_item_id uuid, p_date date, p_qty numeric, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item  public.inventory_items;
  v_src   uuid := gen_random_uuid();
  v_value numeric;
  v_entry uuid;
begin
  select * into v_item from public.inventory_items where id = p_item_id;
  if not found then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  perform public.stock_writer_check(v_item.company_id);
  if coalesce(p_qty, 0) <= 0 or p_qty <> round(p_qty, 3) then
    raise exception 'invalid_amount' using errcode = 'P0001';
  end if;
  if nullif(btrim(p_reason), '') is null then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  v_value := public.stock_out(p_item_id, p_qty, 'waste', p_date, v_src, btrim(p_reason));
  v_entry := public.post_system_entry(
    v_item.company_id, p_date, left('Waste: ' || v_item.name || ' (' || btrim(p_reason) || ')', 500),
    'stock_adjustment', v_src,
    jsonb_build_array(
      jsonb_build_object('account_id', public.system_account(v_item.company_id, 'shrinkage'), 'amount', v_value),
      jsonb_build_object('account_id', v_item.inventory_account_id, 'amount', -v_value)
    )
  );
  perform public.stock_link_entry(v_src, v_entry);
end;
$$;

-- Stock count: sets each counted item to what is really there. Shortfalls go
-- to Inventory Shrinkage (Dr), surpluses back out of it (Cr), at average cost.
-- p_counts: [{"item_id", "counted"}]. Returns the entry id (null if nothing changed).
create function public.record_stock_count(p_company_id uuid, p_date date, p_counts jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_src   uuid := gen_random_uuid();
  v_row   record;
  v_diff  numeric;
  v_value numeric;
  v_inv   jsonb := '{}'::jsonb;   -- account id → signed value
  v_net   numeric := 0;
  v_lines jsonb;
  v_entry uuid;
begin
  perform public.stock_writer_check(p_company_id);
  if jsonb_typeof(p_counts) is distinct from 'array' then
    raise exception 'invalid_items' using errcode = 'P0001';
  end if;
  if exists (
    select 1 from jsonb_array_elements(p_counts) t (c)
    left join public.inventory_items i on i.id = (t.c ->> 'item_id')::uuid and i.company_id = p_company_id
    where i.id is null or (t.c ->> 'counted') is null or (t.c ->> 'counted')::numeric < 0
       or (t.c ->> 'counted')::numeric <> round((t.c ->> 'counted')::numeric, 3)
  ) then
    raise exception 'invalid_items' using errcode = 'P0001';
  end if;

  for v_row in
    select i.id, i.inventory_account_id acc, (t.c ->> 'counted')::numeric counted
    from jsonb_array_elements(p_counts) t (c)
    join public.inventory_items i on i.id = (t.c ->> 'item_id')::uuid
    for update of i
  loop
    select v_row.counted - qty_on_hand into v_diff from public.inventory_items where id = v_row.id;
    continue when v_diff = 0;
    if v_diff > 0 then
      v_value := public.stock_in(v_row.id, v_diff,
                   (select avg_unit_cost from public.inventory_items where id = v_row.id),
                   'count', p_date, v_src, 'Stock count');
    else
      v_value := -public.stock_out(v_row.id, -v_diff, 'count', p_date, v_src, 'Stock count');
    end if;
    v_inv := jsonb_set(v_inv, array[v_row.acc::text], to_jsonb(coalesce((v_inv ->> v_row.acc::text)::numeric, 0) + v_value));
    v_net := v_net + v_value;
  end loop;

  select coalesce(jsonb_agg(jsonb_build_object('account_id', k, 'amount', v::numeric)), '[]'::jsonb)
  into v_lines from jsonb_each_text(v_inv) e (k, v);
  v_lines := v_lines || jsonb_build_array(
    jsonb_build_object('account_id', public.system_account(p_company_id, 'shrinkage'), 'amount', -v_net));
  v_entry := public.post_system_entry(p_company_id, p_date, 'Stock count', 'stock_adjustment', v_src, v_lines);
  if v_entry is not null then
    perform public.stock_link_entry(v_src, v_entry);
  end if;
  return v_entry;
end;
$$;

-- ---------------------------------------------------------------------------
-- 6. Sales now take ingredients out of stock and post cost of sales.
--    Same signature and payment/revenue rules as M4.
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
  if not public.has_company_role(p_company_id, array['owner', 'accountant']::public.member_role[]) then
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

-- void_sale(): also puts the ingredients back at the cost they left at, and
-- reverses the cost-of-sales entry.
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

revoke execute on function public.save_recipe(uuid, jsonb) from public, anon;
revoke execute on function public.record_stock_purchase(uuid, date, jsonb, uuid, text, text) from public, anon;
revoke execute on function public.pay_supplier(uuid, date, numeric, uuid, text) from public, anon;
revoke execute on function public.set_opening_stock(uuid, date, numeric, numeric) from public, anon;
revoke execute on function public.record_waste(uuid, date, numeric, text) from public, anon;
revoke execute on function public.record_stock_count(uuid, date, jsonb) from public, anon;
grant execute on function public.save_recipe(uuid, jsonb) to authenticated;
grant execute on function public.record_stock_purchase(uuid, date, jsonb, uuid, text, text) to authenticated;
grant execute on function public.pay_supplier(uuid, date, numeric, uuid, text) to authenticated;
grant execute on function public.set_opening_stock(uuid, date, numeric, numeric) to authenticated;
grant execute on function public.record_waste(uuid, date, numeric, text) to authenticated;
grant execute on function public.record_stock_count(uuid, date, jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- 7. Starter ingredients for the sample menu, with recipes (no stock yet).
-- ---------------------------------------------------------------------------
create function public.seed_inventory(p_company_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ing  uuid := public.system_account(p_company_id, 'inventory');
  v_pack uuid := public.system_account(p_company_id, 'inventory_packaging');
begin
  insert into public.inventory_items (company_id, name, unit, inventory_account_id, min_level)
  values (p_company_id, 'Burger bun',     'piece', v_ing,  30),
         (p_company_id, 'Beef patty',     'piece', v_ing,  20),
         (p_company_id, 'Chicken patty',  'piece', v_ing,  20),
         (p_company_id, 'Cheese slice',   'piece', v_ing,  20),
         (p_company_id, 'Frozen fries',   'kg',    v_ing,  2),
         (p_company_id, 'Burger box',     'piece', v_pack, 50),
         (p_company_id, 'Fries pack',     'piece', v_pack, 50)
  on conflict do nothing;

  insert into public.recipes (company_id, product_id, item_id, qty)
  select p_company_id, p.id, i.id, v.qty
  from (values
    ('Beef Burger',    'Burger bun', 1), ('Beef Burger',    'Beef patty', 1),    ('Beef Burger',    'Burger box', 1),
    ('Chicken Burger', 'Burger bun', 1), ('Chicken Burger', 'Chicken patty', 1), ('Chicken Burger', 'Burger box', 1),
    ('Cheese Burger',  'Burger bun', 1), ('Cheese Burger',  'Beef patty', 1),    ('Cheese Burger',  'Cheese slice', 1),
    ('Cheese Burger',  'Burger box', 1),
    ('Fries',          'Frozen fries', 0.15), ('Fries',     'Fries pack', 1)
  ) as v (product, item, qty)
  join public.products p on p.company_id = p_company_id and p.name = v.product
  join public.inventory_items i on i.company_id = p_company_id and i.name = v.item
  on conflict do nothing;
end;
$$;

revoke execute on function public.seed_inventory(uuid) from public, anon, authenticated;

select public.seed_inventory(c.id) from public.companies c;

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
  perform public.seed_inventory(v_company_id);

  return v_company_id;
end;
$$;
