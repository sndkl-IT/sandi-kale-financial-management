alter table public.app_settings
 add column if not exists profit_tax_reserve_percent numeric(5,2) not null default 10 check(profit_tax_reserve_percent between 0 and 100),
 add column if not exists profit_emergency_reserve_percent numeric(5,2) not null default 20 check(profit_emergency_reserve_percent between 0 and 100),
 add column if not exists profit_reinvestment_percent numeric(5,2) not null default 30 check(profit_reinvestment_percent between 0 and 100),
 add column if not exists profit_distribution_percent numeric(5,2) not null default 40 check(profit_distribution_percent between 0 and 100),
 add column if not exists emergency_reserve_target_months numeric(4,1) not null default 3 check(emergency_reserve_target_months between 0 and 24);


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
