create table if not exists public.order_size_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  size_label text not null,
  quantity numeric(12,2) not null check (quantity > 0),
  sale_unit_price numeric(16,2) not null check (sale_unit_price >= 0),
  hpp_unit_cost numeric(16,2) not null default 0 check (hpp_unit_cost >= 0),
  line_total numeric(16,2) generated always as (round(quantity * sale_unit_price, 2)) stored,
  line_hpp_total numeric(16,2) generated always as (round(quantity * hpp_unit_cost, 2)) stored,
  created_at timestamptz not null default now(),
  unique(order_id,size_label)
);
alter table public.order_size_items enable row level security;
drop policy if exists "Admins manage order size items" on public.order_size_items;
create policy "Admins manage order size items" on public.order_size_items
for all to authenticated using (public.is_app_admin()) with check (public.is_app_admin());
grant select,insert,update,delete on public.order_size_items to authenticated;

create or replace function public.record_order_with_sizes(
 p_order_date date,p_customer_name text,p_product_name text,p_size_items jsonb,
 p_hpp_unit_cost numeric default 0,p_initial_payment numeric default 0,
 p_payment_method text default 'Transfer',p_description text default null
) returns uuid language plpgsql set search_path=public as $function$
declare v_order_id uuid; v_qty numeric(12,2); v_total numeric(16,2); v_hpp numeric(16,2); v_avg_price numeric(16,2); v_size_count integer;
begin
 if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
 if nullif(trim(p_customer_name),'') is null or nullif(trim(p_product_name),'') is null then raise exception 'Nama pelanggan dan produk wajib diisi'; end if;
 if jsonb_typeof(p_size_items)<>'array' or jsonb_array_length(p_size_items)=0 then raise exception 'Isi minimal satu rincian ukuran pesanan'; end if;
 if p_hpp_unit_cost<0 or p_initial_payment<0 then raise exception 'HPP atau DP tidak valid'; end if;
 select count(*),sum((x->>'quantity')::numeric),sum((x->>'quantity')::numeric*(x->>'unit_price')::numeric)
 into v_size_count,v_qty,v_total from jsonb_array_elements(p_size_items) x
 where coalesce(nullif(trim(x->>'size'),''),'')<>'' and coalesce((x->>'quantity')::numeric,0)>0 and coalesce((x->>'unit_price')::numeric,-1)>=0;
 if v_size_count=0 then raise exception 'Isi jumlah dan harga untuk minimal satu ukuran'; end if;
 if v_size_count<>(select count(*) from jsonb_array_elements(p_size_items)) then raise exception 'Rincian ukuran mengandung ukuran, jumlah, atau harga yang tidak valid'; end if;
 if exists(select 1 from (select lower(trim(x->>'size')) s from jsonb_array_elements(p_size_items) x group by 1 having count(*)>1) d) then raise exception 'Ukuran tidak boleh dicatat dua kali'; end if;
 v_total:=round(v_total,2); v_hpp:=round(v_qty*p_hpp_unit_cost,2);
 if p_initial_payment>v_total then raise exception 'DP tidak boleh melebihi total pesanan'; end if;
 v_avg_price:=case when v_qty>0 then round(v_total/v_qty,2) else 0 end;
 insert into public.orders(order_date,customer_name,product_name,description,quantity,sale_unit_price,hpp_unit_cost,hpp_total,sale_total,status)
 values(p_order_date,trim(p_customer_name),trim(p_product_name),p_description,v_qty,v_avg_price,p_hpp_unit_cost,v_hpp,v_total,
 case when p_initial_payment>=v_total and v_total>0 then 'Lunas' when p_initial_payment>0 then 'DP diterima' else 'Menunggu DP' end)
 returning id into v_order_id;
 insert into public.order_size_items(order_id,size_label,quantity,sale_unit_price,hpp_unit_cost)
 select v_order_id,trim(x->>'size'),(x->>'quantity')::numeric,(x->>'unit_price')::numeric,p_hpp_unit_cost from jsonb_array_elements(p_size_items) x;
 if p_initial_payment>0 then
  insert into public.cash_transactions(transaction_date,category,description,order_id,direction,amount,payment_method)
  values(p_order_date,case when p_initial_payment>=v_total then 'Pelunasan pelanggan' else 'DP pelanggan' end,
  coalesce(p_description,'Pembayaran pesanan')||' · '||trim(p_customer_name),v_order_id,'IN',p_initial_payment,p_payment_method);
 end if;
 return v_order_id;
end $function$;
grant execute on function public.record_order_with_sizes(date,text,text,jsonb,numeric,numeric,text,text) to authenticated;

create or replace view public.order_size_summary as
select order_id,string_agg(size_label||': '||trim(to_char(quantity,'FM999999990.##'))||' pcs',', ' order by
case upper(size_label) when 'XS' then 1 when 'S' then 2 when 'M' then 3 when 'L' then 4 when 'XL' then 5 when 'XXL' then 6 when 'XXXL' then 7 else 99 end,size_label) as size_breakdown
from public.order_size_items group by order_id;
