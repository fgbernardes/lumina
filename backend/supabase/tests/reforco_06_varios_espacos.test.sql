-- Reforço pré-1.0, parte 6: a mesma pessoa em mais de um espaço.
-- O que é de um espaço nunca conta, aparece ou muda noutro: painéis, saldos,
-- acertos (K1), Luma, convites, posse (R-56), saídas e contas apagadas (R-25).
-- Com um espaço só, uma função que se esquecesse de filtrar pelo espaço
-- passava em todos os testes.
begin;
create extension if not exists pgtap with schema extensions;
select plan(58);

-- Os identificadores escrevem-se com nomes entre chavetas: {ana} vale sempre o
-- mesmo uuid (as letras do nome), e os resultados voltam com os nomes.
create function pg_temp.id(p_nome text) returns uuid language sql immutable as $$
  select rpad(encode(convert_to(p_nome, 'UTF8'), 'hex'), 32, '0')::uuid
$$;
create function pg_temp.com_ids(p_texto text) returns text language plpgsql as $$
declare v text;
begin
  for v in select distinct m[1] from regexp_matches(p_texto, '\{([a-z0-9_]+)\}', 'g') m loop
    p_texto := replace(p_texto, '{' || v || '}', quote_literal(pg_temp.id(v)));
  end loop;
  return p_texto;
end $$;
create function pg_temp.com_nomes(p_texto text) returns text language plpgsql as $$
declare v text; h text;
begin
  for v in select distinct m[1] from regexp_matches(p_texto, '([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})', 'g') m loop
    h := replace(v, '-', '');
    if h ~ '^(3[0-9]|5f|6[1-9a-f]|7[0-9a])+(00)*$' then
      p_texto := replace(p_texto, v, convert_from(rtrim(decode(h, 'hex'), '\x00'::bytea), 'UTF8'));
    end if;
  end loop;
  return p_texto;
end $$;

-- Prepara dados sem sessão, como o servidor
create function pg_temp.prepara(p_sql text) returns void language plpgsql as $$
begin
  execute pg_temp.com_ids(p_sql);
end $$;

-- Corre um comando como a pessoa indicada. Devolve o resultado (ou as linhas
-- mudadas) e, se falhar, o código e a mensagem. Desfaz tudo, a não ser que se
-- peça para o efeito ficar.
create function pg_temp.como(p_quem text, p_sql text, p_fica boolean default false)
returns text language plpgsql as $$
declare v text;
begin
  p_sql := pg_temp.com_ids(p_sql);
  perform set_config('request.jwt.claims',
    json_build_object('role', 'authenticated', 'sub', pg_temp.id(p_quem))::text, true);
  set local role authenticated;
  begin
    if p_sql ~* '^\s*select' then
      execute p_sql into v;
    else
      execute p_sql;
      get diagnostics v = row_count;
    end if;
    if not p_fica then raise exception 'desfaz' using errcode = 'LM001'; end if;
  exception
    when sqlstate 'LM001' then null;
    when others then v := sqlstate || ' ' || sqlerrm;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return pg_temp.com_nomes(v);
end $$;

-- Tudo o que uma saída, uma passagem de posse ou uma conta apagada podem mexer
create function pg_temp.retrato(p_espaco text) returns text language sql as $$
  select pg_temp.com_nomes(string_agg(linha, E'\n' order by linha collate "C")) from (
    select concat_ws(' ', 'membro', user_id, role, relationship) as linha
      from space_members where space_id = pg_temp.id(p_espaco)
    union all
    select concat_ws(' ', 'regra', title, mode, case when active then 'ativa' else 'parada' end, fixed_user_id, rotation_index)
      from task_rules where space_id = pg_temp.id(p_espaco)
    union all
    select concat_ws(' ', 'roda', r.title, m.position, m.user_id)
      from task_rule_members m join task_rules r on r.id = m.rule_id where r.space_id = pg_temp.id(p_espaco)
    union all
    select concat_ws(' ', 'tarefa', title, status, 'de', coalesce(assignee_id::text, 'alguém'))
      from tasks where space_id = pg_temp.id(p_espaco)
    union all
    select concat_ws(' ', 'proposta', p.status, to_char(i.due_at at time zone 'Europe/Lisbon', 'DD/MM'), r.title, i.assignee_id)
      from luma_proposals p left join luma_proposal_items i on i.proposal_id = p.id left join task_rules r on r.id = i.rule_id
     where p.space_id = pg_temp.id(p_espaco)
    union all
    select concat_ws(' ', 'zona', name, coalesce(responsible_user_id::text, 'sem responsável'))
      from zones where space_id = pg_temp.id(p_espaco)
    union all
    select concat_ws(' ', 'convite', token, case when expires_at > now() then 'válido' else 'expirado' end)
      from space_invites where space_id = pg_temp.id(p_espaco)
  ) x
$$;

-- =========================================================================
-- Dados: a Ana é dona da casa e membro da garagem (sem ver despesas nem
-- tarefas dos outros) e da oficina. O Bruno é dono da garagem e da oficina e
-- membro da casa. O Duarte só está na garagem e na oficina, a Iva só na casa.
-- Fabio, Gil, Hugo, Ines e Joel já não estão em lado nenhum: só há contas.
-- =========================================================================
insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.id(n), n || '56@test.pt', jsonb_build_object('display_name', initcap(n))
  from unnest(array['ana', 'bruno', 'carla', 'duarte', 'elsa', 'fabio', 'gil', 'hugo', 'ines', 'iva', 'joel']) n;

select pg_temp.prepara($$
  insert into spaces (id, name, kind, created_by) values
    ({casa}, 'Casa', 'house', {ana}), ({garagem}, 'Garagem', 'garage', {bruno}), ({oficina}, 'Oficina', 'other', {bruno});
  insert into space_members (space_id, user_id, relationship, can_see_expenses, can_see_others_tasks, show_in_ranking, added_by, joined_at) values
    ({casa},    {bruno},  'tenant',    true,  true,  false, {ana},   '2026-03-01'),
    ({casa},    {carla},  'temporary', true,  true,  true,  {ana},   '2026-03-02'),
    ({casa},    {iva},    'other',     true,  true,  false, {bruno}, '2025-01-01'),
    ({garagem}, {duarte}, 'other',     true,  true,  false, null,    '2026-01-01'),
    ({garagem}, {carla},  'tenant',    true,  true,  false, {bruno}, '2026-02-01'),
    ({garagem}, {elsa},   'other',     true,  true,  false, {bruno}, '2026-03-01'),
    ({garagem}, {ana},    'tenant',    false, false, false, null,    '2026-04-01'),
    ({oficina}, {ana},    'tenant',    true,  true,  false, null,    '2026-05-01'),
    ({oficina}, {duarte}, 'other',     true,  true,  false, null,    '2026-06-01');
  update space_members set show_in_ranking = true
   where (space_id, user_id) in (({casa}, {ana}), ({garagem}, {bruno}));

  insert into floorplan_templates (id, space_id, name_key, space_kind) values
    ({modelo_casa}, {casa}, 'modelo56.casa', 'house'), ({modelo_garagem}, {garagem}, 'modelo56.garagem', 'garage');
  insert into floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values
    ({modelo_casa}, 'zona56.casa', 'kitchen', 0, 0, 2, 2), ({modelo_garagem}, 'zona56.garagem', 'garage_bay', 0, 0, 2, 2);
  insert into floorplans (id, space_id) values ({planta_casa}, {casa}), ({planta_garagem}, {garagem});
  insert into zones (id, floorplan_id, space_id, name, x, y, width, height, responsible_user_id) values
    ({cozinha}, {planta_casa},    {casa},    'Cozinha', 0, 0, 2, 2, {bruno}),
    ({sala},    {planta_casa},    {casa},    'Sala',    2, 0, 2, 2, {carla}),
    ({bancada}, {planta_garagem}, {garagem}, 'Bancada', 0, 0, 2, 2, {bruno});

  insert into task_rules (id, space_id, title, recurrence, mode, fixed_user_id) values
    ({lixo},    {casa},    'Lixo',    'daily', 'rotation', null),
    ({regar},   {casa},    'Regar',   'daily', 'fixed',    {bruno}),
    ({varrer},  {garagem}, 'Varrer',  'daily', 'rotation', null),
    ({arrumar}, {garagem}, 'Arrumar', 'daily', 'fixed',    {bruno}),
    ({fechar},  {garagem}, 'Fechar',  'daily', 'fixed',    {duarte});
  insert into task_rule_members (rule_id, user_id, position) values
    ({lixo}, {bruno}, 0), ({lixo}, {carla}, 1), ({varrer}, {bruno}, 0), ({varrer}, {duarte}, 1);
  insert into luma_proposals (id, space_id, period_start, period_end, status) values
    ({aprovada},  {garagem}, '2026-12-01', '2026-12-07', 'approved'),
    ({pendente},  {garagem}, '2026-12-08', '2026-12-08', 'pending'),
    ({pendente2}, {oficina}, '2026-12-08', '2026-12-08', 'pending');
  insert into luma_proposal_items (proposal_id, rule_id, assignee_id, due_at) values
    ({pendente}, {varrer}, {bruno}, '2026-12-08 20:00+00'), ({pendente}, {fechar}, {duarte}, '2026-12-08 20:00+00');

  insert into tasks (space_id, zone_id, title, status, assignee_id, created_by, due_at) values
    ({casa}, {cozinha}, 'Loiça',    'todo',        {ana},   {ana},   now() + interval '1 day'),
    ({casa}, null,      'Contas',   'in_progress', {ana},   {ana},   now() - interval '1 day'),
    ({casa}, null,      'Correio',  'done',        {ana},   {ana},   now() - interval '1 day'),
    ({casa}, {cozinha}, 'Forno',    'cancelled',   {ana},   {ana},   now() + interval '1 day'),
    ({casa}, {cozinha}, 'Fogão',    'todo',        {bruno}, {bruno}, now() + interval '1 day'),
    ({casa}, null,      'Estendal', 'todo',        {bruno}, {bruno}, now() - interval '1 day'),
    ({casa}, null,      'Janelas',  'done',        {bruno}, {bruno}, null),
    ({garagem}, {bancada}, 'Pneus',   'todo',        {ana},    {bruno}, now() + interval '1 day'),
    ({garagem}, {bancada}, 'Óleo',    'todo',        {ana},    {bruno}, null),
    ({garagem}, {bancada}, 'Travões', 'todo',        null,     {ana},   null),
    ({garagem}, {bancada}, 'Luzes',   'todo',        {bruno},  {bruno}, null),
    ({garagem}, null,      'Seguro',  'in_progress', {ana},    {bruno}, now() - interval '1 day'),
    ({garagem}, null,      'Selo',    'todo',        null,     {ana},   null),
    ({garagem}, null,      'Portão',  'todo',        {duarte}, {bruno}, null),
    ({garagem}, null,      'Chaves',  'done',        {bruno},  {bruno}, null);
  insert into tasks (id, space_id, title, created_by) values ({mesa}, {casa}, 'Mesa', {iva});

  insert into points_events (space_id, user_id, reason, points, note) values
    ({casa}, {ana}, 'manual_adjust', 10, 'casa'), ({casa}, {bruno}, 'manual_adjust', 20, 'casa'),
    ({garagem}, {ana}, 'manual_adjust', 7, 'garagem'), ({garagem}, {bruno}, 'manual_adjust', 4, 'garagem');
  insert into shopping_items (space_id, name, status, added_by) values
    ({casa}, 'Leite', 'needed', {ana}), ({casa}, 'Arroz', 'needed', {ana}), ({casa}, 'Sal', 'bought', {ana}),
    ({casa}, 'Velas', 'needed', {bruno}), ({garagem}, 'Parafusos', 'needed', {ana}), ({garagem}, 'Cola', 'needed', {bruno});

  insert into expenses (id, space_id, title, amount_cents, paid_by) values
    ({renda}, {casa}, 'Renda', 1000, {ana}), ({luz}, {casa}, 'Luz', 900, {bruno}),
    ({obras}, {casa}, 'Obras', 800, {hugo}), ({gas}, {casa}, 'Gás', 500, {bruno}),
    ({tinta}, {garagem}, 'Tinta', 2000, {ana}), ({vidro}, {garagem}, 'Vidro', 700, {fabio}),
    ({cabos}, {garagem}, 'Cabos', 100, {bruno});
  insert into expense_shares (expense_id, space_id, user_id, amount_cents) values
    ({renda}, {casa}, {ana}, 400), ({renda}, {casa}, {elsa}, 600),
    ({luz}, {casa}, {ana}, 300), ({luz}, {casa}, {bruno}, 300), ({luz}, {casa}, {carla}, 300),
    ({obras}, {casa}, {bruno}, 800), ({gas}, {casa}, {gil}, 500),
    ({tinta}, {garagem}, {ana}, 500), ({tinta}, {garagem}, {fabio}, 1500),
    ({vidro}, {garagem}, {ana}, 700),
    ({cabos}, {garagem}, {ana}, 40), ({cabos}, {garagem}, {fabio}, 60);
  insert into settlements (space_id, from_user, to_user, amount_cents) values
    ({casa}, {ana}, {bruno}, 50), ({casa}, {bruno}, {ana}, 20), ({casa}, {bruno}, {ines}, 10), ({casa}, {joel}, {bruno}, 15),
    ({garagem}, {ana}, {fabio}, 30), ({garagem}, {fabio}, {ana}, 5);

  insert into space_invites (space_id, token, invited_by) values
    ({casa}, 'codigo-casa', {ana}), ({garagem}, 'codigo-garagem', {bruno});
$$);

-- =========================================================================
-- 1. Painéis e saldos: cada espaço só soma o que é dele
-- =========================================================================
select is(pg_temp.como('ana', $$ select my_dashboard({casa}) $$)::jsonb,
  '{"open_tasks": 2, "due_soon": 1, "overdue": 1, "points": 10, "balance_cents": 330, "my_shopping_needed": 2}',
  'O meu dia da Ana na casa: só tarefas dela, por fazer, com as contas da casa');
select is(pg_temp.como('ana', $$ select my_dashboard({garagem}) $$)::jsonb,
  '{"open_tasks": 3, "due_soon": 1, "overdue": 1, "points": 7, "balance_cents": 785, "my_shopping_needed": 1}',
  'O meu dia da Ana na garagem: outros números');
select is(pg_temp.como('ana', $$ select space_dashboard({casa}) $$)::jsonb,
  '{"zones": [{"zone_id": "cozinha", "name": "Cozinha", "todo": 2, "in_progress": 0, "done": 0, "cancelled": 1},
              {"zone_id": "sala", "name": "Sala", "todo": 0, "in_progress": 0, "done": 0, "cancelled": 0},
              {"zone_id": null, "name": null, "todo": 2, "in_progress": 1, "done": 2, "cancelled": 0}],
    "shopping_needed": 3, "points_total": 10,
    "ranking": [{"user_id": "ana", "display_name": "Ana", "total": 10}, {"user_id": "carla", "display_name": "Carla", "total": 0}],
    "balances": [{"user_id": "ana", "display_name": "Ana", "balance_cents": 330},
                 {"user_id": "bruno", "display_name": "Bruno", "balance_cents": 265},
                 {"user_id": "carla", "display_name": "Carla", "balance_cents": -300},
                 {"user_id": "elsa", "display_name": "Elsa", "balance_cents": -600},
                 {"user_id": "gil", "display_name": "Gil", "balance_cents": -500},
                 {"user_id": "hugo", "display_name": "Hugo", "balance_cents": 800},
                 {"user_id": "ines", "display_name": "Ines", "balance_cents": -10},
                 {"user_id": "joel", "display_name": "Joel", "balance_cents": 15}]}',
  'O nosso espaço na casa: a Ana, admin, vê as tarefas de todos e o ranking de quem o partilha aqui');
select is(pg_temp.como('ana', $$ select space_dashboard({garagem}) $$)::jsonb,
  '{"zones": [{"zone_id": "bancada", "name": "Bancada", "todo": 3, "in_progress": 0, "done": 0, "cancelled": 0},
              {"zone_id": null, "name": null, "todo": 1, "in_progress": 1, "done": 0, "cancelled": 0}],
    "shopping_needed": 2, "points_total": 4,
    "ranking": [{"user_id": "bruno", "display_name": "Bruno", "total": 4}], "balances": null}',
  'na garagem a Ana só vê o que lhe deram ou que criou, sem saldos, mesmo sendo admin da casa');

-- K1: acerta contas com quem saiu deste espaço, e só com esses
select is(pg_temp.como('ana', $$ select string_agg(display_name, ', ' order by id) from settlement_people({casa}) $$),
  'Elsa', 'na casa a Ana só acerta com a Elsa, que saiu da casa mas continua na garagem');
select is(pg_temp.como('ana', $$ select string_agg(display_name, ', ' order by id) from settlement_people({garagem}) $$),
  'Fabio', 'na garagem a Ana só acerta com o Fabio');

create temp table pertence (n int generated always as identity, espaco text, pessoa text, esperado text, porque text) on commit drop;
insert into pertence (espaco, pessoa, esperado, porque) values
  ('casa',    'carla',  'true',  'é membro'),
  ('casa',    'hugo',   'true',  'pagou uma despesa'),
  ('casa',    'gil',    'true',  'teve parte numa despesa'),
  ('casa',    'joel',   'true',  'fez um acerto'),
  ('casa',    'ines',   'true',  'recebeu um acerto'),
  ('casa',    'duarte', 'false', 'só está na garagem'),
  ('casa',    'fabio',  'false', 'só tem contas na garagem'),
  ('garagem', 'fabio',  'true',  'tem contas na garagem');
select is(pg_temp.como('ana', format('select belongs_or_belonged({%s}, {%s})', espaco, pessoa)), esperado,
  format('contas de %s: %s %s', espaco, initcap(pessoa), porque)) from pertence order by n;

-- =========================================================================
-- 2. Pessoas e coisas de outro espaço não entram neste
-- =========================================================================
create temp table estranhos (n int generated always as identity, quem text, comando text, esperado text, descricao text) on commit drop;
insert into estranhos (quem, comando, esperado, descricao) values
  ('ana', $$select create_expense({casa}, 'Pão', 100, {ana}, 'equal', jsonb_build_array(jsonb_build_object('user_id', {ana}), jsonb_build_object('user_id', {duarte}))) is not null$$,
    'P0001 Todos os envolvidos têm de ser membros', 'numa despesa da casa não entra quem só está na garagem'),
  ('ana', $$select create_expense({casa}, 'Pão', 100, {duarte}, 'equal', jsonb_build_array(jsonb_build_object('user_id', {ana}))) is not null$$,
    'P0001 Todos os envolvidos têm de ser membros', 'uma despesa da casa não foi paga por quem só está na garagem'),
  ('ana', $$select create_expense({garagem}, 'Pão', 100, {duarte}, 'equal', jsonb_build_array(jsonb_build_object('user_id', {ana}), jsonb_build_object('user_id', {duarte}))) is not null$$,
    'true', 'na garagem a mesma despesa entra'),
  ('ana', $$select adjust_points({casa}, {duarte}, 5, 'ajuda')$$,
    '42501 Só se ajustam pontos de membros do espaço', 'na casa não se dão pontos a quem só está na garagem'),
  ('ana', $$insert into tasks (space_id, title, assignee_id) values ({casa}, 'X', {duarte})$$,
    'P0001 Responsável/executor tem de ser membro do espaço', 'uma tarefa da casa não vai para quem só está na garagem'),
  ('ana', $$insert into tasks (space_id, title, status, executed_by) values ({casa}, 'X', 'done', {duarte})$$,
    'P0001 Responsável/executor tem de ser membro do espaço', 'uma tarefa da casa não foi feita por quem só está na garagem'),
  ('ana', $$insert into tasks (space_id, title, zone_id) values ({casa}, 'X', {bancada})$$,
    'P0001 Zona não pertence ao espaço', 'uma tarefa da casa não fica numa divisão da garagem'),
  ('ana', $$insert into tasks (space_id, title, rule_id) values ({casa}, 'X', {varrer})$$,
    '22023 A regra não pertence ao espaço', 'uma tarefa da casa não vem de uma regra da garagem'),
  ('ana', $$insert into tasks (space_id, title, zone_id, rule_id, assignee_id) values ({casa}, 'X', {sala}, {lixo}, {carla})$$,
    '1', 'com pessoa, divisão e regra da casa, a tarefa entra'),
  ('ana', $$update task_rules set fixed_user_id = {duarte} where id = {regar}$$,
    'P0001 O responsável fixo tem de ser membro do espaço', 'uma regra da casa não fica com quem só está na garagem'),
  ('ana', $$update task_rules set zone_id = {bancada} where id = {regar}$$,
    'P0001 Zona não pertence ao espaço', 'uma regra da casa não fica numa divisão da garagem'),
  ('ana', $$update zones set responsible_user_id = {duarte} where id = {sala}$$,
    'P0001 O responsável tem de ser membro do espaço', 'uma divisão da casa não fica com quem só está na garagem'),
  ('ana', $$insert into task_supplies (task_id, space_id, name) values ({mesa}, {garagem}, 'Cera')$$,
    'P0001 Item e tarefa pertencem a espaços diferentes', 'um material não fica noutro espaço que não o da tarefa'),
  ('ana', $$select apply_floorplan_template({casa}, {modelo_garagem}) is not null$$,
    'P0001 Template inválido', 'a casa não usa um modelo da garagem'),
  ('ana', $$select apply_floorplan_template({casa}, {nenhum}) is not null$$,
    'P0001 Template inválido', 'a casa não usa um modelo que não existe'),
  ('ana', $$select apply_floorplan_template({casa}, {modelo_casa}) is not null$$,
    'true', 'a casa usa o modelo dela'),
  ('ana', $$select replace_task_rule_members({varrer}, '{}')$$,
    '42501 Só admins mudam quem entra na rotação', 'ser admin da casa não chega para mexer numa rotação da garagem'),
  ('ana', $$select luma_reject({pendente})$$,
    'P0001 Proposta inválida ou sem permissão', 'ser admin da casa não chega para rejeitar uma proposta da garagem'),
  ('ana', $$select transfer_ownership({garagem}, {duarte})$$,
    '42501 Só o dono passa a posse do espaço', 'ser dona da casa não chega para passar a posse da garagem'),
  ('ana', $$select transfer_ownership({casa}, {duarte})$$,
    '22023 O novo dono tem de ser membro do espaço', 'a casa não passa para quem só está na garagem'),
  ('joel', $$select accept_invite('codigo-que-nao-existe')$$,
    'P0001 Convite inválido ou expirado', 'um código inventado não entra, mesmo havendo convites válidos'),
  ('joel', $$select accept_invite('codigo-casa')$$,
    'casa', 'o código da casa entra na casa');
select is(pg_temp.como(quem, comando), esperado, descricao) from estranhos order by n;

-- Um convite antigo de quem já só é membro da casa, mas manda na garagem
savepoint convite;
select pg_temp.prepara($$ insert into space_invites (space_id, token, invited_by) values ({casa}, 'codigo-antigo', {bruno}) $$);
select is(pg_temp.como('joel', $$select accept_invite('codigo-antigo')$$),
  'P0001 Convite inválido ou expirado', 'um convite para a casa só vale se quem convidou ainda for admin da casa');
rollback to savepoint convite;

-- =========================================================================
-- 3. Luma: propor, aprovar e rejeitar num espaço não mexe nos outros
-- =========================================================================
select is(pg_temp.como('ana', $$ select luma_propose({casa}, '2026-12-01', '2026-12-02') is not null $$, true),
  'true', 'as propostas da garagem, pendente e aprovada, não travam a da casa');
select is((select pg_temp.com_nomes(string_agg(format('%s %s %s', to_char(i.due_at at time zone 'Europe/Lisbon', 'DD/MM HH24:MI'), r.title, i.assignee_id), ', ' order by i.due_at, r.title))
             from luma_proposals p join luma_proposal_items i on i.proposal_id = p.id join task_rules r on r.id = i.rule_id
            where p.space_id = pg_temp.id('casa')),
  '01/12 20:00 Lixo bruno, 01/12 20:00 Regar bruno, 02/12 20:00 Lixo carla, 02/12 20:00 Regar bruno',
  'a proposta da casa só tem regras da casa');

create temp table antes on commit drop as
  select e as espaco, pg_temp.retrato(e) as retrato from unnest(array['casa', 'garagem', 'oficina']) e;

savepoint aprovar;
-- Um item de quem não é da casa: não devia existir, e aprovar não lhe dá tarefa
select pg_temp.prepara($$ insert into luma_proposal_items (proposal_id, rule_id, assignee_id, due_at)
  select id, {lixo}, {duarte}, '2026-12-02 20:00+00' from luma_proposals where space_id = {casa} $$);
select is(pg_temp.como('ana', $$ select luma_approve((select id from luma_proposals where space_id = {casa})) $$, true),
  '4', 'aprovar a proposta da casa cria as quatro tarefas de quem lá vive');
select is((select string_agg(format('%s %s', title, rotation_index), ', ' order by title) from task_rules
            where space_id in (pg_temp.id('casa'), pg_temp.id('garagem'))),
  'Arrumar 0, Fechar 0, Lixo 2, Regar 0, Varrer 0', 'só avança a rotação da casa, e só pelas tarefas criadas');
rollback to savepoint aprovar;

savepoint rejeitar;
select is(pg_temp.como('bruno', $$ select luma_reject({pendente}) $$, true), '', 'o Bruno rejeita a proposta da garagem');
select is((select pg_temp.com_nomes(string_agg(format('%s %s', id, status), ', ' order by id)) from luma_proposals
            where id in (pg_temp.id('aprovada'), pg_temp.id('pendente'), pg_temp.id('pendente2'))),
  'aprovada approved, pendente rejected, pendente2 pending', 'a da oficina continua pendente');
rollback to savepoint rejeitar;

-- =========================================================================
-- 4. Sair de um espaço não mexe nos outros
-- =========================================================================
savepoint sair;
select pg_temp.prepara($$ update space_members set role = 'admin' where space_id = {casa} and user_id = {bruno} $$);
select is(pg_temp.como('bruno', $$ delete from space_members where space_id = {casa} and user_id = {bruno} $$, true),
  '1', 'o Bruno, admin da casa, sai');
select is(pg_temp.retrato('casa'), $$convite codigo-casa expirado
membro ana admin owner
membro carla member temporary
membro iva member other
proposta pending 02/12 Lixo carla
regra Lixo rotation ativa 0
regra Regar fixed parada 0
roda Lixo 1 carla
tarefa Contas in_progress de ana
tarefa Correio done de ana
tarefa Estendal todo de alguém
tarefa Fogão todo de alguém
tarefa Forno cancelled de ana
tarefa Janelas done de bruno
tarefa Loiça todo de ana
tarefa Mesa todo de alguém
zona Cozinha sem responsável
zona Sala carla$$, 'na casa solta o que tinha por fazer e fica o que já fez');
select is(pg_temp.retrato('garagem'), (select retrato from antes where espaco = 'garagem'), 'na garagem fica tudo igual');
rollback to savepoint sair;

-- Sem outro admin na casa, haver um na garagem não conta
select is(pg_temp.como('ana', $$ delete from space_members where space_id = {casa} and user_id = {ana} $$),
  'P0001 O espaço precisa de pelo menos um admin', 'a Ana, única admin da casa, não sai');

-- =========================================================================
-- 5. R-56: passar a posse mexe em duas pessoas, num espaço só
-- =========================================================================
savepoint posse;
select is(pg_temp.como('ana', $$ select transfer_ownership({casa}, {carla}) $$, true), '', 'a Ana passa a casa à Carla');
select is((select pg_temp.com_nomes(string_agg(format('%s %s %s', user_id, role, relationship), ', ' order by user_id))
             from space_members where space_id = pg_temp.id('casa')),
  'ana admin other, bruno member tenant, carla admin owner, iva member other', 'na casa só mudam a Ana e a Carla');
select is(pg_temp.retrato('garagem'), (select retrato from antes where espaco = 'garagem'), 'na garagem a Carla e a Ana ficam como estavam');
select is(coalesce(current_setting('lumina.owner_handover', true), ''), '', 'a janela que deixa mexer na posse fica fechada');
rollback to savepoint posse;

-- =========================================================================
-- 6. R-25: apagar a conta de quem é dono de dois espaços e membro de outro
-- =========================================================================
savepoint conta;
select is(pg_temp.como('bruno', $$ select delete_my_account() $$, true), '', 'o Bruno apaga a conta');
select is((select pg_temp.com_nomes(string_agg(format('%s %s %s', user_id, role, relationship), ', ' order by user_id))
             from space_members where space_id = pg_temp.id('garagem')),
  'ana member tenant, carla admin owner, duarte member other, elsa member other',
  'a garagem passa para a Carla, a primeira que ele lá juntou, e mais ninguém muda');
select is((select pg_temp.com_nomes(string_agg(format('%s %s %s', user_id, role, relationship), ', ' order by user_id))
             from space_members where space_id = pg_temp.id('oficina')),
  'ana admin owner, duarte member other', 'a oficina passa para a Ana, a mais antiga da oficina');
select is((select pg_temp.com_nomes(string_agg(format('%s %s %s', user_id, role, relationship), ', ' order by user_id))
             from space_members where space_id = pg_temp.id('casa')),
  'ana admin owner, carla member temporary, iva member other', 'na casa a Carla continua a ser só membro');
select is((select string_agg(format('%s %s', title, active), ', ' order by title) from task_rules where space_id = pg_temp.id('garagem')),
  'Arrumar f, Fechar t, Varrer t', 'só para a regra fixa dele: a do Duarte continua ativa');
select is(coalesce(current_setting('lumina.owner_handover', true), ''), '', 'a janela que deixa mexer na posse fica fechada');
rollback to savepoint conta;

-- Esta fica para o fim: o rollback anterior faz recuar o contador do pgTAP
select is(pg_temp.retrato('casa'), (select retrato from antes where espaco = 'casa'), 'no fim de cada ensaio a casa volta ao que era');

select * from finish();
rollback;
