-- Reforço pré-1.0, parte 7: as condições e os limites das regras do dia a dia.
-- Cada teste fica em cima da fronteira (o último valor que passa e o primeiro
-- que já não passa) ou tira uma condição de cada vez: Luma, tarefas (W3-A),
-- confirmação (B1), pontos, painel, rateio e compras (J6/R-10).
begin;
create extension if not exists pgtap with schema extensions;
select plan(56);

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

-- =========================================================================
-- Dados: a Ana é dona e admin. O Bruno e a Eva são membros. A Carla é membro
-- sem ver as tarefas dos outros. O Duarte acabou de chegar.
-- =========================================================================
insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.id(n), n || '57@test.pt', jsonb_build_object('display_name', initcap(n))
  from unnest(array['ana', 'bruno', 'carla', 'duarte', 'eva']) n;

select pg_temp.prepara($$
  insert into spaces (id, name, created_by) values ({casa}, 'Casa', {ana});
  insert into space_members (space_id, user_id, can_see_others_tasks) values
    ({casa}, {bruno}, true), ({casa}, {carla}, false), ({casa}, {duarte}, true), ({casa}, {eva}, true);

  insert into task_rules (id, space_id, title, recurrence, mode, fixed_user_id, active) values
    ({semanal}, {casa}, 'Semanal', 'weekly',  'fixed',    {ana}, true),
    ({mensal},  {casa}, 'Mensal',  'monthly', 'fixed',    {ana}, true),
    ({parada},  {casa}, 'Parada',  'daily',   'fixed',    {ana}, false),
    ({roda},    {casa}, 'Roda',    'monthly', 'rotation', null,  true);
  insert into luma_proposals (id, space_id, period_start, period_end, status) values
    ({aprovada}, {casa}, '2026-12-10', '2026-12-20', 'approved');

  insert into tasks (id, space_id, title, status, points, created_by, assignee_id, executed_by, due_at) values
    ({delegada},  {casa}, 'Delegada',    'todo', 10, {bruno}, {carla}, null,    null),
    ({feita},     {casa}, 'Feita',       'done', 10, {bruno}, {carla}, {carla}, null),
    ({minha},     {casa}, 'Minha',       'todo', 10, {bruno}, {bruno}, null,    now() + interval '1 day'),
    ({acabada},   {casa}, 'Acabada',     'done', 10, {bruno}, {bruno}, {bruno}, now() + interval '1 day'),
    ({mesmo},     {casa}, 'Mesmo agora', 'todo', 10, {bruno}, {bruno}, null,    now()),
    ({passou},    {casa}, 'Já passou',   'todo', 10, {bruno}, {bruno}, null,    now() - interval '1 second'),

    ({a_horas},   {casa}, 'A horas',     'done', 11, {ana},   null,    {bruno}, now()),
    ({tarde},     {casa}, 'Tarde',       'done', 11, {ana},   null,    {bruno}, now() - interval '1 second'),
    ({sem_prazo}, {casa}, 'Sem prazo',   'done', 11, {ana},   null,    {bruno}, null),

    ({criei},     {casa}, 'Criei',       'done', 10, {carla}, {bruno}, {bruno}, null),
    ({deram},     {casa}, 'Deram-me',    'done', 10, {ana},   {carla}, {ana},   null),
    ({alheia},    {casa}, 'Alheia',      'done', 10, {ana},   {bruno}, {bruno}, null),
    ({solta},     {casa}, 'Solta',       'done', 10, {ana},   null,    {bruno}, null),

    ({zero},      {casa}, 'Zero',        'done', 0,  {ana},   null,    {bruno}, null),
    ({um},        {casa}, 'Um',          'done', 1,  {ana},   null,    {bruno}, null),

    ({agora},     {casa}, 'Agora',       'todo', 10, {ana},   {eva},   null,    now()),
    ({quase48},   {casa}, 'Quase 48 h',  'todo', 10, {ana},   {eva},   null,    now() + interval '48 hours' - interval '1 microsecond'),
    ({certo48},   {casa}, '48 h certas', 'todo', 10, {ana},   {eva},   null,    now() + interval '48 hours'),
    ({atraso},    {casa}, 'Um instante', 'todo', 10, {ana},   {eva},   null,    now() - interval '1 microsecond');
  -- Confirmada antes de haver pontos lançados
  insert into tasks (id, space_id, title, status, executed_by, verified_by, verified_at) values
    ({sem_pontos}, {casa}, 'Sem pontos lançados', 'done', {bruno}, {ana}, now());

  insert into shopping_items (id, space_id, name, added_by) values
    ({leite}, {casa}, 'Leite', {ana}), ({cera}, {casa}, 'Cera', {bruno});
$$);

create temp table casos (n int generated always as identity, bloco text, quem text, comando text, esperado text, descricao text) on commit drop;
insert into casos (bloco, quem, comando, esperado, descricao) values
-- =========================================================================
-- 1. Luma: o período de uma proposta
-- =========================================================================
  ('luma', 'ana', $$select luma_propose({casa}, null, '2027-01-07') is not null$$,
    '22023 O período de uma proposta vai de 1 a 31 dias', 'uma proposta precisa de primeiro dia'),
  ('luma', 'ana', $$select luma_propose({casa}, '2027-01-07', null) is not null$$,
    '22023 O período de uma proposta vai de 1 a 31 dias', 'uma proposta precisa de último dia'),
  ('luma', 'ana', $$select luma_propose({casa}, '2027-01-07', '2027-01-06') is not null$$,
    '22023 O período de uma proposta vai de 1 a 31 dias', 'uma proposta não acaba antes de começar'),
  ('luma', 'ana', $$select luma_propose({casa}, '2027-01-07', '2027-01-07') is not null$$,
    'true', 'uma proposta de 1 dia passa'),
  ('luma', 'ana', $$select luma_propose({casa}, '2027-01-01', '2027-01-31') is not null$$,
    'true', 'uma proposta de 31 dias passa'),
  ('luma', 'ana', $$select luma_propose({casa}, '2027-01-01', '2027-02-01') is not null$$,
    '22023 O período de uma proposta vai de 1 a 31 dias', 'uma proposta de 32 dias já não passa'),
  ('luma', 'ana', $$select luma_propose({casa}, '2026-12-05', '2026-12-09') is not null$$,
    'true', 'uma proposta pode acabar na véspera de outra aprovada'),
  ('luma', 'ana', $$select luma_propose({casa}, '2026-12-05', '2026-12-10') is not null$$,
    '23505 O período sobrepõe-se a uma proposta já aprovada', 'uma proposta não acaba no primeiro dia de outra aprovada'),
  ('luma', 'ana', $$select luma_propose({casa}, '2026-12-20', '2026-12-25') is not null$$,
    '23505 O período sobrepõe-se a uma proposta já aprovada', 'uma proposta não começa no último dia de outra aprovada'),
  ('luma', 'ana', $$select luma_propose({casa}, '2026-12-21', '2026-12-25') is not null$$,
    'true', 'uma proposta pode começar no dia a seguir a outra aprovada'),
  ('luma', 'ana', $$select luma_reject({aprovada})$$,
    'P0001 Proposta inválida ou sem permissão', 'uma proposta já aprovada não se rejeita'),
  ('luma', 'bruno', $$select replace_task_rule_members({roda}, '{}')$$,
    '42501 Só admins mudam quem entra na rotação', 'um membro não esvazia uma rotação'),

-- =========================================================================
-- 2. Tarefas: o que quem a criou ainda pode mudar (W3-A)
-- =========================================================================
  ('tarefas', 'bruno', $$update tasks set title = 'Outra' where id = {delegada}$$,
    '1', 'quem criou muda o título de uma tarefa entregue a outra pessoa'),
  ('tarefas', 'bruno', $$update tasks set status = 'done' where id = {delegada}$$,
    '42501 Só o responsável conclui esta tarefa', 'mas não a conclui por ela'),
  ('tarefas', 'bruno', $$update tasks set title = 'Outra' where id = {feita}$$,
    '1', 'quem criou corrige o título depois de feita, enquanto não está confirmada'),
  ('tarefas', 'bruno', $$update tasks set status = 'done', due_at = now() + interval '2 days' where id = {minha}$$,
    '42501 O prazo não muda numa tarefa concluída', 'não se conclui e muda o prazo ao mesmo tempo'),
  ('tarefas', 'bruno', $$update tasks set status = 'done' where id = {minha}$$,
    '1', 'concluir sem mexer no prazo passa'),
  ('tarefas', 'bruno', $$update tasks set status = 'todo', due_at = now() + interval '2 days' where id = {acabada}$$,
    '42501 O prazo não muda numa tarefa concluída', 'não se reabre e muda o prazo ao mesmo tempo'),
  ('tarefas', 'bruno', $$update tasks set status = 'todo' where id = {acabada}$$,
    '1', 'reabrir sem mexer no prazo passa'),
  ('tarefas', 'bruno', $$update tasks set due_at = now() + interval '1 day' where id = {mesmo}$$,
    '1', 'um prazo que é mesmo agora ainda se muda'),
  ('tarefas', 'bruno', $$update tasks set due_at = now() + interval '1 day' where id = {passou}$$,
    '42501 Só o admin muda um prazo que já passou', 'um segundo depois já só o admin o muda'),
  ('tarefas', 'ana', $$insert into tasks (space_id, title, verified_by) values ({casa}, 'X', {ana})$$,
    '42501 A confirmação de uma tarefa não se escreve ao criar', 'nem o admin cria uma tarefa com quem a confirmou'),
  ('tarefas', 'bruno', $$insert into tasks (space_id, title, points) values ({casa}, 'X', 0)$$,
    '1', 'um membro cria uma tarefa com 0 pontos'),
  ('tarefas', 'bruno', $$insert into tasks (space_id, title, points) values ({casa}, 'X', 1)$$,
    '42501 Só admins escolhem os pontos de uma tarefa', 'um membro não dá nem 1 ponto à tarefa que cria'),
  ('tarefas', 'bruno', $$insert into tasks (space_id, title, rule_id) values ({casa}, 'X', {semanal})$$,
    '42501 Só a Luma liga uma tarefa a uma regra', 'um membro não liga a tarefa que cria a uma regra'),

-- =========================================================================
-- 3. Pontos: o acerto manual vai de -10000 a 10000, sem o zero
-- =========================================================================
  ('pontos', 'ana', $$select adjust_points({casa}, {bruno}, 10000, 'n')$$, '', 'um acerto de 10000 passa'),
  ('pontos', 'ana', $$select adjust_points({casa}, {bruno}, 10001, 'n')$$,
    '22023 O ajuste tem de estar entre -10000 e 10000 e não pode ser 0', 'um acerto de 10001 não passa'),
  ('pontos', 'ana', $$select adjust_points({casa}, {bruno}, -10000, 'n')$$, '', 'um acerto de -10000 passa'),
  ('pontos', 'ana', $$select adjust_points({casa}, {bruno}, -10001, 'n')$$,
    '22023 O ajuste tem de estar entre -10000 e 10000 e não pode ser 0', 'um acerto de -10001 não passa'),
  ('pontos', 'ana', $$select adjust_points({casa}, {bruno}, null, 'n')$$,
    '22023 O ajuste tem de estar entre -10000 e 10000 e não pode ser 0', 'um acerto sem pontos não passa'),

-- =========================================================================
-- 4. Compras: um item novo nasce por comprar (J6/R-10)
-- =========================================================================
  ('compras', 'bruno', $$insert into shopping_items (space_id, name, bought_at) values ({casa}, 'X', now())$$,
    '22023 Um item de compras novo nasce sempre por comprar', 'um item novo não traz data de compra'),
  ('compras', 'bruno', $$insert into shopping_items (space_id, name, bought_by) values ({casa}, 'X', {bruno})$$,
    '22023 Um item de compras novo nasce sempre por comprar', 'um item novo não traz comprador'),

-- =========================================================================
-- 5. Rateio: o peso conta mesmo quando a divisão é por igual
-- =========================================================================
  ('rateio', 'ana', $$select create_expense({casa}, 'X', 100, {ana}, 'equal', jsonb_build_array(
      jsonb_build_object('user_id', {ana}), jsonb_build_object('user_id', {bruno}, 'weight', 1000000))) is not null$$,
    '22023 O peso do rateio tem de estar entre 0,01 e 999999,99 com até 2 casas decimais',
    'um peso que não cabe na tabela é recusado também na divisão por igual');

select is(pg_temp.como(quem, comando), esperado, descricao) from casos order by n;

-- =========================================================================
-- 6. Luma: que dias calham a cada regra, e a ordem da rotação
-- =========================================================================
savepoint luma;
select is(pg_temp.como('ana', $$ select replace_task_rule_members({roda}, array[{bruno}, {ana}]::uuid[]) $$, true),
  '', 'a Ana põe o Bruno e ela própria na rotação, por esta ordem');
select is((select pg_temp.com_nomes(string_agg(position || ' ' || user_id, ', ' order by position)) from task_rule_members
            where rule_id = pg_temp.id('roda')), '0 bruno, 1 ana', 'a rotação começa a contar no zero');
select is(pg_temp.como('ana', $$ select luma_propose({casa}, '2026-12-28', '2027-01-04') is not null $$, true),
  'true', 'a Ana pede uma proposta que apanha a passagem de ano');
select is((select pg_temp.com_nomes(string_agg(format('%s %s %s', to_char(i.due_at at time zone 'Europe/Lisbon', 'DD/MM'), r.title, i.assignee_id), ', ' order by i.due_at, r.title))
             from luma_proposal_items i join task_rules r on r.id = i.rule_id join luma_proposals p on p.id = i.proposal_id
            where p.space_id = pg_temp.id('casa')),
  '28/12 Semanal ana, 01/01 Mensal ana, 01/01 Roda bruno, 04/01 Semanal ana',
  'sem dia escolhido a semanal calha à segunda, a mensal ao dia 1, e a regra parada não entra');
rollback to savepoint luma;

-- =========================================================================
-- 7. Confirmar: quem pode e quantos pontos dá (B1)
-- =========================================================================
select is(pg_temp.como('carla', $$ select verify_task({criei}) $$), '', 'a Carla confirma uma tarefa que criou e outra pessoa fez');
select is(pg_temp.como('carla', $$ select verify_task({deram}) $$), '', 'a Carla confirma uma tarefa dela que o admin fez por ela');
select is(pg_temp.como('carla', $$ select verify_task({alheia}) $$),
  '42501 Não podes confirmar uma tarefa que não vês', 'a Carla não confirma uma tarefa que não vê');
-- Defeito conhecido, por corrigir numa migração nova: sem responsável, a condição
-- da verify_task dá null em vez de false e a confirmação passa. O todo não deixa a
-- suite falhar por isso; no dia da correção este teste passa e a linha do todo sai.
select todo('a verify_task deixa confirmar uma tarefa sem responsável a quem não a vê', 1);
select is(pg_temp.como('carla', $$ select verify_task({solta}) $$),
  '42501 Não podes confirmar uma tarefa que não vês', 'nem uma que não tem responsável');

savepoint pontos;
select is((select string_agg(pg_temp.como('ana', format('select verify_task({%s})', t), true), '|') from unnest(array['a_horas', 'tarde', 'sem_prazo', 'zero', 'um']) t),
  '||||', 'a Ana confirma cinco tarefas do Bruno');
select is((select string_agg(format('%s %s %s', t.title, e.reason, e.points), ', ' order by t.title collate "C", e.reason)
             from points_events e join tasks t on t.id = e.task_id where e.user_id = pg_temp.id('bruno')),
  'A horas task_done 11, A horas on_time_bonus 3, Sem prazo task_done 11, Tarde task_done 11, Um task_done 1, Zero task_done 0',
  'só a que ficou feita até ao prazo leva o bónus de 20%, arredondado para cima');

-- Reabrir tira só o que a tarefa deu, e não lança zeros
select pg_temp.prepara($$ insert into points_events (space_id, user_id, task_id, reason, points, note)
  values ({casa}, {bruno}, {um}, 'manual_adjust', 5, 'acerto à parte') $$);
select is(pg_temp.como('ana', $$ update tasks set status = 'todo' where id in ({a_horas}, {um}, {zero}, {sem_pontos}) $$, true),
  '4', 'a Ana reabre quatro tarefas confirmadas');
select is((select string_agg(format('%s %s', t.title, e.points), ', ' order by t.title collate "C")
             from points_events e join tasks t on t.id = e.task_id where e.reason = 'task_reopened'),
  'A horas -14, Um -1', 'reabrir devolve os pontos e o bónus, deixa o acerto à parte e não lança zeros');
select is((select string_agg(format('%s %s %s', title, coalesce(verified_by::text, 'ninguém'), coalesce(executed_by::text, 'ninguém')), ', ' order by title collate "C")
             from tasks where id in (pg_temp.id('a_horas'), pg_temp.id('sem_pontos'))),
  'A horas ninguém ninguém, Sem pontos lançados ninguém ninguém', 'uma tarefa reaberta esquece quem a fez e quem a confirmou');
rollback to savepoint pontos;

-- =========================================================================
-- 8. O meu dia: a fronteira do atraso e a das 48 horas
-- =========================================================================
select is(pg_temp.como('eva', $$ select my_dashboard({casa}) $$)::jsonb,
  '{"open_tasks": 4, "due_soon": 2, "overdue": 1, "points": 0, "balance_cents": 0, "my_shopping_needed": 0}',
  'um prazo que é agora está a chegar e não atrasado, e um a 48 horas certas ainda não conta');
select is(pg_temp.como('duarte', $$ select my_dashboard({casa}) $$)::jsonb,
  '{"open_tasks": 0, "due_soon": 0, "overdue": 0, "points": 0, "balance_cents": 0, "my_shopping_needed": 0}',
  'quem acabou de chegar vê tudo a zeros');

-- =========================================================================
-- 9. Rateio: quem não traz peso vale 1
-- =========================================================================
savepoint rateio;
select is(pg_temp.como('ana', $$ select create_expense({casa}, 'Partes', 400, {ana}, 'shares', jsonb_build_array(
    jsonb_build_object('user_id', {ana}, 'weight', 3), jsonb_build_object('user_id', {bruno}))) is not null $$, true)
  || pg_temp.como('ana', $$ select create_expense({casa}, 'Igual', 400, {ana}, 'equal', jsonb_build_array(
    jsonb_build_object('user_id', {ana}, 'weight', 3), jsonb_build_object('user_id', {bruno}))) is not null $$, true)
  || pg_temp.como('ana', $$ select create_expense({casa}, 'Certo', 400, {ana}, 'exact', jsonb_build_array(
    jsonb_build_object('user_id', {ana}, 'amount_cents', 399), jsonb_build_object('user_id', {bruno}, 'amount_cents', 1))) is not null $$, true),
  'truetruetrue', 'a Ana regista três despesas de 4 euros, uma de cada maneira');
select is((select pg_temp.com_nomes(string_agg(format('%s %s %s x%s', e.title, s.user_id, s.amount_cents, s.weight), ', ' order by e.title, s.user_id))
             from expense_shares s join expenses e on e.id = s.expense_id),
  'Certo ana 399 x1.00, Certo bruno 1 x1.00, Igual ana 200 x3.00, Igual bruno 200 x1.00, Partes ana 300 x3.00, Partes bruno 100 x1.00',
  'por partes conta o peso, por igual não, e nos valores certos cada um leva o seu');
rollback to savepoint rateio;

-- =========================================================================
-- 10. Compras: quem comprou, quando, e o material que lhes deu origem
-- =========================================================================
savepoint compras;
select is(pg_temp.como('bruno', $$ insert into shopping_items (id, space_id, name, created_at) values ({sal}, {casa}, 'Sal', '2020-01-01') $$, true)
  || pg_temp.como('carla', $$ update shopping_items set status = 'bought' where id = {leite} $$, true)
  || pg_temp.como('bruno', $$ update shopping_items set status = 'cancelled' where id = {cera} $$, true),
  '111', 'o Bruno junta um item e cancela outro, a Carla compra');
select is((select pg_temp.com_nomes(string_agg(format('%s %s %s %s %s', name, status, coalesce(bought_by::text, 'ninguém'),
                  case when bought_at = now() then 'agora' else 'sem data' end, case when created_at = now() then 'criado agora' else 'criado antes' end),
                ', ' order by name)) from shopping_items),
  'Cera cancelled ninguém sem data criado agora, Leite bought carla agora criado agora, Sal needed ninguém sem data criado agora',
  'só o comprado tem comprador e data, e a data de criação é sempre a do servidor');

select is(pg_temp.como('bruno', $$ insert into task_supplies (id, task_id, space_id, name, is_missing) values ({pano}, {minha}, {casa}, 'Pano', true) $$, true)
  || pg_temp.como('bruno', $$ update shopping_items set status = 'bought' where source_supply_id = {pano} $$, true)
  || pg_temp.como('bruno', $$ update shopping_items set status = 'needed' where source_supply_id = {pano} $$, true)
  || pg_temp.como('bruno', $$ update task_supplies set name = 'Pano da loiça' where id = {pano} $$, true),
  '1111', 'um material em falta compra-se, volta à lista e muda de nome');
select is((select format('%s %s', i.status, s.is_missing) from task_supplies s join shopping_items i on i.source_supply_id = s.id
            where s.id = pg_temp.id('pano')),
  'needed f', 'mudar o nome de um material não tira da lista o item que alguém lá voltou a pôr');
rollback to savepoint compras;

-- =========================================================================
-- 11. A hora da última mudança é sempre a do servidor
-- =========================================================================
select pg_temp.prepara($$
  insert into tasks (id, space_id, title, updated_at) values ({velha}, {casa}, 'Velha', '2020-01-01');
  insert into floorplans (id, space_id) values ({planta}, {casa});
  insert into zones (id, floorplan_id, space_id, name, x, y, width, height, updated_at) values
    ({velha}, {planta}, {casa}, 'Velha', 0, 0, 1, 1, '2020-01-01');
$$);
select is((select updated_at from tasks where id = pg_temp.id('velha')), now(), 'numa tarefa');
select is((select updated_at from zones where id = pg_temp.id('velha')), now(), 'numa divisão da planta');

select * from finish();
rollback;
