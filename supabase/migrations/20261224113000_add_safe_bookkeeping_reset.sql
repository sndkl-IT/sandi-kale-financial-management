create or replace function public.reset_bookkeeping(p_confirmation text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_investor integer := 0;
  v_expenses integer := 0;
  v_stock integer := 0;
  v_cash integer := 0;
  v_orders integer := 0;
  v_closings integer := 0;
begin
  if not public.is_app_admin() then raise exception 'Akses administrator diperlukan'; end if;
  if p_confirmation is distinct from 'RESET PEMBUKUAN SANDIKALE' then raise exception 'Konfirmasi reset tidak sesuai'; end if;
  delete from public.investor_transactions; get diagnostics v_investor = row_count;
  delete from public.operating_expenses; get diagnostics v_expenses = row_count;
  delete from public.stock_movements; get diagnostics v_stock = row_count;
  delete from public.cash_transactions; get diagnostics v_cash = row_count;
  delete from public.orders; get diagnostics v_orders = row_count;
  delete from public.annual_closings; get diagnostics v_closings = row_count;
  update public.investors set initial_capital = 0;
  update public.app_settings set opening_cash = 0, opening_capital = 0, updated_at = now();
  return jsonb_build_object('investor_transactions_deleted',v_investor,'operating_expenses_deleted',v_expenses,'stock_movements_deleted',v_stock,'cash_transactions_deleted',v_cash,'orders_deleted',v_orders,'annual_closings_deleted',v_closings,'message','Pembukuan berhasil direset. Data master dan akun admin tetap dipertahankan.');
end;
$$;
revoke all on function public.reset_bookkeeping(text) from public, anon;
grant execute on function public.reset_bookkeeping(text) to authenticated;
