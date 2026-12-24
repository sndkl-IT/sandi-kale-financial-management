alter view public.order_size_summary set (security_invoker = true);
revoke all on table public.order_size_summary from anon, public;
grant select on table public.order_size_summary to authenticated;
