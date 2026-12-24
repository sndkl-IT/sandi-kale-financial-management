-- Keep stock movement corrections and deletions synchronized with cash records.
create or replace function public.update_stock_movement(
  p_id uuid,
  p_material_id uuid,
  p_date date,
  p_quantity numeric,
  p_unit_cost numeric,
  p_order_id uuid,
  p_notes text
) returns jsonb
language plpgsql
set search_path = public
as $$
declare
  v_type text;
  v_cash_id uuid;
begin
  if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
  if p_quantity <= 0 or p_unit_cost < 0 then raise exception 'Jumlah/harga tidak valid'; end if;
  select movement_type, cash_transaction_id into v_type, v_cash_id
  from public.stock_movements where id = p_id for update;
  if not found then raise exception 'Mutasi stok tidak ditemukan'; end if;
  update public.stock_movements
  set material_id=p_material_id, movement_date=p_date, quantity=p_quantity,
      unit_cost=p_unit_cost, order_id=case when v_type='USAGE' then p_order_id else null end,
      notes=p_notes
  where id=p_id;
  if v_cash_id is not null then
    update public.cash_transactions
    set transaction_date=p_date, amount=p_quantity*p_unit_cost,
        description=coalesce(p_notes,'Pembelian persediaan'), updated_at=now()
    where id=v_cash_id and is_void=false;
  end if;
  return jsonb_build_object('success',true,'movement_id',p_id);
end;
$$;

create or replace function public.delete_stock_movement(p_id uuid)
returns jsonb
language plpgsql
set search_path = public
as $$
declare
  v_cash_id uuid;
begin
  if not public.is_app_admin() then raise exception 'Akses admin diperlukan'; end if;
  select cash_transaction_id into v_cash_id
  from public.stock_movements where id=p_id for update;
  if not found then raise exception 'Mutasi stok tidak ditemukan'; end if;
  delete from public.stock_movements where id=p_id;
  if v_cash_id is not null then
    update public.cash_transactions
    set is_void=true, updated_at=now()
    where id=v_cash_id and is_void=false;
  end if;
  return jsonb_build_object('success',true,'movement_id',p_id);
end;
$$;

revoke all on function public.update_stock_movement(uuid,uuid,date,numeric,numeric,uuid,text) from public, anon;
revoke all on function public.delete_stock_movement(uuid) from public, anon;
grant execute on function public.update_stock_movement(uuid,uuid,date,numeric,numeric,uuid,text) to authenticated;
grant execute on function public.delete_stock_movement(uuid) to authenticated;
