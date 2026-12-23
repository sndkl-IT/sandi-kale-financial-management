-- SANDIKALE unified finance input and automatic order pricing.
alter table public.orders
  add column if not exists sale_unit_price numeric(16,2) not null default 0 check (sale_unit_price >= 0),
  add column if not exists hpp_unit_cost numeric(16,2) not null default 0 check (hpp_unit_cost >= 0),
  add column if not exists hpp_total numeric(16,2) not null default 0 check (hpp_total >= 0);

create or replace view public.order_financials with (security_invoker=true) as
select
 o.id,o.order_number,o.order_date,o.customer_name,o.product_name,o.description,o.quantity,o.sale_total,o.status,o.completed_at,o.notes,o.created_at,o.updated_at,
 coalesce(p.paid_total,0)::numeric(16,2) paid_total,
 case when o.status='Dibatalkan' then 0 else greatest(o.sale_total-coalesce(p.paid_total,0),0) end::numeric(16,2) balance_due,
 coalesce(h.cogs_total,o.hpp_total,0)::numeric(16,2) cogs_total,
 (o.sale_total-coalesce(h.cogs_total,o.hpp_total,0))::numeric(16,2) gross_profit,
 o.sale_unit_price,o.hpp_unit_cost,o.hpp_total
from public.orders o
left join (
 select order_id,
 coalesce(sum(amount) filter(where direction='IN' and category in ('DP pelanggan','Pelunasan pelanggan','Penjualan tunai')),0)
 - coalesce(sum(amount) filter(where direction='OUT' and category='Pengembalian DP pelanggan'),0) paid_total
 from public.cash_transactions where is_void=false and order_id is not null group by order_id
) p on p.order_id=o.id
left join (
 select order_id,sum(quantity*unit_cost) cogs_total
 from public.stock_movements where movement_type='USAGE' and order_id is not null group by order_id
) h on h.order_id=o.id;

create or replace function public.record_unified_order(
 p_order_date date, p_customer_name text, p_product_name text, p_quantity numeric,
 p_sale_unit_price numeric, p_hpp_unit_cost numeric default 0,
 p_initial_payment numeric default 0, p_payment_method text default 'Transfer', p_description text default null
) returns uuid language plpgsql security invoker set search_path=public as $$
declare v_order_id uuid; v_sale_total numeric(16,2); v_hpp_total numeric(16,2);
begin
 if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
 if nullif(trim(p_customer_name),'') is null or nullif(trim(p_product_name),'') is null then raise exception 'Nama pelanggan dan produk wajib diisi'; end if;
 if p_quantity<=0 or p_sale_unit_price<0 or p_hpp_unit_cost<0 or p_initial_payment<0 then raise exception 'Jumlah atau harga tidak valid'; end if;
 v_sale_total:=round(p_quantity*p_sale_unit_price,2);
 v_hpp_total:=round(p_quantity*p_hpp_unit_cost,2);
 if p_initial_payment>v_sale_total then raise exception 'Pembayaran awal tidak boleh melebihi total pesanan'; end if;
 insert into public.orders(order_date,customer_name,product_name,description,quantity,sale_unit_price,hpp_unit_cost,hpp_total,sale_total,status)
 values(p_order_date,trim(p_customer_name),trim(p_product_name),p_description,p_quantity,p_sale_unit_price,p_hpp_unit_cost,v_hpp_total,v_sale_total,
 case when p_initial_payment>=v_sale_total and v_sale_total>0 then 'Lunas' when p_initial_payment>0 then 'DP diterima' else 'Menunggu DP' end)
 returning id into v_order_id;
 if p_initial_payment>0 then
  insert into public.cash_transactions(transaction_date,category,description,order_id,direction,amount,payment_method)
  values(p_order_date,case when p_initial_payment>=v_sale_total then 'Pelunasan pelanggan' else 'DP pelanggan' end,
   coalesce(p_description,'Pembayaran pesanan')||' · '||trim(p_customer_name),v_order_id,'IN',p_initial_payment,p_payment_method);
 end if;
 return v_order_id;
end $$;
revoke all on function public.record_unified_order(date,text,text,numeric,numeric,numeric,numeric,text,text) from public;
grant execute on function public.record_unified_order(date,text,text,numeric,numeric,numeric,numeric,text,text) to authenticated;
