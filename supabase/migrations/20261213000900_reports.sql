-- eazyAccounting Phase 6: reports and the books health checks. Read-only.
-- Mirrors buildReport and checkBooks (lib/features/reports/domain).
-- The financial statements, trial balance, general ledger and the ageing
-- summaries already exist in migrations 000200, 000700 and 000800.
--
-- Sales count on their business date and refunds on the day they were paid,
-- as in the ledger. Voided sales are left out.

create or replace function public.require_operational_reports(p_business_id uuid)
returns void language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_permission(p_business_id, 'reports.operational');
end;
$$;
revoke execute on function public.require_operational_reports(uuid) from public, anon, authenticated;

-- One row per sale and per refund, refunds negative. Internal.
create or replace function public.sales_report_rows(p_business_id uuid, p_from date, p_to date)
returns table (sale_id uuid, at_local timestamp, cashier_id uuid, payment_method text, orders int, items bigint,
               gross numeric, discount numeric, refund numeric, tax numeric, taken numeric)
language sql stable security definer set search_path = '' as $$
  select s.id, s.created_at at time zone b.timezone, s.cashier_id, s.payment_method, 1,
         i.items, i.revenue, s.discount, 0::numeric, s.tax, s.total
  from public.sales s
  join public.businesses b on b.id = s.business_id
  cross join lateral (select sum(x.quantity) as items, sum(x.revenue) as revenue
                      from public.sale_items x where x.sale_id = s.id) i
  where s.business_id = p_business_id and s.status <> 'voided' and s.business_date between p_from and p_to
  union all
  select s.id, r.created_at at time zone b.timezone, s.cashier_id, s.payment_method, 0,
         -i.items, 0, 0, r.amount_before_rounding - i.tax, -i.tax, -r.amount_paid
  from public.refunds r
  join public.sales s on s.id = r.sale_id
  join public.businesses b on b.id = s.business_id
  cross join lateral (select sum(x.quantity) as items, sum(x.tax) as tax
                      from public.refund_items x where x.refund_id = r.id) i
  where r.business_id = p_business_id and (r.created_at at time zone b.timezone)::date between p_from and p_to;
$$;
revoke execute on function public.sales_report_rows(uuid, date, date) from public, anon, authenticated;

-- p_group_by: day, week (from Monday), month, hour, payment or cashier.
create or replace function public.sales_report(p_business_id uuid, p_from date, p_to date, p_group_by text)
returns table (group_key text, orders bigint, items numeric, gross numeric, discounts numeric, refunds numeric,
               net_sales numeric, sst numeric, rounding numeric, money_taken numeric)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_operational_reports(p_business_id);
  if p_group_by not in ('day', 'week', 'month', 'hour', 'payment', 'cashier') then
    raise exception 'Unknown grouping %', p_group_by using errcode = '22023';
  end if;
  return query
  with g as (
    select case p_group_by
             when 'day' then to_char(r.at_local, 'YYYY-MM-DD')
             when 'week' then to_char(date_trunc('week', r.at_local), 'YYYY-MM-DD')
             when 'month' then to_char(r.at_local, 'YYYY-MM')
             when 'hour' then to_char(r.at_local, 'HH24":00"')
             when 'payment' then r.payment_method
             else coalesce(p.full_name, r.cashier_id::text) end as k,
           case when p_group_by = 'cashier' then r.cashier_id end as cashier,
           r.*
    from public.sales_report_rows(p_business_id, p_from, p_to) r
    left join public.profiles p on p.id = r.cashier_id
  )
  select g.k, sum(g.orders)::bigint, sum(g.items)::numeric, sum(g.gross), sum(g.discount), sum(g.refund),
         sum(g.gross - g.discount - g.refund), sum(g.tax),
         sum(g.taken - (g.gross - g.discount - g.refund) - g.tax), sum(g.taken)
  from g
  group by g.k, g.cashier
  order by g.k;
end;
$$;

-- Ingredient cost is what left stock for the sales, less what refunds put
-- back; null for products sold without a recipe.
create or replace function public.product_performance(p_business_id uuid, p_from date, p_to date)
returns table (product_id uuid, product text, sold numeric, net_sales numeric, ingredient_cost numeric)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_operational_reports(p_business_id);
  return query
  with parts as (
    select i.product_id, i.product_name, i.quantity::numeric as q, i.total - i.tax as net, null::numeric as cost
    from public.sale_items i join public.sales s on s.id = i.sale_id
    where s.business_id = p_business_id and s.status <> 'voided' and s.business_date between p_from and p_to
    union all
    select i.product_id, i.product_name, -ri.quantity, -(ri.total - ri.tax), null
    from public.refund_items ri
    join public.refunds r on r.id = ri.refund_id
    join public.sale_items i on i.id = ri.sale_item_id
    join public.businesses b on b.id = r.business_id
    where r.business_id = p_business_id and (r.created_at at time zone b.timezone)::date between p_from and p_to
    union all
    select i.product_id, i.product_name, 0, 0, -m.cost
    from public.inventory_movements m
    join public.sales s on s.id = m.source_id and s.status <> 'voided'
    join public.sale_items i on i.sale_id = s.id and i.line_no = m.sale_line_no
    where m.business_id = p_business_id and m.type in ('sale', 'refund_return')
      and m.movement_date between p_from and p_to
  )
  select x.product_id, max(x.product_name), sum(x.q), sum(x.net), sum(x.cost)
  from parts x
  group by x.product_id
  order by sum(x.net) desc, max(x.product_name);
end;
$$;

-- Approved expenses. p_group_by: category or supplier.
create or replace function public.expense_report(p_business_id uuid, p_from date, p_to date, p_group_by text)
returns table (group_key text, expenses bigint, amount numeric)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_operational_reports(p_business_id);
  if p_group_by not in ('category', 'supplier') then
    raise exception 'Unknown grouping %', p_group_by using errcode = '22023';
  end if;
  return query
  select case when p_group_by = 'category' then c.name
              else coalesce(nullif(e.supplier_name, ''), 'No supplier') end,
         count(*), sum(e.amount)
  from public.expenses e join public.expense_categories c on c.id = e.category_id
  where e.business_id = p_business_id and e.status = 'approved' and e.expense_date between p_from and p_to
  group by 1
  order by 3 desc, 1;
end;
$$;

create or replace function public.expense_list_report(p_business_id uuid, p_from date, p_to date)
returns table (expense_date date, expense_no text, name text, category text, supplier text, paid_from text,
               status text, amount numeric)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_operational_reports(p_business_id);
  return query
  select e.expense_date, e.expense_no, e.name, c.name, e.supplier_name, e.paid_from, e.status, e.amount
  from public.expenses e join public.expense_categories c on c.id = e.category_id
  where e.business_id = p_business_id and e.expense_date between p_from and p_to
  order by e.expense_date, e.expense_no;
end;
$$;

-- Stock at the end of p_as_of, added up from the movements.
create or replace function public.inventory_valuation(p_business_id uuid, p_as_of date)
returns table (account_code text, ingredient_id uuid, ingredient text, quantity numeric, unit text, value numeric,
               min_stock numeric)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_operational_reports(p_business_id);
  return query
  select i.inventory_account_code, i.id, i.name, coalesce(sum(m.quantity), 0), i.base_unit,
         coalesce(sum(m.cost), 0), i.min_stock
  from public.ingredients i
  left join public.inventory_movements m on m.ingredient_id = i.id and m.movement_date <= p_as_of
  where i.business_id = p_business_id
  group by i.id
  order by i.inventory_account_code, i.name;
end;
$$;

create or replace function public.stock_movement_report(p_business_id uuid, p_from date, p_to date)
returns table (ingredient text, movement_date date, type text, quantity numeric, unit text, value numeric, reason text)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_operational_reports(p_business_id);
  return query
  select i.name, m.movement_date, m.type, m.quantity, i.base_unit, m.cost, m.reason
  from public.inventory_movements m join public.ingredients i on i.id = m.ingredient_id
  where m.business_id = p_business_id and m.movement_date between p_from and p_to
  order by i.name, m.movement_date, m.created_at;
end;
$$;

-- Invoices and what was paid on them up to p_as_of. age_days counts from
-- the invoice date for suppliers and days_late from the due date for
-- customers, as in the ageing columns on screen.
create or replace function public.supplier_invoice_report(p_business_id uuid, p_as_of date)
returns table (supplier text, reference text, invoice_date date, due_date date, amount numeric, paid numeric,
               owed numeric, age_days int)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_operational_reports(p_business_id);
  return query
  select s.name, i.reference, i.invoice_date, i.due_date, i.amount, p.paid, i.amount - p.paid,
         p_as_of - i.invoice_date
  from public.supplier_invoices i
  join public.suppliers s on s.id = i.supplier_id
  cross join lateral (select coalesce(sum(x.amount), 0) as paid from public.supplier_payments x
                      where x.invoice_id = i.id and x.payment_date <= p_as_of) p
  where i.business_id = p_business_id and i.invoice_date <= p_as_of
  order by s.name, i.invoice_date;
end;
$$;

create or replace function public.customer_invoice_report(p_business_id uuid, p_as_of date)
returns table (customer text, invoice_no bigint, invoice_date date, due_date date, amount numeric, received numeric,
               owed numeric, days_late int)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_operational_reports(p_business_id);
  return query
  select c.name, i.invoice_no, i.invoice_date, i.due_date, i.total, p.paid, i.total - p.paid,
         greatest(p_as_of - i.due_date, 0)
  from public.customer_invoices i
  join public.customers c on c.id = i.customer_id
  cross join lateral (select coalesce(sum(x.amount), 0) as paid from public.customer_receipts x
                      where x.invoice_id = i.id and x.receipt_date <= p_as_of) p
  where i.business_id = p_business_id and i.invoice_date <= p_as_of
  order by c.name, i.invoice_no;
end;
$$;

-- p_kind: supplier or customer.
create or replace function public.payment_report(p_business_id uuid, p_from date, p_to date, p_kind text)
returns table (payment_date date, party text, invoice text, account text, amount numeric)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_operational_reports(p_business_id);
  return query
  select x.d, x.who, x.inv, x.acc, x.amt from (
    select p.payment_date as d, s.name as who, i.reference as inv, p.paid_from as acc, p.amount as amt
    from public.supplier_payments p
    join public.supplier_invoices i on i.id = p.invoice_id
    join public.suppliers s on s.id = i.supplier_id
    where p_kind = 'supplier' and p.business_id = p_business_id
    union all
    select r.receipt_date, c.name, 'INV-' || i.invoice_no, r.paid_to, r.amount
    from public.customer_receipts r
    join public.customer_invoices i on i.id = r.invoice_id
    join public.customers c on c.id = i.customer_id
    where p_kind = 'customer' and r.business_id = p_business_id
  ) x
  where x.d between p_from and p_to
  order by x.d;
end;
$$;

create or replace function public.general_journal(p_business_id uuid, p_from date, p_to date)
returns table (entry_date date, entry_no bigint, description text, line_no int, folio text, account text,
               debit numeric, credit numeric)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_financial_view(p_business_id);
  return query
  select e.entry_date, e.entry_no, e.description, l.line_no, a.code, a.name, l.debit, l.credit
  from public.journal_entries e
  join public.journal_entry_lines l on l.entry_id = e.id
  join public.accounts a on a.id = l.account_id
  where e.business_id = p_business_id and e.status = 'posted' and e.entry_date between p_from and p_to
  order by e.entry_date, e.entry_no, l.line_no;
end;
$$;

-- Each check compares two figures. manual_entries is what manual journals
-- and opening balances put on a control account: they have no supplier,
-- customer or stock record. A check passes when
-- ledger - records - manual_entries = 0.
create or replace function public.books_health(p_business_id uuid)
returns table (check_name text, ledger numeric, records numeric, manual_entries numeric, passed boolean)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_financial_view(p_business_id);
  return query
  with lines as (
    select a.code, a.type::text as type, l.debit - l.credit as net, e.source_type,
           coalesce(o.source_type, e.source_type) as origin,
           coalesce(o.source_id, e.source_id) as origin_id
    from public.journal_entry_lines l
    join public.journal_entries e on e.id = l.entry_id
    left join public.journal_entries o on o.id = e.reverses_entry_id
    join public.accounts a on a.id = l.account_id
    where e.business_id = p_business_id and e.status = 'posted'
  ),
  by_code as (
    select x.code,
           sum(x.net) as net,
           coalesce(sum(x.net) filter (where x.origin = 'manual'
             or (x.origin = 'opening' and x.origin_id is null)), 0) as manual
    from lines x group by x.code
  ),
  stock_on_credit as (
    select coalesce(-sum(x.net), 0) as amount from lines x where x.code = '2000' and x.source_type = 'stock_in'
  ),
  orders as (
    select coalesce(sum(l.received_cost), 0) as received
    from public.purchase_order_lines l join public.purchase_orders o on o.id = l.purchase_order_id
    where o.business_id = p_business_id
  ),
  matched as (
    select coalesce(sum(o.invoiced), 0) as invoiced from public.purchase_orders o where o.business_id = p_business_id
  ),
  checks as (
    select 1 as n, 'Debits equal credits' as name,
           coalesce(sum(b.net) filter (where b.net > 0), 0) as l,
           coalesce(-sum(b.net) filter (where b.net < 0), 0) as r, 0::numeric as m
    from by_code b
    union all
    select 2, 'The balance sheet balances',
           coalesce(sum(x.net) filter (where x.type = 'asset'), 0),
           coalesce(-sum(x.net) filter (where x.type <> 'asset'), 0), 0
    from lines x
    union all
    select 3, 'Inventory agrees with stock records',
           coalesce((select sum(b.net) from by_code b where b.code in ('1300', '1310', '1320')), 0),
           coalesce((select sum(i.stock_value) from public.ingredients i where i.business_id = p_business_id), 0),
           coalesce((select sum(b.manual) from by_code b where b.code in ('1300', '1310', '1320')), 0)
    union all
    -- Unpaid invoices + goods not invoiced + stock bought on credit without
    -- an order + unpaid expenses.
    select 4, 'Accounts payable agrees with what you owe suppliers',
           coalesce((select -b.net from by_code b where b.code = '2000'), 0),
           coalesce((select sum(i.amount - i.paid) from public.supplier_invoices i
                     where i.business_id = p_business_id), 0)
             + (orders.received - matched.invoiced) + (stock_on_credit.amount - orders.received)
             + coalesce((select sum(e.amount) from public.expenses e
                         where e.business_id = p_business_id and e.status = 'approved' and e.paid_from = 'unpaid'), 0),
           coalesce((select -b.manual from by_code b where b.code = '2000'), 0)
    from orders, matched, stock_on_credit
    union all
    select 5, 'Accounts receivable agrees with what customers owe',
           coalesce((select b.net from by_code b where b.code = '1200'), 0),
           coalesce((select sum(i.total - i.received) from public.customer_invoices i
                     where i.business_id = p_business_id), 0),
           coalesce((select b.manual from by_code b where b.code = '1200'), 0)
  )
  select c.name, c.l, c.r, c.m, c.l - c.r - c.m = 0 from checks c order by c.n;
end;
$$;
