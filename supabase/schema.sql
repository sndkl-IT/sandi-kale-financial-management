-- SANDIKALE FINANCIAL MANAGEMENT v0.2
-- Jalankan hanya pada project Supabase BARU / database kosong.
create extension if not exists pgcrypto;

create sequence if not exists public.order_number_seq start 1;
create sequence if not exists public.cash_number_seq start 1;

create table if not exists public.app_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.app_admins enable row level security;

create or replace function public.is_app_admin() returns boolean
language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.app_admins where user_id=auth.uid()) $$;
revoke all on function public.is_app_admin() from public;
grant execute on function public.is_app_admin() to authenticated;

create table if not exists public.app_settings (
  id uuid primary key default gen_random_uuid(), business_name text not null default 'SANDIKALE',
  active_year int not null default 2027 check(active_year between 2000 and 2200), currency_code text not null default 'IDR',
  opening_cash numeric(16,2) not null default 0 check(opening_cash>=0), opening_capital numeric(16,2) not null default 0 check(opening_capital>=0),
  profit_tax_reserve_percent numeric(5,2) not null default 10 check(profit_tax_reserve_percent between 0 and 100),
  profit_emergency_reserve_percent numeric(5,2) not null default 20 check(profit_emergency_reserve_percent between 0 and 100),
  profit_reinvestment_percent numeric(5,2) not null default 30 check(profit_reinvestment_percent between 0 and 100),
  profit_distribution_percent numeric(5,2) not null default 40 check(profit_distribution_percent between 0 and 100),
  emergency_reserve_target_months numeric(4,1) not null default 3 check(emergency_reserve_target_months between 0 and 24),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
insert into public.app_settings(business_name,active_year) select 'SANDIKALE',2027 where not exists(select 1 from public.app_settings);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(), order_number text unique not null,
  order_date date not null default current_date, customer_name text not null, product_name text not null, description text,
  quantity numeric(12,2) not null default 1 check(quantity>0), sale_total numeric(16,2) not null default 0 check(sale_total>=0),
  sale_unit_price numeric(16,2) not null default 0 check(sale_unit_price>=0), hpp_unit_cost numeric(16,2) not null default 0 check(hpp_unit_cost>=0), hpp_total numeric(16,2) not null default 0 check(hpp_total>=0),
  status text not null default 'Menunggu DP' check(status in ('Menunggu DP','DP diterima','Proses','Selesai','Lunas','Dibatalkan')),
  completed_at date, notes text, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create or replace function public.assign_order_number() returns trigger language plpgsql as $$ begin
 if new.order_number is null or new.order_number='' then new.order_number := 'SDK-'||lpad(nextval('public.order_number_seq')::text,4,'0'); end if; return new; end $$;
drop trigger if exists trg_order_number on public.orders;
create trigger trg_order_number before insert on public.orders for each row execute function public.assign_order_number();

create table if not exists public.cash_transactions (
  id uuid primary key default gen_random_uuid(), transaction_number text unique not null,
  transaction_date date not null default current_date, category text not null, description text,
  order_id uuid references public.orders(id) on delete set null, direction text not null check(direction in ('IN','OUT')),
  amount numeric(16,2) not null check(amount>0), payment_method text default 'Transfer', is_void boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create or replace function public.assign_cash_number() returns trigger language plpgsql as $$ begin
 if new.transaction_number is null or new.transaction_number='' then new.transaction_number := 'KT-'||lpad(nextval('public.cash_number_seq')::text,5,'0'); end if; return new; end $$;
drop trigger if exists trg_cash_number on public.cash_transactions;
create trigger trg_cash_number before insert on public.cash_transactions for each row execute function public.assign_cash_number();

create table if not exists public.materials (
 id uuid primary key default gen_random_uuid(), name text not null unique, category text not null default 'Bahan Lain', unit text not null default 'pcs',
 minimum_stock numeric(14,3) not null default 0 check(minimum_stock>=0), opening_stock numeric(14,3) not null default 0 check(opening_stock>=0),
 opening_unit_cost numeric(16,2) not null default 0 check(opening_unit_cost>=0), created_at timestamptz not null default now()
);
create table if not exists public.stock_movements (
 id uuid primary key default gen_random_uuid(), material_id uuid not null references public.materials(id), movement_date date not null default current_date,
 movement_type text not null check(movement_type in ('PURCHASE','USAGE','ADJUSTMENT_IN','ADJUSTMENT_OUT')),
 quantity numeric(14,3) not null check(quantity>0), unit_cost numeric(16,2) not null default 0 check(unit_cost>=0),
 order_id uuid references public.orders(id) on delete set null, cash_transaction_id uuid references public.cash_transactions(id) on delete set null,
 notes text, created_at timestamptz not null default now()
);

create table if not exists public.investors (
 id uuid primary key default gen_random_uuid(), investor_name text not null, share_percent numeric(6,3) not null default 0 check(share_percent between 0 and 100),
 initial_capital numeric(16,2) not null default 0 check(initial_capital>=0), active boolean not null default true, notes text, created_at timestamptz not null default now()
);
create table if not exists public.investor_transactions (
 id uuid primary key default gen_random_uuid(), investor_id uuid not null references public.investors(id), transaction_date date not null default current_date,
 transaction_type text not null check(transaction_type in ('CAPITAL_IN','CAPITAL_RETURN','PROFIT_SHARE')), amount numeric(16,2) not null check(amount>0),
 cash_transaction_id uuid references public.cash_transactions(id) on delete set null, notes text, created_at timestamptz not null default now()
);
create table if not exists public.operating_expenses (
 id uuid primary key default gen_random_uuid(), expense_date date not null default current_date, category text not null, description text,
 amount numeric(16,2) not null check(amount>0), cash_transaction_id uuid references public.cash_transactions(id) on delete set null, created_at timestamptz not null default now()
);
create table if not exists public.annual_closings (
 id uuid primary key default gen_random_uuid(), fiscal_year int not null unique, opening_cash numeric(16,2) not null default 0,
 opening_capital numeric(16,2) not null default 0, revenue numeric(16,2) not null default 0, cogs numeric(16,2) not null default 0,
 operating_expenses numeric(16,2) not null default 0, net_profit numeric(16,2) not null default 0, closing_cash numeric(16,2) not null default 0,
 closed_at timestamptz, locked boolean not null default false, notes text, created_at timestamptz not null default now()
);


-- Foreign-key indexes for common joins and ledger lookups.
create index if not exists idx_cash_transactions_order_id on public.cash_transactions(order_id);
create index if not exists idx_investor_transactions_investor_id on public.investor_transactions(investor_id);
create index if not exists idx_investor_transactions_cash_transaction_id on public.investor_transactions(cash_transaction_id);
create index if not exists idx_operating_expenses_cash_transaction_id on public.operating_expenses(cash_transaction_id);
create index if not exists idx_stock_movements_material_id on public.stock_movements(material_id);
create index if not exists idx_stock_movements_order_id on public.stock_movements(order_id);
create index if not exists idx_stock_movements_cash_transaction_id on public.stock_movements(cash_transaction_id);

-- Atomic purchase: one RPC writes both the inventory movement and cash outflow.
create or replace function public.record_material_purchase(
 p_material_id uuid, p_date date, p_quantity numeric, p_unit_cost numeric, p_notes text default null
) returns uuid language plpgsql security invoker set search_path=public as $$
declare v_cash_id uuid; v_movement_id uuid;
begin
 if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
 if p_quantity<=0 or p_unit_cost<0 then raise exception 'Jumlah/harga tidak valid'; end if;
 insert into public.cash_transactions(transaction_date,category,description,direction,amount,payment_method)
 values(p_date,'Pembelian bahan',coalesce(p_notes,'Pembelian persediaan'),'OUT',p_quantity*p_unit_cost,'Transfer') returning id into v_cash_id;
 insert into public.stock_movements(material_id,movement_date,movement_type,quantity,unit_cost,cash_transaction_id,notes)
 values(p_material_id,p_date,'PURCHASE',p_quantity,p_unit_cost,v_cash_id,p_notes) returning id into v_movement_id;
 return v_movement_id;
end $$;
revoke all on function public.record_material_purchase(uuid,date,numeric,numeric,text) from public;
grant execute on function public.record_material_purchase(uuid,date,numeric,numeric,text) to authenticated;

-- Atomic investor onboarding and ledger entry: investor transaction is linked to cash ledger.
create or replace function public.create_investor_with_initial_capital(
 p_name text, p_share_percent numeric, p_initial_capital numeric
) returns uuid language plpgsql security invoker set search_path=public as $$
declare v_investor_id uuid; v_cash_id uuid;
begin
 if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
 if length(trim(p_name))=0 or p_share_percent<0 or p_share_percent>100 or p_initial_capital<0 then raise exception 'Data investor tidak valid'; end if;
 insert into public.investors(investor_name,share_percent,initial_capital)
 values(trim(p_name),p_share_percent,p_initial_capital) returning id into v_investor_id;
 if p_initial_capital>0 then
  insert into public.cash_transactions(transaction_date,category,description,direction,amount,payment_method)
  values(current_date,'Modal investor','Modal awal: '||trim(p_name),'IN',p_initial_capital,'Transfer') returning id into v_cash_id;
  insert into public.investor_transactions(investor_id,transaction_type,amount,cash_transaction_id,notes)
  values(v_investor_id,'CAPITAL_IN',p_initial_capital,v_cash_id,'Modal awal investor');
 end if;
 return v_investor_id;
end $$;

create or replace function public.record_investor_transaction(
 p_investor_id uuid, p_date date, p_type text, p_amount numeric, p_notes text default null
) returns uuid language plpgsql security invoker set search_path=public as $$
declare v_cash_id uuid; v_tx_id uuid; v_direction text; v_category text;
begin
 if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
 if p_amount<=0 or p_type not in ('CAPITAL_IN','CAPITAL_RETURN','PROFIT_SHARE') then raise exception 'Transaksi investor tidak valid'; end if;
 v_direction:=case when p_type='CAPITAL_IN' then 'IN' else 'OUT' end;
 v_category:=case when p_type='CAPITAL_IN' then 'Modal investor' when p_type='CAPITAL_RETURN' then 'Pengembalian modal investor' else 'Pembagian hasil investor' end;
 insert into public.cash_transactions(transaction_date,category,description,direction,amount,payment_method)
 values(p_date,v_category,coalesce(p_notes,v_category),v_direction,p_amount,'Transfer') returning id into v_cash_id;
 insert into public.investor_transactions(investor_id,transaction_date,transaction_type,amount,cash_transaction_id,notes)
 values(p_investor_id,p_date,p_type,p_amount,v_cash_id,p_notes) returning id into v_tx_id;
 return v_tx_id;
end $$;
revoke all on function public.create_investor_with_initial_capital(text,numeric,numeric) from public;
revoke all on function public.record_investor_transaction(uuid,date,text,numeric,text) from public;
grant execute on function public.create_investor_with_initial_capital(text,numeric,numeric) to authenticated;
grant execute on function public.record_investor_transaction(uuid,date,text,numeric,text) to authenticated;

create or replace view public.order_financials with (security_invoker=true) as
select o.id,o.order_number,o.order_date,o.customer_name,o.product_name,o.description,o.quantity,o.sale_total,o.status,o.completed_at,o.notes,o.created_at,o.updated_at,
 coalesce(p.paid_total,0)::numeric(16,2) paid_total,
 case when o.status='Dibatalkan' then 0 else greatest(o.sale_total-coalesce(p.paid_total,0),0) end::numeric(16,2) balance_due,
 coalesce(h.cogs_total,o.hpp_total,0)::numeric(16,2) cogs_total,
 (o.sale_total-coalesce(h.cogs_total,o.hpp_total,0))::numeric(16,2) gross_profit,
 o.sale_unit_price,o.hpp_unit_cost,o.hpp_total
from public.orders o left join (
 select order_id,
 coalesce(sum(amount) filter(where direction='IN' and category in ('DP pelanggan','Pelunasan pelanggan','Penjualan tunai')),0)
 - coalesce(sum(amount) filter(where direction='OUT' and category='Pengembalian DP pelanggan'),0) paid_total
 from public.cash_transactions where is_void=false and order_id is not null group by order_id
) p on p.order_id=o.id left join (
 select order_id,sum(quantity*unit_cost) cogs_total from public.stock_movements where movement_type='USAGE' and order_id is not null group by order_id
) h on h.order_id=o.id;


-- One-step order entry: totals are calculated from quantity × unit prices.
create or replace function public.record_unified_order(
 p_order_date date, p_customer_name text, p_product_name text, p_quantity numeric,
 p_sale_unit_price numeric, p_hpp_unit_cost numeric default 0,
 p_initial_payment numeric default 0, p_payment_method text default 'Transfer', p_description text default null
) returns uuid language plpgsql security invoker set search_path=public as $
declare v_order_id uuid; v_sale_total numeric(16,2); v_hpp_total numeric(16,2);
begin
 if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
 if nullif(trim(p_customer_name),'') is null or nullif(trim(p_product_name),'') is null then raise exception 'Nama pelanggan dan produk wajib diisi'; end if;
 if p_quantity<=0 or p_sale_unit_price<0 or p_hpp_unit_cost<0 or p_initial_payment<0 then raise exception 'Jumlah atau harga tidak valid'; end if;
 v_sale_total:=round(p_quantity*p_sale_unit_price,2); v_hpp_total:=round(p_quantity*p_hpp_unit_cost,2);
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
end $;
revoke all on function public.record_unified_order(date,text,text,numeric,numeric,numeric,numeric,text,text) from public;
grant execute on function public.record_unified_order(date,text,text,numeric,numeric,numeric,numeric,text,text) to authenticated;

create or replace view public.material_stock with (security_invoker=true) as
select m.id,m.name,m.category,m.unit,m.minimum_stock,m.opening_stock,m.opening_unit_cost,
 (m.opening_stock+coalesce(sum(case when sm.movement_type in ('PURCHASE','ADJUSTMENT_IN') then sm.quantity when sm.movement_type in ('USAGE','ADJUSTMENT_OUT') then -sm.quantity else 0 end),0))::numeric(14,3) current_stock
from public.materials m left join public.stock_movements sm on sm.material_id=m.id group by m.id;

create or replace view public.dashboard_summary with (security_invoker=true) as
with setting as (select active_year,opening_cash from public.app_settings order by created_at limit 1),
cash as (select coalesce(sum(amount) filter(where direction='IN' and not is_void),0) cash_in,
 coalesce(sum(amount) filter(where direction='OUT' and not is_void),0) cash_out,
 coalesce(sum(amount) filter(where direction='IN' and not is_void and category in ('DP pelanggan','Pelunasan pelanggan','Penjualan tunai')),0) revenue
 from public.cash_transactions,setting where extract(year from transaction_date)=setting.active_year),
ord as (select count(*) order_count,coalesce(sum(balance_due),0) receivables from public.order_financials,setting where extract(year from order_date)=setting.active_year),
exp as (select coalesce(sum(amount),0) expenses from public.cash_transactions,setting where extract(year from transaction_date)=setting.active_year and not is_void and direction='OUT' and category in ('Biaya operasional','Jasa cetak DTF','Biaya produksi','Beban lain')),
cogs as (select coalesce(sum(quantity*unit_cost),0) cogs from public.stock_movements,setting where extract(year from movement_date)=setting.active_year and movement_type='USAGE'),
stk as (select count(*) low_stock_count from public.material_stock where current_stock<=minimum_stock)
select cash.revenue,exp.expenses,cogs.cogs,(cash.revenue-exp.expenses-cogs.cogs) net_profit,
 (setting.opening_cash+cash.cash_in-cash.cash_out) cash_balance,ord.order_count,ord.receivables,stk.low_stock_count
from setting cross join cash cross join ord cross join exp cross join cogs cross join stk;

-- Admin-only RLS. Setelah akun Auth dibuat, masukkan UUID admin ke app_admins.
do $$ declare t text; begin
 foreach t in array array['app_settings','orders','cash_transactions','materials','stock_movements','investors','investor_transactions','operating_expenses','annual_closings'] loop
  execute format('alter table public.%I enable row level security',t);
  execute format('drop policy if exists "single admin access" on public.%I',t);
  execute format('create policy "single admin access" on public.%I for all to authenticated using (public.is_app_admin()) with check (public.is_app_admin())',t);
 end loop;
end $$;
grant usage on schema public to authenticated;
grant select,insert,update,delete on all tables in schema public to authenticated;
grant usage,select on all sequences in schema public to authenticated;


-- Complete annual profit summary used by the profit allocation planner.
create or replace function public.get_profit_summary(p_year integer)
returns jsonb language plpgsql security invoker set search_path=public as $$
declare v_result jsonb;
begin
 if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
 if p_year<2000 or p_year>2200 then raise exception 'Tahun tidak valid'; end if;
 with ord as (
  select count(*) order_count,coalesce(sum(sale_total),0)::numeric(16,2) revenue,coalesce(sum(cogs_total),0)::numeric(16,2) cogs
  from public.order_financials where extract(year from order_date)=p_year and status<>'Dibatalkan'
 ), exp as (
  select coalesce(sum(amount),0)::numeric(16,2) expenses from public.cash_transactions
  where extract(year from transaction_date)=p_year and not is_void and direction='OUT'
   and category not in ('Pembelian bahan','Modal investor','Setoran modal','Pengembalian modal investor','Pembagian hasil investor','Pengembalian DP pelanggan')
 ) select jsonb_build_object('year',p_year,'order_count',ord.order_count,'revenue',ord.revenue,'cogs',ord.cogs,'expenses',exp.expenses,'net_profit',ord.revenue-ord.cogs-exp.expenses) into v_result
 from ord cross join exp;
 return v_result;
end; $$;
revoke all on function public.get_profit_summary(integer) from public;
grant execute on function public.get_profit_summary(integer) to authenticated;
