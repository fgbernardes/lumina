-- 0009: endurecer funções SECURITY DEFINER (consultor de segurança do Supabase)
-- 1) search_path fixo nas 3 funções que não o tinham
-- 2) anon deixa de poder executar qualquer função SECURITY DEFINER via /rest/v1/rpc
-- 3) funções de trigger deixam de ser executáveis por authenticated (não são RPC)
-- Idempotente: ALTER/REVOKE/GRANT podem ser reaplicados.

alter function public.admin_visibility() set search_path = public;
alter function public.ensure_admin_left() set search_path = public;
alter function public.protect_task_points() set search_path = public;

-- Triggers: ninguém as chama diretamente
revoke all on function public.admin_visibility() from public, anon, authenticated;
revoke all on function public.cleanup_rules_on_leave() from public, anon, authenticated;
revoke all on function public.clear_zone_responsible() from public, anon, authenticated;
revoke all on function public.ensure_admin_left() from public, anon, authenticated;
revoke all on function public.handle_new_space() from public, anon, authenticated;
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.protect_task_assignment() from public, anon, authenticated;
revoke all on function public.protect_task_points() from public, anon, authenticated;
revoke all on function public.reset_verification() from public, anon, authenticated;
revoke all on function public.shopping_bought() from public, anon, authenticated;
revoke all on function public.shopping_bought_sync() from public, anon, authenticated;
revoke all on function public.sync_supply_to_shopping() from public, anon, authenticated;
revoke all on function public.validate_task() from public, anon, authenticated;
revoke all on function public.validate_task_rule() from public, anon, authenticated;
revoke all on function public.validate_zone() from public, anon, authenticated;

-- RPCs da API: só utilizadores com sessão
do $$
declare f text;
begin
  foreach f in array array[
    'public.accept_invite(text)',
    'public.adjust_points(uuid,uuid,integer,text)',
    'public.apply_floorplan_template(uuid,uuid)',
    'public.can_see(uuid,text)',
    'public.create_expense(uuid,text,bigint,uuid,split_method,jsonb,date,uuid,uuid)',
    'public.create_space(text,space_kind)',
    'public.is_admin(uuid)',
    'public.is_member(uuid)',
    'public.luma_approve(uuid)',
    'public.luma_propose(uuid,date,date)',
    'public.luma_reject(uuid)',
    'public.my_balance(uuid)',
    'public.my_dashboard(uuid)',
    'public.set_my_ranking(uuid,boolean)',
    'public.space_dashboard(uuid)',
    'public.verify_task(uuid)'
  ] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
