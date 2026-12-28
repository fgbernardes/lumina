-- Reforço pré-1.0, parte 2: o que cada pessoa consegue ler (RLS e vistas).
-- Fecha as lacunas de leitura deixadas pelos testes 0001 a 0037: quem saiu do
-- espaço, quem não vê as despesas, quem é de fora, os modelos de planta
-- próprios, os itens das propostas da Luma, as regras e os materiais, e as
-- vistas de saldos e pontos.
begin;
create extension if not exists pgtap with schema extensions;
select plan(56);

-- O que uma pessoa vê numa tabela ou vista, por ordem, ou «nada»
create function pg_temp.ve(p_quem text, p_coluna text, p_origem text) returns text language plpgsql as $$
declare v text;
begin
  perform set_config('request.jwt.claims', json_build_object('role', 'authenticated',
    'sub', '00000000-0000-0000-0000-0000000052' || p_quem)::text, true);
  set local role authenticated;
  execute format('select coalesce(string_agg(%1$s::text, '', '' order by %1$s::text collate "C"), ''nada'') from %2$s',
                 p_coluna, p_origem) into v;
  reset role;
  return v;
end $$;

-- Casa 52: Ana (dona e admin), Bruno (membro sem despesas nem tarefas dos
-- outros), Carla (membro que vai sair), Eva (membro que vê tudo).
-- Garagem 52: Duarte, que é de fora da casa.
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000052a1', 'ana52@test.pt',    '{"display_name":"Ana"}'),
  ('00000000-0000-0000-0000-0000000052b1', 'bruno52@test.pt',  '{"display_name":"Bruno"}'),
  ('00000000-0000-0000-0000-0000000052c1', 'carla52@test.pt',  '{"display_name":"Carla"}'),
  ('00000000-0000-0000-0000-0000000052d1', 'duarte52@test.pt', '{"display_name":"Duarte"}'),
  ('00000000-0000-0000-0000-0000000052e1', 'eva52@test.pt',    '{"display_name":"Eva"}');
insert into spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-000000005201', 'Casa 52',    '00000000-0000-0000-0000-0000000052a1'),
  ('00000000-0000-0000-0000-000000005202', 'Garagem 52', '00000000-0000-0000-0000-0000000052d1');
insert into space_members (space_id, user_id, can_see_expenses, can_see_others_tasks, show_in_ranking) values
  ('00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052b1', false, false, false),
  ('00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052c1', true,  true,  false),
  ('00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052e1', true,  true,  true);

-- Dinheiro: Carla pagou, tem partes e um acerto; Bruno só entra num acerto
insert into expenses (id, space_id, title, amount_cents, paid_by, created_by) values
  ('00000000-0000-0000-0000-000000005211', '00000000-0000-0000-0000-000000005201', 'Luz',  1000,
   '00000000-0000-0000-0000-0000000052c1', '00000000-0000-0000-0000-0000000052c1'),
  ('00000000-0000-0000-0000-000000005212', '00000000-0000-0000-0000-000000005201', 'Gás',  600,
   '00000000-0000-0000-0000-0000000052a1', '00000000-0000-0000-0000-0000000052a1');
insert into expense_shares (expense_id, space_id, user_id, amount_cents) values
  ('00000000-0000-0000-0000-000000005211', '00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052c1', 501),
  ('00000000-0000-0000-0000-000000005211', '00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052a1', 499),
  ('00000000-0000-0000-0000-000000005212', '00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052a1', 302),
  ('00000000-0000-0000-0000-000000005212', '00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052e1', 298);
insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
  ('00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052a1', '00000000-0000-0000-0000-0000000052c1', 111, '00000000-0000-0000-0000-0000000052c1'),
  ('00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052e1', '00000000-0000-0000-0000-0000000052a1', 222, '00000000-0000-0000-0000-0000000052a1'),
  ('00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052b1', '00000000-0000-0000-0000-0000000052a1', 333, '00000000-0000-0000-0000-0000000052a1');

-- Pontos: só a Eva aceitou aparecer na tabela de pontos
insert into points_events (space_id, user_id, reason, points, note) values
  ('00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052b1', 'manual_adjust', 7,  'a'),
  ('00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052c1', 'manual_adjust', 11, 'b'),
  ('00000000-0000-0000-0000-000000005201', '00000000-0000-0000-0000-0000000052e1', 'manual_adjust', 13, 'c');

-- Tarefa da Ana para a Eva, com um material; regra em rotação e proposta
insert into tasks (id, space_id, title, created_by, assignee_id) values
  ('00000000-0000-0000-0000-000000005221', '00000000-0000-0000-0000-000000005201', 'Limpar o forno',
   '00000000-0000-0000-0000-0000000052a1', '00000000-0000-0000-0000-0000000052e1');
insert into task_supplies (task_id, space_id, name) values
  ('00000000-0000-0000-0000-000000005221', '00000000-0000-0000-0000-000000005201', 'Esfregão');
insert into task_rules (id, space_id, title, recurrence) values
  ('00000000-0000-0000-0000-000000005231', '00000000-0000-0000-0000-000000005201', 'Lixo', 'daily');
insert into task_rule_members (rule_id, user_id, position) values
  ('00000000-0000-0000-0000-000000005231', '00000000-0000-0000-0000-0000000052e1', 0),
  ('00000000-0000-0000-0000-000000005231', '00000000-0000-0000-0000-0000000052c1', 1);
insert into luma_proposals (id, space_id, period_start, period_end) values
  ('00000000-0000-0000-0000-000000005241', '00000000-0000-0000-0000-000000005201', '2026-12-28', '2026-12-31');
insert into luma_proposal_items (proposal_id, rule_id, assignee_id, due_at, reason) values
  ('00000000-0000-0000-0000-000000005241', '00000000-0000-0000-0000-000000005231',
   '00000000-0000-0000-0000-0000000052e1', '2026-12-28 20:00+00', 'Vez da Eva');

-- Um modelo de planta próprio em cada espaço
insert into floorplan_templates (id, space_id, name_key, space_kind) values
  ('00000000-0000-0000-0000-000000005251', '00000000-0000-0000-0000-000000005201', 'modelo52.casa',    'house'),
  ('00000000-0000-0000-0000-000000005252', '00000000-0000-0000-0000-000000005202', 'modelo52.garagem', 'garage');
insert into floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values
  ('00000000-0000-0000-0000-000000005251', 'zona52.sala',    'living_room', 0, 0, 2, 2),
  ('00000000-0000-0000-0000-000000005252', 'zona52.bancada', 'workspace',   0, 0, 2, 2);

-- =========================================================================
-- 1. Quem saiu do espaço deixa de ver até o que é seu
-- =========================================================================
create temp table do_exmembro (n int generated always as identity, coluna text, origem text, antes text) on commit drop;
insert into do_exmembro (coluna, origem, antes) values
  ('title',         'expenses',        'Gás, Luz'),
  ('amount_cents',  'expense_shares',  '298, 302, 499, 501'),
  ('amount_cents',  'settlements',     '111, 222, 333'),
  ('points',        'points_events',   '11, 13'),
  ('total',         'points_balance',  '11, 13'),
  ('title',         'tasks',           'Limpar o forno'),
  ('name',          'task_supplies',   'Esfregão'),
  ('title',         'task_rules',      'Lixo'),
  ('position',      'task_rule_members', '0, 1'),
  ('name_key',      $$floorplan_template_zones where name_key like 'zona52.%'$$, 'zona52.sala'),
  ('name',          'spaces',          'Casa 52');
select is(pg_temp.ve('c1', coluna, origem), antes, 'Carla, ainda membro, lê ' || split_part(origem, ' ', 1))
  from do_exmembro order by n;
select isnt(pg_temp.ve('c1', 'balance_cents', 'expense_balances'), 'nada', 'Carla, ainda membro, lê expense_balances');

delete from space_members
 where space_id = '00000000-0000-0000-0000-000000005201' and user_id = '00000000-0000-0000-0000-0000000052c1';

select is(pg_temp.ve('c1', coluna, origem), 'nada', 'Carla, que já saiu, não lê ' || split_part(origem, ' ', 1))
  from do_exmembro order by n;
select is(pg_temp.ve('c1', 'balance_cents', 'expense_balances'), 'nada', 'Carla, que já saiu, não lê expense_balances');

-- =========================================================================
-- 2. Quem não vê as despesas só vê o acerto em que entra
-- =========================================================================
select is(pg_temp.ve('b1', 'amount_cents', 'settlements'), '333', 'Bruno, sem despesas, só vê o acerto dele');
select is(pg_temp.ve('b1', 'title', 'expenses'), 'nada', 'Bruno, sem despesas, não vê despesas onde não entra');
select is(pg_temp.ve('b1', 'amount_cents', 'expense_shares'), 'nada', 'Bruno, sem despesas, não vê as partes dos outros');
select is(pg_temp.ve('e1', 'amount_cents', 'settlements'), '111, 222, 333', 'Eva, com despesas, vê todos os acertos');

-- =========================================================================
-- 3. Pontos: os próprios e os de quem aceitou aparecer; o admin vê todos
-- =========================================================================
select is(pg_temp.ve('b1', 'points', 'points_events'), '13, 7', 'Bruno vê os pontos dele e os da Eva');
select is(pg_temp.ve('b1', 'total', 'points_balance'), '13, 7', 'a vista points_balance respeita o mesmo limite');
select is(pg_temp.ve('e1', 'total', 'points_balance'), '13', 'Eva não vê o total do Bruno, que não quis aparecer');
select is(pg_temp.ve('a1', 'total', 'points_balance'), '11, 13, 7', 'Ana, admin, vê os totais de todos');

-- =========================================================================
-- 4. Tarefas dos outros: os materiais seguem a visibilidade da tarefa
-- =========================================================================
select is(pg_temp.ve('b1', 'name', 'task_supplies'), 'nada', 'Bruno não vê materiais de uma tarefa que não vê');
select is(pg_temp.ve('e1', 'name', 'task_supplies'), 'Esfregão', 'Eva vê os materiais da tarefa dela');
select is(pg_temp.ve('b1', 'title', 'task_rules'), 'Lixo', 'Bruno, membro, vê as regras do espaço');
select is(pg_temp.ve('b1', 'position', 'task_rule_members'), '0', 'Bruno, membro, vê quem está na rotação');

-- =========================================================================
-- 5. Propostas da Luma: só para o admin, mesmo que a vez seja de outra pessoa
-- =========================================================================
select is(pg_temp.ve('a1', 'reason', 'luma_proposal_items'), 'Vez da Eva', 'Ana, admin, vê os itens da proposta');
select is(pg_temp.ve('e1', 'reason', 'luma_proposal_items'), 'nada', 'Eva não vê os itens, nem o que lhe calhou');
select is(pg_temp.ve('e1', 'status', 'luma_proposals'), 'nada', 'Eva não vê a proposta');

-- =========================================================================
-- 6. Modelos de planta: os globais para todos, os próprios só para o espaço
-- =========================================================================
select is(pg_temp.ve('e1', 'name_key', 'floorplan_templates where space_id is not null'), 'modelo52.casa', 'Eva vê o modelo do espaço dela e mais nenhum');
select is(pg_temp.ve('d1', 'name_key', 'floorplan_templates where space_id is not null'), 'modelo52.garagem', 'Duarte vê o modelo do espaço dele e mais nenhum');
select is(pg_temp.ve('d1', 'name_key', $$floorplan_template_zones where name_key like 'zona52.%'$$), 'zona52.bancada', 'Duarte vê as divisões do modelo dele e mais nenhumas');
select is(pg_temp.ve('d1', 'space_kind', 'floorplan_templates where space_id is null'), 'garage, house, warehouse', 'Duarte vê os modelos globais');

-- =========================================================================
-- 7. Quem é de fora não lê nada da casa
-- =========================================================================
select is(pg_temp.ve('d1', coluna, origem), 'nada', 'Duarte, de fora, não lê ' || origem)
  from (values
    (1, 'title', 'expenses'), (2, 'amount_cents', 'expense_shares'), (3, 'amount_cents', 'settlements'),
    (4, 'balance_cents', 'expense_balances'), (5, 'points', 'points_events'), (6, 'total', 'points_balance'),
    (7, 'title', 'tasks'), (8, 'name', 'task_supplies'), (9, 'title', 'task_rules'),
    (10, 'position', 'task_rule_members'), (11, 'status', 'luma_proposals'), (12, 'reason', 'luma_proposal_items')
  ) t(n, coluna, origem) order by n;
select is(pg_temp.ve('d1', 'display_name', 'profiles'), 'Duarte', 'Duarte só vê o perfil dele');

select * from finish();
rollback;
