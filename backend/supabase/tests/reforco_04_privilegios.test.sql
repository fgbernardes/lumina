-- Reforço pré-1.0, parte 4: privilégios e funções, vistos como um todo.
-- As listas são fechadas de propósito. Uma migração nova que crie uma função
-- tem de a acrescentar aqui, à vista de quem revê: as regras do projeto
-- proíbem EXECUTE a public e anon, e pedem search_path fixo.
begin;
create extension if not exists pgtap with schema extensions;
select plan(15);

create temp view funcoes as
  select p.oid, p.oid::regprocedure::text as nome, p.prosecdef as definer,
         p.prorettype = 'trigger'::regtype as de_trigger,
         coalesce(p.proconfig, '{}') as config
    from pg_proc p where p.pronamespace = 'public'::regnamespace;
create temp view tabelas as
  select c.oid, c.relname::text as nome, c.relkind, c.relrowsecurity,
         coalesce(c.reloptions, '{}') as opcoes
    from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p', 'v', 'm');

-- =========================================================================
-- 1. EXECUTE
-- =========================================================================
select is((select string_agg(nome, ', ' order by nome) from funcoes
            where has_function_privilege('public', oid, 'execute')),
  null, 'nenhuma função é executável por public');
select is((select string_agg(nome, ', ' order by nome) from funcoes
            where has_function_privilege('anon', oid, 'execute')),
  null, 'nenhuma função é executável por anon');
select is((select string_agg(nome, ', ' order by nome) from funcoes
            where de_trigger and has_function_privilege('authenticated', oid, 'execute')),
  null, 'nenhuma função de trigger é executável por authenticated');
select set_eq(
  $$ select nome from funcoes where has_function_privilege('authenticated', oid, 'execute') $$,
  array[
    'accept_edition_invite(text)', 'accept_invite(text)', 'accept_maintenance(uuid,uuid,timestamp with time zone)', 'create_edition_invite(uuid,text,text)',
    'has_edition_access()', 'luma_propose_fair(uuid,date,date)', 'luma_reassign_item(uuid,uuid)', 'luma_workload(uuid)', 'normal_name(text)',
    'refresh_maintenance(uuid)', 'skip_maintenance(uuid,date)', 'suggest_shopping(uuid)', 'adjust_points(uuid,uuid,integer,text)', 'apply_floorplan_template(uuid,uuid)',
    'belongs_or_belonged(uuid,uuid)', 'can_see(uuid,text)', 'choose_space_goal(uuid,text)',
    'create_expense(uuid,text,bigint,uuid,split_method,jsonb,date,uuid,uuid)',
    'create_expense_once(uuid,uuid,text,bigint,uuid,split_method,jsonb,date,uuid,uuid)',
    'create_settlement_once(uuid,uuid,uuid,uuid,bigint)',
    'create_space(text,space_kind)', 'delete_my_account()', 'export_my_data()',
    'interact_with_animal(uuid,text)', 'invite_space_name(text)', 'is_admin(uuid)', 'is_member(uuid)', 'luma_approve(uuid)', 'luma_propose(uuid,date,date)', 'luma_reject(uuid)', 'move_animal(uuid,uuid)',
    'my_admin_space_ids()', 'my_balance(uuid)', 'my_dashboard(uuid)', 'my_profile()', 'my_space_ids()', 'my_visible_space_ids(text)', 'pause_space_goal(uuid,text)', 'replace_task_rule_members(uuid,uuid[])',
    'save_zone_decoration(uuid,text,text,jsonb,timestamp with time zone)', 'set_my_ranking(uuid,boolean)',
    'set_task_status(uuid,task_status,timestamp with time zone)', 'settlement_people(uuid)', 'space_dashboard(uuid)',
    'transfer_ownership(uuid,uuid)', 'verify_task(uuid)',
    'verify_task_if_current(uuid,timestamp with time zone)'],
  'authenticated executa só as funções da app e as que o RLS usa');

-- =========================================================================
-- 2. SECURITY DEFINER e search_path
-- =========================================================================
select is((select string_agg(nome, ', ' order by nome) from funcoes
            where not config @> array['search_path=public, pg_temp']),
  null, 'todas as funções têm search_path=public, pg_temp fixo, definer ou não');
select set_eq(
  $$ select nome from funcoes where definer and de_trigger $$,
  array[
    'drop_stale_maintenance_proposal()', 'maintenance_on_task_verified()', 'remove_edition_invites_on_delete()',
    'cleanup_rules_on_leave()', 'clear_zone_responsible()', 'expire_invites_on_admin_leave()',
    'goal_on_item_bought()', 'goal_on_plant_watered()', 'goal_on_task_verified()',
    'handle_new_space()', 'handle_new_user()', 'handle_user_deleted()', 'remove_children_on_delete()', 'reset_verification()',
    'shopping_bought()', 'shopping_bought_sync()', 'sync_supply_to_shopping()',
    'validate_floorplan()', 'validate_task()', 'validate_task_rule()', 'validate_zone()'],
  'só os triggers que precisam de ver para lá do RLS são SECURITY DEFINER');
select set_eq(
  $$ select nome from funcoes where not definer and de_trigger $$,
  array[
    'check_premium_avatar()', 'check_premium_decor()', 'stamp_maintenance_item()',
    'admin_visibility()', 'care_for_plant()', 'check_grid_holds_zones()', 'check_reward_unlocked()', 'check_text_limits()',
    'check_zone_in_grid()', 'ensure_admin_left()', 'guard_owner()', 'guard_shopping()',
    'guard_task_insert()', 'guard_task_supply_update()', 'guard_task_supply_verified()',
    'guard_task_update()', 'guard_verified_task()', 'limit_animal_avatars()', 'limit_child_profiles()', 'protect_task_assignment()', 'protect_task_points()',
    'stamp_child_task()', 'start_zone_plant()', 'validate_space_animal()', 'validate_decor_colors()', 'validate_zone_decor()', 'validate_zone_plant()', 'validate_zone_style()'],
  'as guardas correm com o papel de quem escreve, que é o que elas verificam');
select set_eq(
  $$ select nome from funcoes where not definer and not de_trigger $$,
  array['has_edition_access()', 'normal_name(text)', 'suggest_shopping(uuid)', 'create_settlement_once(uuid,uuid,uuid,uuid,bigint)', 'replace_task_rule_members(uuid,uuid[])',
    'save_zone_decoration(uuid,text,text,jsonb,timestamp with time zone)',
    'set_task_status(uuid,task_status,timestamp with time zone)'],
  'todas as RPCs são SECURITY DEFINER, menos as que o RLS já protege');

-- =========================================================================
-- 3. RLS e vistas
-- =========================================================================
select is((select string_agg(nome, ', ' order by nome) from tabelas
            where relkind in ('r', 'p') and not relrowsecurity),
  null, 'todas as tabelas têm RLS ligado');
select is((select string_agg(t.nome, ', ' order by t.nome) from tabelas t
            where t.relkind in ('r', 'p')
              and not exists (select 1 from pg_policy p where p.polrelid = t.oid)),
  null, 'todas as tabelas têm pelo menos uma política');
select set_eq($$ select nome from tabelas where relkind in ('v', 'm') $$,
  array['expense_balances', 'points_balance'], 'só existem as duas vistas conhecidas');
select is((select string_agg(nome, ', ' order by nome) from tabelas
            where relkind in ('v', 'm')
              and not opcoes && array['security_invoker=true', 'security_invoker=on']),
  null, 'as vistas leem com o papel de quem pergunta (security_invoker)');

-- =========================================================================
-- 4. Tabelas: anon a zeros e nada de TRUNCATE
-- =========================================================================
select is((select string_agg(nome || ' ' || privilegio, ', ' order by nome, privilegio)
             from tabelas, unnest(array['select', 'insert', 'update', 'delete', 'truncate']) privilegio
            where has_table_privilege('anon', oid, privilegio)
               or (privilegio in ('select', 'insert', 'update') and has_any_column_privilege('anon', oid, privilegio))),
  null, 'anon não lê nem escreve em nenhuma tabela ou vista');
select is((select string_agg(nome, ', ' order by nome) from tabelas
            where relkind in ('r', 'p') and has_table_privilege('authenticated', oid, 'truncate')),
  null, 'authenticated não esvazia tabelas com TRUNCATE');
select is((select string_agg(nome || ' ' || privilegio, ', ' order by nome, privilegio)
             from tabelas, unnest(array['insert', 'update', 'delete']) privilegio
            where relkind in ('v', 'm') and has_table_privilege('authenticated', oid, privilegio)),
  null, 'authenticated não escreve nas vistas');

select * from finish();
rollback;
