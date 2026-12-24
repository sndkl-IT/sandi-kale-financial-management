create or replace function public.record_order_material_purchase(
  p_material_id uuid,
  p_date date,
  p_quantity numeric,
  p_unit_cost numeric,
  p_notes text default null,
  p_order_id uuid default null
) returns uuid
language plpgsql
set search_path = public
as $function$
declare
  v_cash_id uuid;
  v_movement_id uuid;
begin
  if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
  if p_quantity <= 0 or p_unit_cost < 0 then raise exception 'Jumlah/harga tidak valid'; end if;
  if not exists (select 1 from public.materials where id = p_material_id) then
    raise exception 'Bahan tidak ditemukan';
  end if;
  if p_order_id is not null and not exists (
    select 1 from public.orders where id = p_order_id and status <> 'Dibatalkan'
  ) then raise exception 'Pesanan tidak ditemukan atau sudah dibatalkan'; end if;

  insert into public.cash_transactions(
    transaction_date, category, description, order_id, direction, amount, payment_method
  ) values (
    p_date, 'Pembelian bahan',
    coalesce(p_notes, 'Pembelian bahan') ||
      case when p_order_id is not null then ' · Pembelian khusus pesanan' else '' end,
    p_order_id, 'OUT', round(p_quantity * p_unit_cost, 2), 'Transfer'
  ) returning id into v_cash_id;

  insert into public.stock_movements(
    material_id, movement_date, movement_type, quantity, unit_cost,
    order_id, cash_transaction_id, notes
  ) values (
    p_material_id, p_date, 'PURCHASE', p_quantity, p_unit_cost,
    p_order_id, v_cash_id, p_notes
  ) returning id into v_movement_id;
  return v_movement_id;
end;
$function$;

grant execute on function public.record_order_material_purchase(uuid,date,numeric,numeric,text,uuid) to authenticated;

create or replace view public.order_financials
with (security_invoker = true)
as
select
  o.id, o.order_number, o.order_date, o.customer_name, o.product_name,
  o.description, o.quantity, o.sale_total, o.status, o.completed_at,
  o.notes, o.created_at, o.updated_at,
  coalesce(p.paid_total, 0::numeric)::numeric(16,2) as paid_total,
  case when o.status = 'Dibatalkan' then 0::numeric
       else greatest(o.sale_total - coalesce(p.paid_total, 0::numeric), 0::numeric)
  end::numeric(16,2) as balance_due,
  coalesce(h.cogs_total, o.hpp_total, 0::numeric)::numeric(16,2) as cogs_total,
  (o.sale_total - coalesce(h.cogs_total, o.hpp_total, 0::numeric))::numeric(16,2) as gross_profit,
  o.sale_unit_price, o.hpp_unit_cost, o.hpp_total,
  coalesce(dp.dp_received_total, 0::numeric)::numeric(16,2) as dp_received_total,
  coalesce(costs.order_cash_out_total, 0::numeric)::numeric(16,2) as order_cash_out_total,
  greatest(coalesce(dp.dp_received_total,0::numeric) - coalesce(costs.order_cash_out_total,0::numeric),0::numeric)::numeric(16,2) as unspent_dp_estimate,
  coalesce(exp.order_expenses,0::numeric)::numeric(16,2) as order_expenses,
  (o.sale_total - coalesce(h.cogs_total,o.hpp_total,0::numeric) - coalesce(exp.order_expenses,0::numeric))::numeric(16,2) as order_net_profit
from public.orders o
left join (
  select order_id,
    coalesce(sum(amount) filter (where direction='IN' and category in ('DP pelanggan','Pelunasan pelanggan','Penjualan tunai')),0::numeric)
    - coalesce(sum(amount) filter (where direction='OUT' and category='Pengembalian DP pelanggan'),0::numeric) as paid_total
  from public.cash_transactions
  where is_void=false and order_id is not null
  group by order_id
) p on p.order_id=o.id
left join (
  select order_id, coalesce(sum(amount) filter (where direction='IN' and category='DP pelanggan'),0::numeric) as dp_received_total
  from public.cash_transactions
  where is_void=false and order_id is not null
  group by order_id
) dp on dp.order_id=o.id
left join (
  select order_id, sum(quantity*unit_cost) as cogs_total
  from public.stock_movements
  where movement_type='USAGE' and order_id is not null
  group by order_id
) h on h.order_id=o.id
left join (
  select order_id, coalesce(sum(amount),0::numeric) as order_cash_out_total
  from public.cash_transactions
  where is_void=false and direction='OUT' and order_id is not null
    and category not in ('Pengembalian modal investor','Pembagian hasil investor')
  group by order_id
) costs on costs.order_id=o.id
left join (
  select order_id, coalesce(sum(amount),0::numeric) as order_expenses
  from public.cash_transactions
  where is_void=false and direction='OUT' and order_id is not null
    and category not in ('Pembelian bahan','Modal investor','Setoran modal','Pengembalian modal investor','Pembagian hasil investor','Pengembalian DP pelanggan')
  group by order_id
) exp on exp.order_id=o.id;
