-- Separate store display, blank material, in-production, and ready-to-sell stock.
alter table public.materials add column if not exists opening_bucket text not null default 'RAW' check(opening_bucket in ('DISPLAY','RAW','PRODUCTION','READY'));
alter table public.stock_movements add column if not exists stock_bucket text not null default 'RAW', add column if not exists from_bucket text, add column if not exists to_bucket text;
alter table public.stock_movements drop constraint if exists stock_movements_movement_type_check;
alter table public.stock_movements add constraint stock_movements_movement_type_check check(movement_type in ('PURCHASE','USAGE','ADJUSTMENT_IN','ADJUSTMENT_OUT','TRANSFER'));
alter table public.stock_movements drop constraint if exists stock_movements_stock_bucket_check;
alter table public.stock_movements add constraint stock_movements_stock_bucket_check check(stock_bucket in ('DISPLAY','RAW','PRODUCTION','READY'));
alter table public.stock_movements drop constraint if exists stock_movements_transfer_bucket_check;
alter table public.stock_movements add constraint stock_movements_transfer_bucket_check check((movement_type<>'TRANSFER' and from_bucket is null and to_bucket is null) or (movement_type='TRANSFER' and from_bucket in ('DISPLAY','RAW','PRODUCTION','READY') and to_bucket in ('DISPLAY','RAW','PRODUCTION','READY') and from_bucket<>to_bucket));

create or replace function public.guard_stock_movement_nonnegative() returns trigger language plpgsql set search_path=public as $$
declare v_bucket text; v_available numeric(14,3);
begin
 if new.movement_type in ('USAGE','ADJUSTMENT_OUT','TRANSFER') then
  v_bucket:=case when new.movement_type='TRANSFER' then new.from_bucket else new.stock_bucket end;
  select coalesce(case when m.opening_bucket=v_bucket then m.opening_stock else 0 end,0)+coalesce(sum(case
   when sm.movement_type in ('PURCHASE','ADJUSTMENT_IN') and sm.stock_bucket=v_bucket then sm.quantity
   when sm.movement_type in ('USAGE','ADJUSTMENT_OUT') and sm.stock_bucket=v_bucket then -sm.quantity
   when sm.movement_type='TRANSFER' and sm.from_bucket=v_bucket then -sm.quantity
   when sm.movement_type='TRANSFER' and sm.to_bucket=v_bucket then sm.quantity else 0 end),0)
  into v_available from public.materials m left join public.stock_movements sm on sm.material_id=m.id and (tg_op='INSERT' or sm.id<>new.id)
  where m.id=new.material_id group by m.id,m.opening_bucket,m.opening_stock;
  if v_available is null or v_available<new.quantity then raise exception 'Stok % tidak cukup. Tersedia: %, dibutuhkan: %',v_bucket,coalesce(v_available,0),new.quantity; end if;
 end if;
 return new;
end; $$;
drop trigger if exists trg_guard_stock_movement_nonnegative on public.stock_movements;
create trigger trg_guard_stock_movement_nonnegative before insert or update on public.stock_movements for each row execute function public.guard_stock_movement_nonnegative();

create or replace view public.material_stock with (security_invoker=true) as
select m.id,m.name,m.category,m.unit,m.minimum_stock,m.opening_stock,m.opening_unit_cost,
 (m.opening_stock+coalesce(sum(case when sm.movement_type in ('PURCHASE','ADJUSTMENT_IN') then sm.quantity when sm.movement_type in ('USAGE','ADJUSTMENT_OUT') then -sm.quantity else 0 end),0))::numeric(14,3) current_stock,
 m.opening_bucket,
 (case when m.opening_bucket='DISPLAY' then m.opening_stock else 0 end+coalesce(sum(case when sm.movement_type in ('PURCHASE','ADJUSTMENT_IN') and sm.stock_bucket='DISPLAY' then sm.quantity when sm.movement_type in ('USAGE','ADJUSTMENT_OUT') and sm.stock_bucket='DISPLAY' then -sm.quantity when sm.movement_type='TRANSFER' and sm.from_bucket='DISPLAY' then -sm.quantity when sm.movement_type='TRANSFER' and sm.to_bucket='DISPLAY' then sm.quantity else 0 end),0))::numeric(14,3) display_stock,
 (case when m.opening_bucket='RAW' then m.opening_stock else 0 end+coalesce(sum(case when sm.movement_type in ('PURCHASE','ADJUSTMENT_IN') and sm.stock_bucket='RAW' then sm.quantity when sm.movement_type in ('USAGE','ADJUSTMENT_OUT') and sm.stock_bucket='RAW' then -sm.quantity when sm.movement_type='TRANSFER' and sm.from_bucket='RAW' then -sm.quantity when sm.movement_type='TRANSFER' and sm.to_bucket='RAW' then sm.quantity else 0 end),0))::numeric(14,3) raw_stock,
 (case when m.opening_bucket='PRODUCTION' then m.opening_stock else 0 end+coalesce(sum(case when sm.movement_type in ('PURCHASE','ADJUSTMENT_IN') and sm.stock_bucket='PRODUCTION' then sm.quantity when sm.movement_type in ('USAGE','ADJUSTMENT_OUT') and sm.stock_bucket='PRODUCTION' then -sm.quantity when sm.movement_type='TRANSFER' and sm.from_bucket='PRODUCTION' then -sm.quantity when sm.movement_type='TRANSFER' and sm.to_bucket='PRODUCTION' then sm.quantity else 0 end),0))::numeric(14,3) production_stock,
 (case when m.opening_bucket='READY' then m.opening_stock else 0 end+coalesce(sum(case when sm.movement_type in ('PURCHASE','ADJUSTMENT_IN') and sm.stock_bucket='READY' then sm.quantity when sm.movement_type in ('USAGE','ADJUSTMENT_OUT') and sm.stock_bucket='READY' then -sm.quantity when sm.movement_type='TRANSFER' and sm.from_bucket='READY' then -sm.quantity when sm.movement_type='TRANSFER' and sm.to_bucket='READY' then sm.quantity else 0 end),0))::numeric(14,3) ready_stock
from public.materials m left join public.stock_movements sm on sm.material_id=m.id group by m.id;

create or replace function public.transfer_material_stock_bucket(p_material_id uuid,p_date date,p_quantity numeric,p_from_bucket text,p_to_bucket text,p_notes text default null)
returns uuid language plpgsql security invoker set search_path=public as $$
declare v_id uuid;
begin
 if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
 if p_quantity<=0 then raise exception 'Jumlah perpindahan harus lebih dari nol'; end if;
 if p_from_bucket not in ('DISPLAY','RAW','PRODUCTION','READY') or p_to_bucket not in ('DISPLAY','RAW','PRODUCTION','READY') or p_from_bucket=p_to_bucket then raise exception 'Lokasi stok asal dan tujuan tidak valid'; end if;
 insert into public.stock_movements(material_id,movement_date,movement_type,quantity,unit_cost,stock_bucket,from_bucket,to_bucket,notes)
 values(p_material_id,p_date,'TRANSFER',p_quantity,0,p_to_bucket,p_from_bucket,p_to_bucket,p_notes) returning id into v_id;
 return v_id;
end; $$;
revoke all on function public.transfer_material_stock_bucket(uuid,date,numeric,text,text,text) from public,anon;
grant execute on function public.transfer_material_stock_bucket(uuid,date,numeric,text,text,text) to authenticated;

create or replace function public.record_material_purchase_in_bucket(p_material_id uuid,p_date date,p_quantity numeric,p_unit_cost numeric,p_notes text default null,p_stock_bucket text default 'RAW')
returns uuid language plpgsql security invoker set search_path=public as $$
declare v_cash_id uuid; v_movement_id uuid;
begin
 if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
 if p_quantity<=0 or p_unit_cost<0 then raise exception 'Jumlah/harga tidak valid'; end if;
 if p_stock_bucket not in ('DISPLAY','RAW','PRODUCTION','READY') then raise exception 'Lokasi stok tidak valid'; end if;
 insert into public.cash_transactions(transaction_date,category,description,direction,amount,payment_method) values(p_date,'Pembelian bahan',coalesce(p_notes,'Pembelian persediaan'),'OUT',round(p_quantity*p_unit_cost,2),'Transfer') returning id into v_cash_id;
 insert into public.stock_movements(material_id,movement_date,movement_type,quantity,unit_cost,stock_bucket,cash_transaction_id,notes) values(p_material_id,p_date,'PURCHASE',p_quantity,p_unit_cost,p_stock_bucket,v_cash_id,p_notes) returning id into v_movement_id;
 return v_movement_id;
end; $$;
revoke all on function public.record_material_purchase_in_bucket(uuid,date,numeric,numeric,text,text) from public,anon;
grant execute on function public.record_material_purchase_in_bucket(uuid,date,numeric,numeric,text,text) to authenticated;

create or replace function public.record_order_material_purchase_in_bucket(p_material_id uuid,p_date date,p_quantity numeric,p_unit_cost numeric,p_notes text default null,p_order_id uuid default null,p_stock_bucket text default 'RAW')
returns uuid language plpgsql security invoker set search_path=public as $$
declare v_cash_id uuid; v_movement_id uuid;
begin
 if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
 if p_quantity<=0 or p_unit_cost<0 then raise exception 'Jumlah/harga tidak valid'; end if;
 if p_stock_bucket not in ('DISPLAY','RAW','PRODUCTION','READY') then raise exception 'Lokasi stok tidak valid'; end if;
 if not exists(select 1 from public.materials where id=p_material_id) then raise exception 'Bahan tidak ditemukan'; end if;
 if p_order_id is not null and not exists(select 1 from public.orders where id=p_order_id and status<>'Dibatalkan') then raise exception 'Pesanan tidak ditemukan atau sudah dibatalkan'; end if;
 insert into public.cash_transactions(transaction_date,category,description,order_id,direction,amount,payment_method) values(p_date,'Pembelian bahan',coalesce(p_notes,'Pembelian bahan')||case when p_order_id is not null then ' · Pembelian khusus pesanan' else '' end,p_order_id,'OUT',round(p_quantity*p_unit_cost,2),'Transfer') returning id into v_cash_id;
 insert into public.stock_movements(material_id,movement_date,movement_type,quantity,unit_cost,stock_bucket,order_id,cash_transaction_id,notes) values(p_material_id,p_date,'PURCHASE',p_quantity,p_unit_cost,p_stock_bucket,p_order_id,v_cash_id,p_notes) returning id into v_movement_id;
 return v_movement_id;
end; $$;
revoke all on function public.record_order_material_purchase_in_bucket(uuid,date,numeric,numeric,text,uuid,text) from public,anon;
grant execute on function public.record_order_material_purchase_in_bucket(uuid,date,numeric,numeric,text,uuid,text) to authenticated;