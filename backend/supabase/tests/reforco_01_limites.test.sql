-- Reforço pré-1.0, parte 1: limites de validação das tabelas (0001 a 0053).
-- Cada restrição CHECK é posta à prova no valor que ainda passa e no primeiro
-- que já não passa, e cada chave única com um repetido. Corre como dono das
-- tabelas: o que segura aqui é a base de dados, mesmo que uma RPC se engane.
--
-- Ao criares uma restrição CHECK nova, junta à lista um valor recusado:
-- a penúltima asserção falha enquanto houver uma por experimentar.
begin;
create extension if not exists pgtap with schema extensions;
select plan(234);

-- Tenta um comando e desfaz tudo: devolve «aceite» ou o nome da restrição que
-- o travou. Usa o nome, e não a mensagem, que muda com a língua do servidor.
create function pg_temp.limite(p_sql text) returns text language plpgsql as $$
declare v text;
begin
  execute p_sql;
  raise exception 'aceite' using errcode = 'LM001';
exception
  when sqlstate 'LM001' then return 'aceite';
  when check_violation or unique_violation then
    get stacked diagnostics v = constraint_name;
    return v;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000051a1', 'ana51@test.pt',   '{"display_name":"Ana"}'),
  ('00000000-0000-0000-0000-0000000051b1', 'bruno51@test.pt', '{"display_name":"Bruno"}');
insert into spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-000000005101', 'Casa 51', '00000000-0000-0000-0000-0000000051a1'),
  ('00000000-0000-0000-0000-000000005102', 'Garagem 51', '00000000-0000-0000-0000-0000000051a1');
insert into space_members (space_id, user_id) values
  ('00000000-0000-0000-0000-000000005101', '00000000-0000-0000-0000-0000000051b1');
insert into floorplans (id, space_id) values
  ('00000000-0000-0000-0000-000000005111', '00000000-0000-0000-0000-000000005101');
insert into floorplan_templates (id, space_id, name_key, space_kind) values
  ('00000000-0000-0000-0000-000000005112', '00000000-0000-0000-0000-000000005101', 'modelo.casa', 'house');
insert into tasks (id, space_id, title, created_by) values
  ('00000000-0000-0000-0000-000000005121', '00000000-0000-0000-0000-000000005101', 'Limpar', '00000000-0000-0000-0000-0000000051a1');
insert into task_supplies (id, task_id, space_id, name) values
  ('00000000-0000-0000-0000-000000005131', '00000000-0000-0000-0000-000000005121', '00000000-0000-0000-0000-000000005101', 'Lixívia');
insert into task_rules (id, space_id, title, recurrence) values
  ('00000000-0000-0000-0000-000000005141', '00000000-0000-0000-0000-000000005101', 'Lixo', 'daily');
insert into task_rule_members (rule_id, user_id, position) values
  ('00000000-0000-0000-0000-000000005141', '00000000-0000-0000-0000-0000000051a1', 0);
insert into expenses (id, space_id, title, amount_cents, paid_by) values
  ('00000000-0000-0000-0000-000000005151', '00000000-0000-0000-0000-000000005101', 'Luz', 1000, '00000000-0000-0000-0000-0000000051a1');
insert into space_invites (space_id, token, invited_by) values
  ('00000000-0000-0000-0000-000000005101', 'codigo-51', '00000000-0000-0000-0000-0000000051a1');
insert into zones (id, floorplan_id, space_id, name, x, y, width, height) values
  ('00000000-0000-0000-0000-000000005161', '00000000-0000-0000-0000-000000005111', '00000000-0000-0000-0000-000000005101', 'Sala', 0, 0, 3, 3);
insert into child_profiles (id, space_id, name) values
  ('00000000-0000-0000-0000-000000005171', '00000000-0000-0000-0000-000000005101', 'Rita');

insert into maintenance_items (id, space_id, title, every_count) values
  ('00000000-0000-0000-0000-000000005181', '00000000-0000-0000-0000-000000005101', 'Caldeira', 12);

-- Modelos de comando: %s leva o valor a experimentar
create temp table modelos (alvo text primary key, comando text) on commit drop;
insert into modelos values
  ('manutenção',        $$insert into maintenance_items (space_id, title, points, every_count, every_unit, notice_days) values ('00000000-0000-0000-0000-000000005101', %s)$$),
  ('manutenção.aviso',  $$insert into maintenance_proposals (item_id, due_on, status) values ('00000000-0000-0000-0000-000000005181', '2026-12-01', 'pending'), ('00000000-0000-0000-0000-000000005181', '2026-12-01', %s)$$),
  ('disponibilidade',   $$insert into member_availability (space_id, user_id, level, away_from, away_until) values ('00000000-0000-0000-0000-000000005101', '00000000-0000-0000-0000-0000000051a1', %s)$$),
  ('silenciar',         $$insert into shopping_mutes (space_id, name) values ('00000000-0000-0000-0000-000000005101', %s)$$),
  ('avatar.premium',    $$insert into avatar_premium_items (key, price_cents) values ('avatar-coroa-01', %s)$$),
  ('edição',            $$insert into special_editions (key, name, invite_prefix) values ('outra', 'Outra', %s)$$),
  ('edição.convite',    $$insert into edition_invites (edition_key, space_id, code, guest_name, email) values ('lumina_ava', '00000000-0000-0000-0000-000000005101', 'AVAana1', 'Ana', 'ana@test.pt'), ('lumina_ava', '00000000-0000-0000-0000-000000005101', %s)$$),
  ('peça.recompensa',   $$insert into decor_catalog (key, kind, category, width, height, is_reward, is_premium, price_cents) values ('piano', 'object', 'living', 1, 1, true, %s)$$),
  ('meta.catálogo',     $$insert into goal_catalog (key, metric, target, reward_key) values (%s)$$),
  ('meta.espaço',       $$insert into space_goals (space_id, goal_key, target, progress, completed_at) values ('00000000-0000-0000-0000-000000005101', %s)$$),
  ('meta.repetida',     $$insert into space_goals (space_id, goal_key, target) values ('00000000-0000-0000-0000-000000005101', 'light_week', 10), ('00000000-0000-0000-0000-000000005101', %s, 10)$$),
  ('animal',            $$insert into space_animals (space_id, species, name, recipe) values ('00000000-0000-0000-0000-000000005101', %s)$$),
  ('criança',           $$insert into child_profiles (space_id, name, recipe) values ('00000000-0000-0000-0000-000000005101', %s)$$),
  ('criança.tarefa',    $$insert into child_tasks (child_id, title, status, done_at, confirmed_at) values ('00000000-0000-0000-0000-000000005171', %s)$$),
  ('espaço.nome',       $$insert into spaces (name, created_by) values (%s, '00000000-0000-0000-0000-0000000051a1')$$),
  ('perfil.nome',       $$update profiles set display_name = %s where id = '00000000-0000-0000-0000-0000000051b1'$$),
  ('perfil.nascimento', $$update profiles set birth_date = %s where id = '00000000-0000-0000-0000-0000000051b1'$$),
  ('perfil.género',     $$update profiles set gender = %s where id = '00000000-0000-0000-0000-0000000051b1'$$),
  ('convite.relação',   $$insert into space_invites (space_id, relationship, invited_by) values ('00000000-0000-0000-0000-000000005101', %s, '00000000-0000-0000-0000-0000000051a1')$$),
  ('convite.código',    $$insert into space_invites (space_id, token, invited_by) values ('00000000-0000-0000-0000-000000005102', %s, '00000000-0000-0000-0000-0000000051a1')$$),
  -- O gatilho admin_visibility corrige o admin antes da restrição: desligado, sobra ela
  ('membro.admin',      $$alter table space_members disable trigger admin_visibility; update space_members set role = 'admin', can_see_expenses = %s where user_id = '00000000-0000-0000-0000-0000000051b1'$$),
  ('membro.tarefas',    $$alter table space_members disable trigger admin_visibility; update space_members set role = 'admin', can_see_others_tasks = %s where user_id = '00000000-0000-0000-0000-0000000051b1'$$),
  ('membro.dono',       $$insert into space_members (space_id, user_id, relationship) values ('00000000-0000-0000-0000-000000005102', '00000000-0000-0000-0000-0000000051b1', %s)$$),
  ('planta.espaço',     $$insert into floorplans (space_id) values (%s)$$),
  ('planta.colunas',    $$update floorplans set grid_cols = %s where id = '00000000-0000-0000-0000-000000005111'$$),
  ('planta.linhas',     $$update floorplans set grid_rows = %s where id = '00000000-0000-0000-0000-000000005111'$$),
  ('zona.nome',         $$insert into zones (floorplan_id, space_id, name, x, y, width, height) values ('00000000-0000-0000-0000-000000005111', '00000000-0000-0000-0000-000000005101', %s, 0, 0, 1, 1)$$),
  ('zona.cor',          $$insert into zones (floorplan_id, space_id, name, x, y, width, height, color) values ('00000000-0000-0000-0000-000000005111', '00000000-0000-0000-0000-000000005101', 'Sala', 0, 0, 1, 1, %s)$$),
  ('zona.medidas',      $$insert into zones (floorplan_id, space_id, name, x, y, width, height) values ('00000000-0000-0000-0000-000000005111', '00000000-0000-0000-0000-000000005101', 'Sala', %s)$$),
  ('modelo.medidas',    $$insert into floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values ('00000000-0000-0000-0000-000000005112', 'zona.sala', 'living_room', %s)$$),
  ('chão',              $$insert into zone_styles (zone_id, space_id, floor_key) values ('00000000-0000-0000-0000-000000005161', '00000000-0000-0000-0000-000000005101', %s)$$),
  ('parede',            $$insert into zone_styles (zone_id, space_id, wall_color_key) values ('00000000-0000-0000-0000-000000005161', '00000000-0000-0000-0000-000000005101', %s)$$),
  ('objeto.tipo',       $$insert into zone_objects (zone_id, space_id, catalog_key, x, y) values ('00000000-0000-0000-0000-000000005161', '00000000-0000-0000-0000-000000005101', %s, 0, 0)$$),
  ('objeto.posição',    $$insert into zone_objects (zone_id, space_id, catalog_key, x, y) values ('00000000-0000-0000-0000-000000005161', '00000000-0000-0000-0000-000000005101', 'chair', %s)$$),
  ('objeto.rotação',    $$insert into zone_objects (zone_id, space_id, catalog_key, x, y, rotation) values ('00000000-0000-0000-0000-000000005161', '00000000-0000-0000-0000-000000005101', 'chair', 0, 0, %s)$$),
  ('objeto.cores',      $$insert into zone_objects (zone_id, space_id, catalog_key, x, y, colors) values ('00000000-0000-0000-0000-000000005161', '00000000-0000-0000-0000-000000005101', 'chair', 0, 0, %s)$$),
  ('planta.tamanho',    $$insert into zone_objects (zone_id, space_id, catalog_key, x, y) values ('00000000-0000-0000-0000-000000005161', '00000000-0000-0000-0000-000000005101', 'plant_fern', 0, 0); update zone_plants set size = %s$$),
  ('planta.cuidado',    $$insert into zone_objects (zone_id, space_id, catalog_key, x, y) values ('00000000-0000-0000-0000-000000005161', '00000000-0000-0000-0000-000000005101', 'plant_fern', 0, 0); update zone_plants set last_care = %s$$),
  ('planta.pedras',     $$insert into zone_objects (zone_id, space_id, x, y, catalog_key, pebbles) values ('00000000-0000-0000-0000-000000005161', '00000000-0000-0000-0000-000000005101', 0, 0, %s)$$),
  ('catálogo.objeto',   $$insert into decor_catalog (kind, category, width, height, key) values ('object', %s)$$),
  ('catálogo.outro',    $$insert into decor_catalog (key, kind) values ('novidade', %s)$$),
  ('catálogo.preço',    $$insert into decor_catalog (key, kind, is_premium, price_cents) values ('floor_novo', 'floor', %s)$$),
  ('avatar.tipo',       $$insert into avatars (owner_id, name, recipe, kind) values ('00000000-0000-0000-0000-0000000051a1', 'Bolota', '{"type": "animal"}', %s)$$),
  ('avatar.nome',       $$insert into avatars (owner_id, kind, recipe, name) values ('00000000-0000-0000-0000-0000000051a1', 'animal', '{"type": "animal"}', %s)$$),
  ('avatar.receita',    $$insert into avatars (owner_id, kind, name, recipe) values ('00000000-0000-0000-0000-0000000051a1', 'animal', 'Bolota', %s)$$),
  ('avatar.pessoa',     $$insert into avatars (owner_id, kind, recipe) values ('00000000-0000-0000-0000-0000000051a1', 'pessoa', '{"type": "pessoa"}'), (%s, 'pessoa', '{"type": "pessoa"}')$$),
  ('tarefa.título',     $$insert into tasks (space_id, title) values ('00000000-0000-0000-0000-000000005101', %s)$$),
  ('tarefa.pontos',     $$insert into tasks (space_id, title, points) values ('00000000-0000-0000-0000-000000005101', 'Varrer', %s)$$),
  ('material.nome',     $$insert into task_supplies (task_id, space_id, name) values ('00000000-0000-0000-0000-000000005121', '00000000-0000-0000-0000-000000005101', %s)$$),
  ('material.quanto',   $$insert into task_supplies (task_id, space_id, name, quantity) values ('00000000-0000-0000-0000-000000005121', '00000000-0000-0000-0000-000000005101', 'Pano', %s)$$),
  ('compra.nome',       $$insert into shopping_items (space_id, name) values ('00000000-0000-0000-0000-000000005101', %s)$$),
  ('compra.quanto',     $$insert into shopping_items (space_id, name, quantity) values ('00000000-0000-0000-0000-000000005101', 'Leite', %s)$$),
  ('compra.origem',     $$insert into shopping_items (space_id, name, source_supply_id) values ('00000000-0000-0000-0000-000000005101', 'Lixívia', '00000000-0000-0000-0000-000000005131'), ('00000000-0000-0000-0000-000000005101', 'Lixívia', %s)$$),
  ('regra.título',      $$insert into task_rules (space_id, title, recurrence) values ('00000000-0000-0000-0000-000000005101', %s, 'daily')$$),
  ('regra.pontos',      $$insert into task_rules (space_id, title, recurrence, points) values ('00000000-0000-0000-0000-000000005101', 'Regar', 'daily', %s)$$),
  ('regra.repetição',   $$insert into task_rules (space_id, title, recurrence) values ('00000000-0000-0000-0000-000000005101', 'Regar', %s)$$),
  ('regra.dia',         $$insert into task_rules (space_id, title, recurrence, weekday) values ('00000000-0000-0000-0000-000000005101', 'Regar', 'weekly', %s)$$),
  ('regra.fixa',        $$insert into task_rules (space_id, title, recurrence, mode, fixed_user_id, active) values ('00000000-0000-0000-0000-000000005101', 'Regar', 'daily', 'fixed', %s)$$),
  ('rotação.posição',   $$insert into task_rule_members (rule_id, user_id, position) values ('00000000-0000-0000-0000-000000005141', '00000000-0000-0000-0000-0000000051b1', %s)$$),
  ('proposta.fim',      $$insert into luma_proposals (space_id, period_start, period_end) values ('00000000-0000-0000-0000-000000005101', '2026-12-10', %s)$$),
  ('despesa.título',    $$insert into expenses (space_id, title, amount_cents, paid_by) values ('00000000-0000-0000-0000-000000005101', %s, 100, '00000000-0000-0000-0000-0000000051a1')$$),
  ('despesa.valor',     $$insert into expenses (space_id, title, amount_cents, paid_by) values ('00000000-0000-0000-0000-000000005101', 'Gás', %s, '00000000-0000-0000-0000-0000000051a1')$$),
  ('despesa.moeda',     $$insert into expenses (space_id, title, amount_cents, paid_by, currency) values ('00000000-0000-0000-0000-000000005101', 'Gás', 100, '00000000-0000-0000-0000-0000000051a1', %s)$$),
  ('parte.valor',       $$insert into expense_shares (expense_id, space_id, user_id, amount_cents) values ('00000000-0000-0000-0000-000000005151', '00000000-0000-0000-0000-000000005101', '00000000-0000-0000-0000-0000000051b1', %s)$$),
  ('parte.peso',        $$insert into expense_shares (expense_id, space_id, user_id, amount_cents, weight) values ('00000000-0000-0000-0000-000000005151', '00000000-0000-0000-0000-000000005101', '00000000-0000-0000-0000-0000000051b1', 0, %s)$$),
  ('acerto.valor',      $$insert into settlements (space_id, from_user, to_user, amount_cents) values ('00000000-0000-0000-0000-000000005101', '00000000-0000-0000-0000-0000000051a1', '00000000-0000-0000-0000-0000000051b1', %s)$$),
  ('acerto.para',       $$insert into settlements (space_id, from_user, amount_cents, to_user) values ('00000000-0000-0000-0000-000000005101', '00000000-0000-0000-0000-0000000051a1', 100, %s)$$),
  ('despesa.pedido',    $$insert into expenses (space_id, title, amount_cents, paid_by, created_by, request_id) select '00000000-0000-0000-0000-000000005101', 'Gás', 100, '00000000-0000-0000-0000-0000000051a1', '00000000-0000-0000-0000-0000000051a1', %s from generate_series(1, 2) n$$),
  ('acerto.pedido',     $$insert into settlements (space_id, from_user, to_user, amount_cents, created_by, request_id) select '00000000-0000-0000-0000-000000005101', '00000000-0000-0000-0000-0000000051a1', '00000000-0000-0000-0000-0000000051b1', 100, '00000000-0000-0000-0000-0000000051b1', %s from generate_series(1, 2) n$$);

insert into modelos values
  ('catálogo.nome', $$update decor_catalog set name_pt = %s where key = 'chair'$$);

create temp table limites (
  n int generated always as identity, alvo text references modelos, valor text,
  esperado text, descricao text) on commit drop;
insert into limites (alvo, valor, esperado, descricao) values
  -- Espaços, perfis, membros e convites (0001, 0016, 0020, 0029)
  ('espaço.nome', $$'C'$$,             'aceite',            'espaço: nome com 1 letra'),
  ('espaço.nome', $$repeat('a', 80)$$, 'aceite',            'espaço: nome com 80 letras'),
  ('espaço.nome', $$''$$,              'spaces_name_check', 'espaço: nome vazio'),
  ('espaço.nome', $$repeat('a', 81)$$, 'spaces_name_check', 'espaço: nome com 81 letras'),
  ('perfil.nome', $$repeat('a', 60)$$, 'aceite',                    'perfil: nome com 60 letras'),
  ('perfil.nome', $$'   '$$,           'profiles_display_name_len', 'perfil: nome só com espaços'),
  ('perfil.nome', $$repeat('a', 61)$$, 'profiles_display_name_len', 'perfil: nome com 61 letras'),
  ('perfil.nascimento', $$null$$,             'aceite',                    'perfil: sem data de nascimento'),
  ('perfil.nascimento', $$current_date$$,     'aceite',                    'perfil: nascer hoje'),
  ('perfil.nascimento', $$current_date + 1$$, 'profiles_birth_date_check', 'perfil: nascer amanhã'),
  ('perfil.género', $$repeat('a', 40)$$, 'aceite',                'perfil: género com 40 letras'),
  ('perfil.género', $$repeat('a', 41)$$, 'profiles_gender_check', 'perfil: género com 41 letras'),
  ('convite.relação', $$'tenant'$$, 'aceite',           'convite: para quem arrenda um quarto'),
  ('convite.relação', $$'owner'$$,  'invite_not_owner', 'convite: para dono do espaço'),
  ('convite.código', $$'codigo-51-b'$$, 'aceite',                  'convite: código novo'),
  ('convite.código', $$'codigo-51'$$,   'space_invites_token_key', 'convite: código repetido noutro espaço'),
  ('membro.admin',   $$true$$,  'aceite',                'membro: admin que vê as despesas'),
  ('membro.admin',   $$false$$, 'admin_full_visibility', 'membro: admin que não vê as despesas'),
  ('membro.tarefas', $$false$$, 'admin_full_visibility', 'membro: admin que não vê as tarefas dos outros'),
  ('membro.dono', $$'tenant'$$, 'aceite',                      'membro: segunda pessoa no espaço'),
  ('membro.dono', $$'owner'$$,  'space_members_one_owner_idx', 'membro: segundo dono no mesmo espaço'),
  -- Planta, zonas e modelos (0002)
  ('planta.espaço', $$'00000000-0000-0000-0000-000000005102'$$, 'aceite',                  'planta: primeira do espaço'),
  ('planta.espaço', $$'00000000-0000-0000-0000-000000005101'$$, 'floorplans_space_id_key', 'planta: segunda do mesmo espaço'),
  ('planta.colunas', '4',  'aceite',                     'planta: 4 colunas'),
  ('planta.colunas', '48', 'aceite',                     'planta: 48 colunas'),
  ('planta.colunas', '3',  'floorplans_grid_cols_check', 'planta: 3 colunas'),
  ('planta.colunas', '49', 'floorplans_grid_cols_check', 'planta: 49 colunas'),
  ('planta.linhas',  '4',  'aceite',                     'planta: 4 linhas'),
  ('planta.linhas',  '48', 'aceite',                     'planta: 48 linhas'),
  ('planta.linhas',  '3',  'floorplans_grid_rows_check', 'planta: 3 linhas'),
  ('planta.linhas',  '49', 'floorplans_grid_rows_check', 'planta: 49 linhas'),
  ('zona.nome', $$repeat('a', 60)$$, 'aceite',           'divisão: nome com 60 letras'),
  ('zona.nome', $$''$$,              'zones_name_check', 'divisão: nome vazio'),
  ('zona.nome', $$repeat('a', 61)$$, 'zones_name_check', 'divisão: nome com 61 letras'),
  ('zona.cor', $$null$$,       'aceite',            'divisão: sem cor'),
  ('zona.cor', $$'#00BFA6'$$,  'aceite',            'divisão: cor da paleta'),
  ('zona.cor', $$'#00BFA'$$,   'zones_color_check', 'divisão: cor com 5 algarismos'),
  ('zona.cor', $$'#00BFA6F'$$, 'zones_color_check', 'divisão: cor com 7 algarismos'),
  ('zona.cor', $$'#00BFAG'$$,  'zones_color_check', 'divisão: cor com uma letra que não existe'),
  ('zona.medidas', '0, 0, 1, 1',  'aceite',             'divisão: canto da planta, 1 por 1'),
  ('zona.medidas', '-1, 0, 1, 1', 'zones_x_check',      'divisão: fora da planta à esquerda'),
  ('zona.medidas', '0, -1, 1, 1', 'zones_y_check',      'divisão: fora da planta em cima'),
  ('zona.medidas', '0, 0, 0, 1',  'zones_width_check',  'divisão: sem largura'),
  ('zona.medidas', '0, 0, 1, 0',  'zones_height_check', 'divisão: sem altura'),
  ('modelo.medidas', '0, 0, 1, 1',  'aceite',                                'modelo: divisão de 1 por 1 no canto'),
  ('modelo.medidas', '-1, 0, 1, 1', 'floorplan_template_zones_x_check',      'modelo: divisão fora à esquerda'),
  ('modelo.medidas', '0, -1, 1, 1', 'floorplan_template_zones_y_check',      'modelo: divisão fora em cima'),
  ('modelo.medidas', '0, 0, 0, 1',  'floorplan_template_zones_width_check',  'modelo: divisão sem largura'),
  ('modelo.medidas', '0, 0, 1, 0',  'floorplan_template_zones_height_check', 'modelo: divisão sem altura'),
  ('modelo.medidas', '47, 47, 1, 1', 'aceite',                               'modelo: último quadrado da grelha maior'),
  ('modelo.medidas', '47, 0, 2, 1', 'floorplan_template_zones_in_grid',      'modelo: divisão que passa da grelha maior'),
  -- Tarefas, materiais e compras (0003)
  ('tarefa.título', $$'L'$$,              'aceite',             'tarefa: título com 1 letra'),
  ('tarefa.título', $$repeat('a', 120)$$, 'aceite',             'tarefa: título com 120 letras'),
  ('tarefa.título', $$''$$,               'tasks_title_check',  'tarefa: título vazio'),
  ('tarefa.título', $$repeat('a', 121)$$, 'tasks_title_check',  'tarefa: título com 121 letras'),
  ('tarefa.pontos', '0',                  'aceite',             'tarefa: 0 pontos'),
  ('tarefa.pontos', '100',                'aceite',             'tarefa: 100 pontos'),
  ('tarefa.pontos', '-1',                 'tasks_points_check', 'tarefa: pontos negativos'),
  ('tarefa.pontos', '101',                'tasks_points_check', 'tarefa: 101 pontos'),
  ('material.nome', $$repeat('a', 80)$$, 'aceite',                       'material: nome com 80 letras'),
  ('material.nome', $$''$$,              'task_supplies_name_check',     'material: nome vazio'),
  ('material.nome', $$repeat('a', 81)$$, 'task_supplies_name_check',     'material: nome com 81 letras'),
  ('material.quanto', '0.01',            'aceite',                       'material: uma centésima'),
  ('material.quanto', '0',               'task_supplies_quantity_check', 'material: quantidade zero'),
  ('compra.nome', $$repeat('a', 80)$$, 'aceite',                        'compra: nome com 80 letras'),
  ('compra.nome', $$''$$,              'shopping_items_name_check',     'compra: nome vazio'),
  ('compra.nome', $$repeat('a', 81)$$, 'shopping_items_name_check',     'compra: nome com 81 letras'),
  ('compra.quanto', '0.01',            'aceite',                        'compra: uma centésima'),
  ('compra.quanto', '0',               'shopping_items_quantity_check', 'compra: quantidade zero'),
  ('compra.quanto', '-1',              'shopping_items_quantity_check', 'compra: quantidade negativa'),
  ('compra.origem', $$null$$,                                   'aceite',                              'compra: item sem material de origem'),
  ('compra.origem', $$'00000000-0000-0000-0000-000000005131'$$, 'shopping_items_source_supply_id_key', 'compra: dois itens para o mesmo material'),
  -- Regras e propostas da Luma (0006)
  ('regra.título', $$repeat('a', 120)$$, 'aceite',                  'regra: título com 120 letras'),
  ('regra.título', $$''$$,               'task_rules_title_check',  'regra: título vazio'),
  ('regra.título', $$repeat('a', 121)$$, 'task_rules_title_check',  'regra: título com 121 letras'),
  ('regra.pontos', '0',                  'aceite',                  'regra: 0 pontos'),
  ('regra.pontos', '100',                'aceite',                  'regra: 100 pontos'),
  ('regra.pontos', '-1',                 'task_rules_points_check', 'regra: pontos negativos'),
  ('regra.pontos', '101',                'task_rules_points_check', 'regra: 101 pontos'),
  ('regra.repetição', $$'daily'$$,   'aceite',                      'regra: todos os dias'),
  ('regra.repetição', $$'weekly'$$,  'aceite',                      'regra: todas as semanas'),
  ('regra.repetição', $$'monthly'$$, 'aceite',                      'regra: todos os meses'),
  ('regra.repetição', $$'yearly'$$,  'task_rules_recurrence_check', 'regra: todos os anos não existe'),
  ('regra.dia', '1', 'aceite',                   'regra: segunda-feira'),
  ('regra.dia', '7', 'aceite',                   'regra: domingo'),
  ('regra.dia', '0', 'task_rules_weekday_check', 'regra: dia 0 da semana'),
  ('regra.dia', '8', 'task_rules_weekday_check', 'regra: dia 8 da semana'),
  ('regra.fixa', $$'00000000-0000-0000-0000-0000000051b1', true$$, 'aceite',           'regra fixa: ativa e com pessoa'),
  ('regra.fixa', $$null, false$$,                                  'aceite',           'regra fixa: parada e sem pessoa'),
  ('regra.fixa', $$null, true$$,                                   'task_rules_check', 'regra fixa: ativa e sem pessoa'),
  ('rotação.posição', '1', 'aceite',                                 'rotação: lugar livre'),
  ('rotação.posição', '0', 'task_rule_members_rule_id_position_key', 'rotação: duas pessoas no mesmo lugar'),
  ('rotação.posição', '-1', 'task_rule_members_position_check',      'rotação: lugar negativo'),
  ('proposta.fim', $$'2026-12-10'$$, 'aceite',               'proposta: começa e acaba no mesmo dia'),
  ('proposta.fim', $$'2026-12-09'$$, 'luma_proposals_check', 'proposta: acaba antes de começar'),
  -- Despesas, partes e acertos (0005, 0024)
  ('despesa.título', $$repeat('a', 120)$$, 'aceite',                      'despesa: título com 120 letras'),
  ('despesa.título', $$''$$,               'expenses_title_check',        'despesa: título vazio'),
  ('despesa.título', $$repeat('a', 121)$$, 'expenses_title_check',        'despesa: título com 121 letras'),
  ('despesa.valor', '1',                   'aceite',                      'despesa: 1 cêntimo'),
  ('despesa.valor', '100000000',           'aceite',                      'despesa: 100000000 cêntimos (V1)'),
  ('despesa.valor', '0',                   'expenses_amount_cents_check', 'despesa: 0 cêntimos'),
  ('despesa.valor', '100000001',           'expenses_amount_max',         'despesa: 100000001 cêntimos (V1)'),
  ('despesa.moeda', $$'EUR'$$, 'aceite',                'despesa: em euros'),
  ('despesa.moeda', $$'USD'$$, 'expenses_currency_eur', 'despesa: noutra moeda'),
  ('parte.valor', '0',    'aceite',                            'parte: 0 cêntimos, para quem não deve nada'),
  ('parte.valor', '-1',   'expense_shares_amount_cents_check', 'parte: valor negativo'),
  ('parte.peso',  '0.01', 'aceite',                            'parte: peso de uma centésima'),
  ('parte.peso',  '0',    'expense_shares_weight_check',       'parte: peso zero'),
  ('acerto.valor', '1',         'aceite',                         'acerto: 1 cêntimo'),
  ('acerto.valor', '100000000', 'aceite',                         'acerto: 100000000 cêntimos (V1)'),
  ('acerto.valor', '0',         'settlements_amount_cents_check', 'acerto: 0 cêntimos'),
  ('acerto.valor', '100000001', 'settlements_amount_max',         'acerto: 100000001 cêntimos (V1)'),
  ('acerto.para', $$'00000000-0000-0000-0000-0000000051b1'$$, 'aceite',            'acerto: entre duas pessoas'),
  ('acerto.para', $$'00000000-0000-0000-0000-0000000051a1'$$, 'settlements_check', 'acerto: de alguém para si próprio'),
  ('chão',   'null',             'aceite',                          'chão: o de sempre'),
  ('chão',   $$'floor_grass'$$,  'aceite',                          'chão: um da lista'),
  ('chão',   $$'floor_lava'$$,   'zone_styles_floor_key_fkey',      'chão: fora da lista'),
  ('parede', 'null',             'aceite',                          'parede: a cor de sempre'),
  ('parede', $$'wall_ink'$$,     'aceite',                          'parede: uma da lista'),
  ('parede', $$'wall_pink'$$,    'zone_styles_wall_color_key_fkey', 'parede: fora da lista'),
  ('objeto.tipo', $$'sofa_2'$$,  'aceite',                          'objeto: um do catálogo'),
  ('objeto.tipo', $$'piano'$$,   'zone_objects_catalog_key_fkey',   'objeto: fora do catálogo'),
  ('objeto.posição', '0, 1000',  'aceite',                          'objeto: nas duas pontas da divisão'),
  ('objeto.posição', '1001, 0',  'zone_objects_x_check',            'objeto: para lá do lado direito'),
  ('objeto.posição', '-1, 0',    'zone_objects_x_check',            'objeto: para lá do lado esquerdo'),
  ('objeto.posição', '0, 1001',  'zone_objects_y_check',            'objeto: para lá do fundo'),
  ('objeto.rotação', '270',      'aceite',                          'objeto: três quartos de volta'),
  ('objeto.rotação', '360',      'zone_objects_rotation_check',     'objeto: uma volta inteira'),
  ('objeto.rotação', '45',       'zone_objects_rotation_check',     'objeto: torto'),
  ('objeto.cores', $$'{"wood": "color_ivory"}'$$, 'aceite',         'objeto: uma parte pintada'),
  ('objeto.cores', $$'[]'$$,     'zone_objects_colors_check',       'objeto: cores que não vêm por parte'),
  ('planta.tamanho', $$'large'$$, 'aceite',                         'planta: grande'),
  ('planta.tamanho', $$'giant'$$, 'zone_plants_size_check',         'planta: gigante'),
  ('planta.cuidado', $$'water'$$, 'aceite',                         'planta: regada'),
  ('planta.cuidado', 'null',      'aceite',                         'planta: ainda sem cuidados'),
  ('planta.cuidado', $$'burn'$$,  'zone_plants_last_care_check',    'planta: um cuidado que não existe'),
  ('planta.pedras', $$'plant_fern', true$$, 'aceite',                'planta: com pedras brancas'),
  ('planta.pedras', $$'chair', false$$,     'aceite',                'objeto: sem pedras'),
  ('planta.pedras', $$'chair', true$$, 'zone_objects_extras', 'objeto: pedras fora de uma planta'),
  -- Catálogo (0046)
  ('catálogo.objeto', $$'living', 1, 1, 'piano'$$,       'aceite',                      'catálogo: um objeto novo'),
  ('catálogo.objeto', $$'living', 1, 1, 'Piano'$$,       'decor_catalog_key_check',     'catálogo: chave com maiúsculas'),
  ('catálogo.objeto', $$null, 1, 1, 'piano'$$,           'decor_catalog_object_check',  'catálogo: objeto sem categoria'),
  ('catálogo.objeto', $$'living', null, 1, 'piano'$$,    'decor_catalog_object_check',  'catálogo: objeto sem largura'),
  ('catálogo.objeto', $$'plants', 1, 1, 'plant_nova'$$,  'aceite',                      'catálogo: uma planta nova'),
  ('catálogo.objeto', $$'plants', 1, 1, 'cato'$$,        'decor_catalog_plants_check',  'catálogo: uma planta sem plant na chave'),
  ('catálogo.objeto', $$'living', 1, 1, 'plant_sofa'$$,  'decor_catalog_plants_check',  'catálogo: um sofá com chave de planta'),
  ('catálogo.outro',  $$'wall'$$,                        'aceite',                      'catálogo: uma parede nova'),
  ('catálogo.outro',  $$'teto'$$,                        'decor_catalog_kind_check',    'catálogo: um tipo que não existe'),
  ('catálogo.preço',  'false, null',                     'aceite',                      'catálogo: gratuito'),
  ('catálogo.preço',  'true, 50',                        'aceite',                      'catálogo: premium a 50 cêntimos'),
  ('catálogo.preço',  'true, null',                      'aceite',                      'catálogo: premium ainda sem preço'),
  ('catálogo.preço',  'true, 0',                         'decor_catalog_price_check',   'catálogo: premium a zero'),
  ('catálogo.preço',  'false, 50',                       'decor_catalog_price_check',   'catálogo: com preço mas sem o símbolo premium'),
  -- Nomes do catálogo dinâmico (0055)
  ('catálogo.nome', $$null$$,                  'aceite',                     'catálogo: peça sem nome'),
  ('catálogo.nome', $$repeat('a', 60)$$,       'aceite',                     'catálogo: nome com 60 letras'),
  ('catálogo.nome', $$repeat('a', 61)$$,       'decor_catalog_name_pt_check','catálogo: nome com 61 letras'),
  -- Objetivos (0047)
  ('peça.recompensa', 'false, null', 'aceite',                         'recompensa: sem preço'),
  ('peça.recompensa', 'true, null',  'decor_catalog_reward_check',     'recompensa: com o símbolo premium'),
  ('peça.recompensa', 'true, 50',    'decor_catalog_reward_check',     'recompensa: à venda'),
  ('meta.catálogo', $$'nova', 'tasks', 1, 'sofa_2'$$,  'aceite',                    'objetivo: um novo'),
  ('meta.catálogo', $$'Nova', 'tasks', 1, 'sofa_2'$$,  'goal_catalog_key_check',    'objetivo: chave com maiúsculas'),
  ('meta.catálogo', $$'nova', 'horas', 1, 'sofa_2'$$,  'goal_catalog_metric_check', 'objetivo: conta uma coisa que não existe'),
  ('meta.catálogo', $$'nova', 'tasks', 0, 'sofa_2'$$,  'goal_catalog_target_check', 'objetivo: sem nada para fazer'),
  ('meta.catálogo', $$'nova', 'tasks', 1, 'tool_board'$$, 'goal_catalog_reward_key_key', 'objetivo: recompensa de outro objetivo'),
  ('meta.espaço', $$'light_week', 5, 5, now()$$,  'aceite',                      'objetivo do espaço: cumprido'),
  ('meta.espaço', $$'light_week', 5, 5, null$$,   'space_goals_completed_check', 'objetivo do espaço: no fim, mas sem data'),
  ('meta.espaço', $$'light_week', 5, 4, now()$$,  'space_goals_completed_check', 'objetivo do espaço: com data antes do fim'),
  ('meta.espaço', $$'light_week', 5, 6, null$$,   'space_goals_progress_check',  'objetivo do espaço: para lá do fim'),
  ('meta.espaço', $$'light_week', 5, -1, null$$,  'space_goals_progress_check',  'objetivo do espaço: progresso negativo'),
  ('meta.espaço', $$'light_week', 0, 0, now()$$,  'space_goals_target_check',    'objetivo do espaço: sem nada para fazer'),
  ('meta.repetida', $$'full_pantry'$$, 'aceite',                          'objetivo do espaço: dois diferentes'),
  ('meta.repetida', $$'light_week'$$,  'space_goals_space_id_goal_key_key', 'objetivo do espaço: o mesmo duas vezes'),
  -- Animais do espaço (0048)
  ('animal', $$'cao', repeat('a', 40), null$$, 'aceite',                     'animal: nome no limite, sem receita'),
  ('animal', $$'cao', repeat('a', 41), null$$, 'space_animals_name_check',   'animal: nome comprido demais'),
  ('animal', $$'cao', '  ', null$$,            'space_animals_name_check',   'animal: nome só com espaços'),
  ('animal', $$'peixe', 'Bolha', null$$,       'space_animals_species_check', 'animal: nem cão nem gato'),
  ('animal', $$'gato', 'Mia', '{"type": "animal", "species": "gato"}'$$, 'aceite', 'animal: receita de gato num gato'),
  ('animal', $$'gato', 'Mia', '{"type": "animal", "species": "cao"}'$$, 'space_animals_recipe_check', 'animal: receita de cão num gato'),
  ('animal', $$'gato', 'Mia', '{"type": "animal"}'$$, 'space_animals_recipe_check', 'animal: receita sem espécie'),
  ('animal', $$'gato', 'Mia', '[]'$$,          'space_animals_recipe_check', 'animal: receita que não é um objeto'),
  -- Crianças (0049)
  ('criança', $$repeat('a', 40), null$$, 'aceite',                      'criança: nome no limite'),
  ('criança', $$repeat('a', 41), null$$, 'child_profiles_name_check',   'criança: nome comprido demais'),
  ('criança', $$' ', null$$,             'child_profiles_name_check',   'criança: nome só com espaços'),
  ('criança', $$'Rita', '{"type": "pessoa"}'$$, 'aceite',               'criança: avatar de pessoa'),
  ('criança', $$'Rita', '{"type": "animal"}'$$, 'child_profiles_recipe_check', 'criança: avatar de animal'),
  ('criança', $$'Rita', jsonb_build_object('type', 'pessoa', 'x', repeat('a', 4000))$$, 'child_profiles_recipe_check', 'criança: receita enorme'),
  ('criança.tarefa', $$repeat('a', 120), 'todo', null, null$$, 'aceite',                   'tarefa de criança: título no limite'),
  ('criança.tarefa', $$repeat('a', 121), 'todo', null, null$$, 'child_tasks_title_check',  'tarefa de criança: título comprido demais'),
  ('criança.tarefa', $$' ', 'todo', null, null$$,              'child_tasks_title_check',  'tarefa de criança: título só com espaços'),
  ('criança.tarefa', $$'Pôr a mesa', 'perdida', now(), null$$, 'child_tasks_status_check', 'tarefa de criança: estado que não existe'),
  ('criança.tarefa', $$'Pôr a mesa', 'done', null, null$$,     'child_tasks_dates_check',  'tarefa de criança: feita sem data'),
  ('criança.tarefa', $$'Pôr a mesa', 'done', now(), now()$$,   'child_tasks_dates_check',  'tarefa de criança: confirmada sem o dizer'),
  -- Manutenção (0050)
  ('manutenção', $$repeat('a', 120), 0, 1, 'day', 0$$,     'aceite', 'manutenção: tudo no mínimo e título no limite'),
  ('manutenção', $$'Portão', 100, 365, 'month', 90$$,      'aceite', 'manutenção: tudo no máximo'),
  ('manutenção', $$repeat('a', 121), 0, 1, 'day', 0$$,     'maintenance_items_title_check',       'manutenção: título comprido demais'),
  ('manutenção', $$' ', 0, 1, 'day', 0$$,                  'maintenance_items_title_check',       'manutenção: título só com espaços'),
  ('manutenção', $$'Portão', 101, 1, 'day', 0$$,           'maintenance_items_points_check',      'manutenção: 101 pontos'),
  ('manutenção', $$'Portão', 10, 0, 'day', 0$$,            'maintenance_items_every_count_check', 'manutenção: de 0 em 0 dias'),
  ('manutenção', $$'Portão', 10, 366, 'day', 0$$,          'maintenance_items_every_count_check', 'manutenção: intervalo grande demais'),
  ('manutenção', $$'Portão', 10, 1, 'day', 91$$,           'maintenance_items_notice_days_check', 'manutenção: aviso com 91 dias'),
  ('manutenção', $$'Portão', 10, 1, 'year', 0$$,           'maintenance_items_every_unit_check',  'manutenção: uma unidade que não existe'),
  ('manutenção.aviso', $$'rejected'$$, 'aceite',                            'manutenção: uma proposta à espera e outra já revista'),
  ('manutenção.aviso', $$'pending'$$,  'maintenance_proposals_one_pending', 'manutenção: duas propostas à espera'),
  -- Disponibilidade e compras sugeridas (0051, 0052)
  ('disponibilidade', $$'half', null, null$$,                 'aceite',                          'disponibilidade: metade, sem ausência'),
  ('disponibilidade', $$'all', '2026-12-10', '2026-12-10'$$,  'aceite',                          'disponibilidade: ausente um dia'),
  ('disponibilidade', $$'nunca', null, null$$,                'member_availability_level_check', 'disponibilidade: um nível que não existe'),
  ('disponibilidade', $$'all', '2026-12-10', null$$,          'member_availability_away_check',  'disponibilidade: ausência sem fim'),
  ('disponibilidade', $$'all', '2026-12-10', '2026-12-09'$$,  'member_availability_away_check',  'disponibilidade: ausência que acaba antes de começar'),
  ('silenciar', $$repeat('a', 80)$$, 'aceite',                    'compras: nome no limite'),
  ('silenciar', $$repeat('a', 81)$$, 'shopping_mutes_name_check', 'compras: nome comprido demais'),
  -- Desbloqueios e edições (0053)
  ('avatar.premium', 'null', 'aceite',                                 'peça de avatar: ainda sem preço'),
  ('avatar.premium', '0',    'avatar_premium_items_price_cents_check', 'peça de avatar: a zero'),
  ('edição', $$'XPTO'$$, 'aceite',                               'edição: prefixo com maiúsculas'),
  ('edição', $$'AV4'$$,  'special_editions_invite_prefix_check', 'edição: prefixo com um número'),
  ('edição.convite', $$'AVArui2', 'Rui', 'rui@test.pt'$$, 'aceite',                          'convite de edição: dois diferentes'),
  ('edição.convite', $$'avaANA1', 'Rui', 'rui@test.pt'$$, 'edition_invites_code',             'convite de edição: o mesmo código com outras maiúsculas'),
  ('edição.convite', $$'AVArui2', ' ', 'rui@test.pt'$$,   'edition_invites_guest_name_check', 'convite de edição: sem nome'),
  ('edição.convite', $$'AVArui2', 'Rui', 'rui'$$,         'edition_invites_email_check',      'convite de edição: email inválido'),
  -- Pedidos numerados (0044)
  ('despesa.pedido', 'null::uuid',                                      'aceite',                  'despesa: dois pedidos sem número, como na app 1.0'),
  ('despesa.pedido', $$'00000000-0000-0000-0000-0000000051e1'::uuid$$,  'expenses_request_idx',    'despesa: dois pedidos com o mesmo número'),
  ('acerto.pedido',  'null::uuid',                                      'aceite',                  'acerto: dois pedidos sem número, como na app 1.0'),
  ('acerto.pedido',  $$'00000000-0000-0000-0000-0000000051e1'::uuid$$,  'settlements_request_idx', 'acerto: dois pedidos com o mesmo número'),
  ('avatar.tipo', $$'animal'$$,  'aceite',                           'avatar: de um animal'),
  ('avatar.tipo', $$'robô'$$,    'avatars_kind_check',               'avatar: de outra coisa'),
  ('avatar.nome', 'repeat(''a'', 40)', 'aceite',                     'avatar: nome no limite'),
  ('avatar.nome', 'repeat(''a'', 41)', 'avatars_name_check',         'avatar: nome comprido demais'),
  ('avatar.nome', 'null',        'avatars_name_check',               'avatar: animal sem nome'),
  ('avatar.receita', $$'{"type": "animal", "layers": {}}'$$, 'aceite', 'avatar: receita de animal'),
  ('avatar.receita', $$'{"type": "pessoa"}'$$, 'avatars_recipe_check', 'avatar: receita de outro tipo'),
  ('avatar.pessoa', $$'00000000-0000-0000-0000-0000000051b1'$$, 'aceite', 'avatar: um por pessoa'),
  ('avatar.pessoa', $$'00000000-0000-0000-0000-0000000051a1'$$, 'avatars_one_person', 'avatar: dois da mesma pessoa');

select is(pg_temp.limite(replace(m.comando, '%s', l.valor)), l.esperado, l.descricao)
  from limites l join modelos m using (alvo) order by l.n;

-- Nenhuma tentativa deixou rasto
select is((select count(*)::int from tasks where space_id = '00000000-0000-0000-0000-000000005101')
        + (select count(*)::int from expenses where space_id = '00000000-0000-0000-0000-000000005101'),
  2, 'as tentativas aceites foram todas desfeitas');

-- Lista fechada: nenhuma restrição fica por experimentar
select is((select string_agg(c.conrelid::regclass || '.' || c.conname, ', ' order by c.conname)
             from pg_constraint c
            where c.connamespace = 'public'::regnamespace and c.contype = 'c'
              and c.conname::text not in (select esperado from limites)),
  null, 'todas as restrições CHECK têm um valor recusado neste ficheiro');
select is((select string_agg(i.relname, ', ' order by i.relname)
             from pg_index x
             join pg_class i on i.oid = x.indexrelid
             join pg_class t on t.oid = x.indrelid
            where t.relnamespace = 'public'::regnamespace and x.indisunique and not x.indisprimary
              and i.relname::text not in (select esperado from limites)),
  null, 'todas as chaves únicas têm um repetido neste ficheiro');

select * from finish();
rollback;
