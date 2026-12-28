-- 0045 (C3): testes pgTAP das regras de acesso mais rápidas. A primeira parte
-- compara cada política com a expressão que ela tinha antes, pessoa a pessoa e
-- linha a linha. A segunda mede as duas listas de tarefas da app 1.0.
begin;
create extension if not exists pgtap with schema extensions;
select plan(62);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000000045' || lpad(n::text, 2, '0'))::uuid
$$;
create function pg_temp.casa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000004500' || lpad(n::text, 2, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
grant execute on function pg_temp.pessoa(int), pg_temp.casa(int), pg_temp.sou(int) to authenticated;

-- Casa 1: 1 dona e admin, 2 sem ver nada dos outros, 3 só vê as despesas,
-- 4 só vê as tarefas, 6 já saiu. Casa 2: 4 dona e admin, 1 e 2 membros.
-- Casa 3: 5, que não conhece mais ninguém. 7 não pertence a nenhuma.
insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.pessoa(n), 'p' || n || '.45@test.pt', jsonb_build_object('display_name', 'Pessoa ' || n)
  from generate_series(1, 7) n;
insert into spaces (id, name, created_by) values
  (pg_temp.casa(1), 'Casa 1', pg_temp.pessoa(1)),
  (pg_temp.casa(2), 'Casa 2', pg_temp.pessoa(4)),
  (pg_temp.casa(3), 'Casa 3', pg_temp.pessoa(5));
insert into space_members (space_id, user_id, can_see_expenses, can_see_others_tasks) values
  (pg_temp.casa(1), pg_temp.pessoa(2), false, false),
  (pg_temp.casa(1), pg_temp.pessoa(3), true,  false),
  (pg_temp.casa(1), pg_temp.pessoa(4), false, true),
  (pg_temp.casa(1), pg_temp.pessoa(6), true,  true),
  (pg_temp.casa(2), pg_temp.pessoa(1), false, false),
  (pg_temp.casa(2), pg_temp.pessoa(2), true,  true);

-- Uma linha de cada coisa por cada membro (m) e pelo membro seguinte (o)
create temp table pares on commit drop as
  select m.space_id, m.user_id as m,
         coalesce(lead(m.user_id) over w, first_value(m.user_id) over w) as o,
         row_number() over (order by m.space_id, m.user_id)::int as i
    from space_members m where m.space_id in (pg_temp.casa(1), pg_temp.casa(2), pg_temp.casa(3))
  window w as (partition by m.space_id order by m.user_id);
insert into tasks (space_id, title, created_by, assignee_id) select space_id, 'Criada ' || i, m, o from pares;
insert into tasks (space_id, title, created_by) select space_id, 'Sem responsável ' || i, m from pares;
insert into tasks (space_id, title, created_by, assignee_id) select space_id, 'Sem autor ' || i, null, m from pares;
insert into tasks (space_id, title, status, created_by, executed_by, verified_by, verified_at)
select space_id, 'Confirmada ' || i, 'done', m, m, o, now() from pares;
insert into task_supplies (task_id, space_id, name) select id, space_id, 'Pano' from tasks where space_id in (select space_id from pares);
insert into shopping_items (space_id, name, added_by) select space_id, 'Leite ' || i, m from pares;
insert into points_events (space_id, user_id, reason, points) select space_id, m, 'manual_adjust', i from pares;
insert into expenses (id, space_id, title, amount_cents, paid_by, created_by)
select ('00000000-0000-0000-0000-0000004510' || lpad(i::text, 2, '0'))::uuid, space_id, 'Despesa ' || i, 100, m, o from pares;
insert into expenses (space_id, title, amount_cents, paid_by, created_by) select space_id, 'Só minha ' || i, 100, m, m from pares;
insert into expense_shares (expense_id, space_id, user_id, amount_cents)
select ('00000000-0000-0000-0000-0000004510' || lpad(i::text, 2, '0'))::uuid, space_id, o, 100 from pares;
insert into settlements (space_id, from_user, to_user, amount_cents, created_by)
select space_id, m, o, 100, o from pares where m <> o;
insert into space_invites (space_id, invited_by) select space_id, m from pares;
insert into avatars (owner_id, kind, recipe) select pg_temp.pessoa(n), 'pessoa', '{"type": "pessoa"}' from generate_series(1, 7) n;
insert into floorplans (id, space_id) select space_id, space_id from pares group by 1;
insert into zones (id, floorplan_id, space_id, name, x, y, width, height)
select space_id, space_id, space_id, 'Sala', 0, 0, 2, 2 from pares group by 1;
insert into zone_styles (zone_id, space_id) select space_id, space_id from pares group by 1;
insert into zone_objects (zone_id, space_id, catalog_key, x, y) select space_id, space_id, 'plant_fern', 0, 0 from pares group by 1;
insert into floorplan_templates (id, space_id, name_key, space_kind) select space_id, space_id, 'modelo45', 'house' from pares group by 1;
insert into floorplan_template_zones (template_id, name_key, kind, x, y, width, height)
select space_id, 'zona45', 'living_room', 0, 0, 2, 2 from pares group by 1;
insert into task_rules (id, space_id, title, recurrence) select space_id, space_id, 'Lixo', 'daily' from pares group by 1;
insert into task_rule_members (rule_id, user_id, position) select space_id, m, i from pares;
insert into luma_proposals (id, space_id, period_start, period_end)
select space_id, space_id, '2026-12-28', '2026-12-31' from pares group by 1;
insert into luma_proposal_items (proposal_id, rule_id, assignee_id, due_at, reason)
select space_id, space_id, m, '2026-12-28 20:00+00', 'Vez' from pares;
delete from space_members where space_id = pg_temp.casa(1) and user_id = pg_temp.pessoa(6);

-- =========================================================================
-- 1. As regras dão os mesmos resultados de antes
-- =========================================================================
-- As expressões tal como estavam na 0044 (pg_policies)
create temp table antes (tabela text, politica text, expressao text) on commit drop;
insert into antes values
  ('avatars', 'avatars_delete', $q$(owner_id = auth.uid())$q$),
  ('avatars', 'avatars_select', $q$((owner_id = auth.uid()) OR (EXISTS ( SELECT 1 FROM (space_members a JOIN space_members b USING (space_id)) WHERE ((a.user_id = auth.uid()) AND (b.user_id = avatars.owner_id)))))$q$),
  ('avatars', 'avatars_update', $q$(owner_id = auth.uid())$q$),
  ('expense_shares', 'shares_select', $q$(is_member(space_id) AND (can_see(space_id, 'expenses'::text) OR (user_id = auth.uid())))$q$),
  ('expenses', 'expenses_delete', $q$(is_member(space_id) AND (is_admin(space_id) OR ((created_by = auth.uid()) AND (paid_by = auth.uid()))))$q$),
  ('expenses', 'expenses_select', $q$(is_member(space_id) AND (can_see(space_id, 'expenses'::text) OR (paid_by = auth.uid()) OR (EXISTS ( SELECT 1 FROM expense_shares s WHERE ((s.expense_id = expenses.id) AND (s.user_id = auth.uid()))))))$q$),
  ('expenses', 'expenses_update', $q$(is_member(space_id) AND (is_admin(space_id) OR (created_by = auth.uid())))$q$),
  ('floorplan_template_zones', 'tzones_admin', $q$(EXISTS ( SELECT 1 FROM floorplan_templates t WHERE ((t.id = floorplan_template_zones.template_id) AND (t.space_id IS NOT NULL) AND is_admin(t.space_id))))$q$),
  ('floorplan_template_zones', 'tzones_select', $q$(EXISTS ( SELECT 1 FROM floorplan_templates t WHERE ((t.id = floorplan_template_zones.template_id) AND ((t.space_id IS NULL) OR is_member(t.space_id)))))$q$),
  ('floorplan_templates', 'templates_admin', $q$((space_id IS NOT NULL) AND is_admin(space_id))$q$),
  ('floorplan_templates', 'templates_select', $q$((space_id IS NULL) OR is_member(space_id))$q$),
  ('floorplans', 'floorplans_admin', $q$is_admin(space_id)$q$),
  ('floorplans', 'floorplans_select', $q$is_member(space_id)$q$),
  ('luma_proposal_items', 'pitems_admin', $q$(EXISTS ( SELECT 1 FROM luma_proposals p WHERE ((p.id = luma_proposal_items.proposal_id) AND is_admin(p.space_id))))$q$),
  ('luma_proposals', 'proposals_admin', $q$is_admin(space_id)$q$),
  ('points_events', 'points_select', $q$(is_member(space_id) AND ((user_id = auth.uid()) OR is_admin(space_id)))$q$),
  ('profiles', 'profiles_select', $q$((id = auth.uid()) OR (EXISTS ( SELECT 1 FROM (space_members a JOIN space_members b USING (space_id)) WHERE ((a.user_id = auth.uid()) AND (b.user_id = profiles.id)))))$q$),
  ('profiles', 'profiles_update', $q$(id = auth.uid())$q$),
  ('settlements', 'settlements_delete', $q$(is_member(space_id) AND is_admin(space_id))$q$),
  ('settlements', 'settlements_select', $q$(is_member(space_id) AND (can_see(space_id, 'expenses'::text) OR (from_user = auth.uid()) OR (to_user = auth.uid())))$q$),
  ('shopping_items', 'shopping_delete', $q$(is_member(space_id) AND (is_admin(space_id) OR (added_by = auth.uid())))$q$),
  ('shopping_items', 'shopping_select', $q$is_member(space_id)$q$),
  ('shopping_items', 'shopping_update', $q$is_member(space_id)$q$),
  ('space_invites', 'invites_admin', $q$is_admin(space_id)$q$),
  ('space_members', 'members_delete', $q$(is_admin(space_id) OR (user_id = auth.uid()))$q$),
  ('space_members', 'members_select', $q$is_member(space_id)$q$),
  ('space_members', 'members_update', $q$is_admin(space_id)$q$),
  ('spaces', 'spaces_select', $q$is_member(id)$q$),
  ('task_rule_members', 'rmembers_admin', $q$(EXISTS ( SELECT 1 FROM task_rules r WHERE ((r.id = task_rule_members.rule_id) AND is_admin(r.space_id))))$q$),
  ('task_rule_members', 'rmembers_select', $q$(EXISTS ( SELECT 1 FROM task_rules r WHERE ((r.id = task_rule_members.rule_id) AND is_member(r.space_id))))$q$),
  ('task_rules', 'rules_admin', $q$is_admin(space_id)$q$),
  ('task_rules', 'rules_select', $q$is_member(space_id)$q$),
  ('task_supplies', 'supplies_write', $q$(EXISTS ( SELECT 1 FROM tasks t WHERE ((t.id = task_supplies.task_id) AND (is_admin(t.space_id) OR (t.assignee_id = auth.uid()) OR (t.created_by = auth.uid())))))$q$),
  ('tasks', 'tasks_delete', $q$(is_member(space_id) AND (is_admin(space_id) OR ((created_by = auth.uid()) AND (verified_at IS NULL))))$q$),
  ('tasks', 'tasks_select', $q$(is_member(space_id) AND ((assignee_id = auth.uid()) OR (created_by = auth.uid()) OR can_see(space_id, 'others_tasks'::text)))$q$),
  ('tasks', 'tasks_update', $q$(is_member(space_id) AND (is_admin(space_id) OR (assignee_id = auth.uid()) OR (created_by = auth.uid())))$q$),
  ('zone_objects', 'zone_objects_admin', $q$is_admin(space_id)$q$),
  ('zone_objects', 'zone_objects_select', $q$is_member(space_id)$q$),
  ('zone_plants', 'zone_plants_care', $q$is_member(space_id)$q$),
  ('zone_plants', 'zone_plants_select', $q$is_member(space_id)$q$),
  ('zone_styles', 'zone_styles_admin', $q$is_admin(space_id)$q$),
  ('zone_styles', 'zone_styles_select', $q$is_member(space_id)$q$),
  ('zones', 'zones_admin', $q$is_admin(space_id)$q$),
  ('zones', 'zones_select', $q$is_member(space_id)$q$);

-- As linhas de uma tabela que uma expressão deixa passar, para a pessoa n
create function pg_temp.passam(p_tabela text, p_expressao text, n int) returns text language plpgsql as $$
declare v text;
begin
  perform set_config('request.jwt.claims', case when n is null then ''
    else json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text end, true);
  execute format('select coalesce(string_agg(ctid::text, '' '' order by ctid), '''') from public.%I where %s', p_tabela, p_expressao) into v;
  return v;
end $$;
create temp table comparacao on commit drop as
  select a.tabela, a.politica, p.n,
         pg_temp.passam(a.tabela, a.expressao, p.n) as antes,
         pg_temp.passam(a.tabela, q.qual, p.n) as agora
    from antes a
    join pg_policies q on q.schemaname = 'public' and q.tablename = a.tabela and q.policyname = a.politica
   cross join (select generate_series(1, 7) as n union all select null) p;

select ok(bool_and(antes = agora) and count(*) = 8 and count(distinct antes) > 1,
    tabela || '.' || politica || ': as mesmas linhas para as 7 pessoas e para quem não tem sessão')
  from comparacao group by tabela, politica order by tabela, politica;
select is((select string_agg(policyname, ', ' order by policyname) from pg_policies
            where schemaname = 'public' and qual is not null
              and tablename not in ('decor_catalog', 'feature_flags')  -- novas na 0046
              and tablename not in ('goal_catalog', 'space_goals', 'space_goal_steps', 'space_unlocks',
                                     'space_animals', 'child_profiles', 'child_tasks')  -- novas da 0047 à 0049
              and tablename not in ('maintenance_catalog', 'maintenance_items', 'maintenance_proposals', 'member_availability',
                                     'shopping_mutes', 'avatar_premium_items', 'person_unlocks', 'special_editions',
                                     'edition_spaces', 'edition_guests', 'edition_invites')  -- novas da 0050 à 0053
              and (tablename, policyname) not in (select tabela, politica from antes)),
  'spaces_delete, spaces_update, supplies_select', 'só ficam por comparar as três políticas que a 0045 não muda');

-- E com o papel verdadeiro: o que cada pessoa lê é o que a expressão antiga deixava
create function pg_temp.le(p_tabela text, n int) returns text language plpgsql as $$
declare v text;
begin
  perform pg_temp.sou(n);
  execute format('select coalesce(string_agg(ctid::text, '' '' order by ctid), '''') from public.%I', p_tabela) into v;
  reset role;
  return v;
end $$;
select is((select string_agg(c.tabela || ' ' || c.n, ', ') from comparacao c
            where c.politica = case c.tabela when 'expense_shares' then 'shares_select' else c.tabela || '_select' end
              and c.tabela in ('tasks', 'expenses', 'expense_shares', 'settlements', 'avatars', 'spaces', 'zones', 'zone_objects')
              and c.n is not null and pg_temp.le(c.tabela, c.n) <> c.antes),
  null, 'com sessão iniciada, cada pessoa lê exatamente essas linhas');

-- =========================================================================
-- 2. Cada regra calcula os espaços uma vez por pedido
-- =========================================================================
select is((select string_agg(policyname, ', ' order by policyname) from pg_policies
            where schemaname = 'public' and qual ~ '(is_member|is_admin|can_see)\('),
  null, 'nenhuma política chama uma função por cada linha');
select is((select count(*)::int from pg_policies
            where schemaname = 'public' and with_check ~ '(is_member|is_admin)\('
              and tablename not in ('space_animals', 'child_profiles', 'maintenance_items', 'shopping_mutes')), 19,  -- novas da 0048 à 0052
  'as regras do que se grava (with check) ficaram como estavam');
select pg_temp.sou(2);
select set_eq($$ select my_space_ids() $$, $$ select pg_temp.casa(n) from unnest(array[1, 2]) n $$, 'my_space_ids: os espaços da pessoa');
select is_empty($$ select my_admin_space_ids() $$, 'my_admin_space_ids: não é admin de nenhum');
select set_eq($$ select my_visible_space_ids('expenses') $$, $$ select pg_temp.casa(2) $$, 'my_visible_space_ids: só onde vê as despesas');
select is_empty($$ select my_visible_space_ids('outra coisa') $$, 'my_visible_space_ids: uma permissão que não existe não dá nada');
select pg_temp.sou(4);
select set_eq($$ select my_admin_space_ids() $$, $$ select pg_temp.casa(2) $$, 'my_admin_space_ids: só onde é admin');
reset role;
select ok(not has_function_privilege('anon', 'public.my_space_ids()', 'execute')
      and not has_function_privilege('anon', 'public.my_admin_space_ids()', 'execute')
      and not has_function_privilege('anon', 'public.my_visible_space_ids(text)', 'execute'),
  'as três funções são só para quem tem sessão');

-- =========================================================================
-- 3. 200 tarefas de um espaço com 5000, em menos de 10 ms
-- =========================================================================
alter table tasks disable trigger user;
insert into tasks (space_id, title, status, created_by, assignee_id, created_at, verified_at, verified_by)
select pg_temp.casa(1 + (i > 5000)::int), 'Tarefa ' || i,
       (case when i % 4 = 0 then 'todo' when i % 50 = 0 then 'cancelled' else 'done' end)::task_status,
       pg_temp.pessoa(1 + i % 4), pg_temp.pessoa(1 + i % 3), now() - i * interval '1 hour',
       case when i % 4 <> 0 and i % 3 = 0 then now() end, case when i % 4 <> 0 and i % 3 = 0 then pg_temp.pessoa(1) end
  from generate_series(1, 10000) i;
alter table tasks enable trigger user;
analyze tasks;
analyze space_members;

-- Os pedidos da app 1.0 (task_repository.dart)
create temp table pedidos (nome text primary key, consulta text) on commit drop;
insert into pedidos values
  ('por fazer', $$select * from tasks where space_id = pg_temp.casa(1)
     and (status in ('todo', 'in_progress') or (status = 'done' and verified_at is null)) order by id limit 200$$),
  ('histórico', $$select * from tasks where space_id = pg_temp.casa(1)
     and (status = 'cancelled' or (status = 'done' and verified_at is not null)) order by created_at desc limit 200$$);
-- O melhor de 7: mede a consulta e não o que mais a máquina estiver a fazer
create function pg_temp.ms(p_nome text, n int) returns numeric language plpgsql as $$
declare v json; best numeric; q text;
begin
  select consulta into q from pedidos where nome = p_nome;
  perform pg_temp.sou(n);
  for i in 1 .. 7 loop
    execute 'explain (analyze, timing off, format json) ' || q into v;
    best := least(best, (v -> 0 ->> 'Execution Time')::numeric + (v -> 0 ->> 'Planning Time')::numeric);
  end loop;
  reset role;
  return best;
end $$;
create function pg_temp.quantas(p_nome text, n int) returns int language plpgsql as $$
declare v int; q text;
begin
  select consulta into q from pedidos where nome = p_nome;
  perform pg_temp.sou(n);
  execute format('select count(*) from (%s) t', q) into v;
  reset role;
  return v;
end $$;
select is(pg_temp.quantas(nome, 4), 200, nome || ': traz 200 tarefas') from pedidos order by nome;
select cmp_ok(pg_temp.ms(p.nome, n), '<', 10::numeric,
    format('%s: menos de 10 ms para %s', p.nome, case n when 1 then 'a admin' when 2 then 'quem só vê as suas' else 'quem vê todas' end))
  from pedidos p, unnest(array[1, 2, 4]) n order by p.nome, n;

select * from finish();
rollback;
