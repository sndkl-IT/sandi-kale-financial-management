revoke execute on function public.record_order_material_purchase(uuid,date,numeric,numeric,text,uuid) from public, anon;
grant execute on function public.record_order_material_purchase(uuid,date,numeric,numeric,text,uuid) to authenticated;

revoke execute on function public.record_order_with_sizes(date,text,text,jsonb,numeric,numeric,text,text) from public, anon;
grant execute on function public.record_order_with_sizes(date,text,text,jsonb,numeric,numeric,text,text) to authenticated;
