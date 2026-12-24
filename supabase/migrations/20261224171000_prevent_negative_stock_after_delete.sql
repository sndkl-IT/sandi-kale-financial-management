create or replace function public.guard_stock_movement_delete_nonnegative()
returns trigger language plpgsql set search_path=public as $$
declare v_bucket text; v_balance numeric(14,3);
begin
 for v_bucket in select unnest(array['DISPLAY','RAW','PRODUCTION','READY']) loop
  select coalesce(case when m.opening_bucket=v_bucket then m.opening_stock else 0 end,0)+coalesce(sum(case
   when sm.movement_type in ('PURCHASE','ADJUSTMENT_IN') and sm.stock_bucket=v_bucket then sm.quantity
   when sm.movement_type in ('USAGE','ADJUSTMENT_OUT') and sm.stock_bucket=v_bucket then -sm.quantity
   when sm.movement_type='TRANSFER' and sm.from_bucket=v_bucket then -sm.quantity
   when sm.movement_type='TRANSFER' and sm.to_bucket=v_bucket then sm.quantity else 0 end),0)
  into v_balance from public.materials m left join public.stock_movements sm on sm.material_id=m.id and sm.id<>old.id
  where m.id=old.material_id group by m.id,m.opening_bucket,m.opening_stock;
  if coalesce(v_balance,0)<0 then raise exception 'Mutasi tidak dapat dihapus karena akan membuat stok % menjadi minus (%).',v_bucket,v_balance; end if;
 end loop;
 return old;
end; $$;
drop trigger if exists trg_guard_stock_movement_delete_nonnegative on public.stock_movements;
create trigger trg_guard_stock_movement_delete_nonnegative before delete on public.stock_movements for each row execute function public.guard_stock_movement_delete_nonnegative();