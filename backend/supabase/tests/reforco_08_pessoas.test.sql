-- Reforço pré-1.0, parte 8: contas, convites, posse e exportação, caso a caso.
-- Cada teste isola uma condição: um nome com uma letra a mais, um convite para o
-- email de outra pessoa, um empate na sucessão (R-25), a posse fora da passagem
-- (R-56) e cada ligação que faz um registo entrar na exportação.
begin;
create extension if not exists pgtap with schema extensions;
select plan(31);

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

-- Corre [p_sql] como o faria uma função do servidor chamada por [p_quem]: com a
-- sessão da pessoa, mas sem as políticas, que a travavam antes dos guardas.
create function pg_temp.por_dentro(p_quem text, p_sql text) returns text language plpgsql as $$
declare v text;
begin
  perform set_config('request.jwt.claims',
    json_build_object('role', 'authenticated', 'sub', pg_temp.id(p_quem))::text, true);
  begin
    execute pg_temp.com_ids(p_sql);
    get diagnostics v = row_count;
    raise exception 'desfaz' using errcode = 'LM001';
  exception
    when sqlstate 'LM001' then null;
    when others then v := sqlstate || ' ' || sqlerrm;
  end;
  perform set_config('request.jwt.claims', '', true);
  return v;
end $$;

-- =========================================================================
-- 1. Contas: o nome que vem do registo cabe sempre no perfil
-- =========================================================================
insert into auth.users (id, email, raw_user_meta_data) values
  (pg_temp.id('corta1'), 'corta1@test.pt', jsonb_build_object('display_name', repeat('a', 60) || 'z')),
  (pg_temp.id('corta2'), 'corta2@test.pt', jsonb_build_object('full_name', repeat('b', 60) || 'z')),
  (pg_temp.id('corta3'), 'corta3@test.pt', jsonb_build_object('name', repeat('c', 60) || 'z')),
  (pg_temp.id('corta4'), repeat('d', 60) || 'z@test.pt', '{}');
select is((select display_name from profiles where id = pg_temp.id('corta1')), repeat('a', 60), 'um nome de 61 letras fica com 60');
select is((select display_name from profiles where id = pg_temp.id('corta2')), repeat('b', 60), 'o nome completo também');
select is((select display_name from profiles where id = pg_temp.id('corta3')), repeat('c', 60), 'o nome que vem do Google também');
select is((select display_name from profiles where id = pg_temp.id('corta4')), repeat('d', 60), 'e a parte do email que serve de nome');

select is(pg_temp.como(null, $$ select delete_my_account() $$), '28000 Sessão necessária', 'sem sessão não se apaga conta nenhuma');

-- =========================================================================
-- Dados: a casa é da Ana e tem dois admins, a Ana e a Carla. O clube ficou sem
-- dono. O Gil é dono do coro, onde juntou duas pessoas à mesma hora, e da
-- banda, onde ninguém entrou pela mão dele.
-- =========================================================================
insert into auth.users (id, email, raw_user_meta_data)
select pg_temp.id(n), n || '58@test.pt', jsonb_build_object('display_name', initcap(n))
  from unnest(array['ana', 'bruno', 'carla', 'duarte', 'elsa', 'filipa', 'gil']) n;

select pg_temp.prepara($$
  insert into spaces (id, name, created_by) values
    ({casa}, 'Casa', {ana}), ({clube}, 'Clube', {bruno}), ({coro}, 'Coro', {gil}), ({banda}, 'Banda', {gil});
  insert into space_members (space_id, user_id, role, can_see_expenses, can_see_others_tasks) values
    ({casa}, {carla}, 'admin', true, true), ({casa}, {bruno}, 'member', false, false),
    ({casa}, {duarte}, 'member', true, true), ({clube}, {duarte}, 'member', true, true);
  update space_members set relationship = 'other' where space_id = {clube} and user_id = {bruno};
  insert into space_members (space_id, user_id, added_by, joined_at) values
    ({coro}, {duarte}, null, '2020-01-01'), ({coro}, {filipa}, {gil}, '2021-01-01'), ({coro}, {elsa}, {gil}, '2021-01-01'),
    ({banda}, {filipa}, null, '2021-01-01'), ({banda}, {duarte}, null, '2021-01-01'), ({banda}, {bruno}, null, '2022-01-01');

  insert into space_invites (space_id, token, invited_by, email, expires_at, accepted_at) values
    ({casa}, 'por-aceitar', {ana}, null, now() + interval '3 days', null),
    ({casa}, 'aceite', {ana}, null, now() + interval '3 days', now()),
    ({casa}, 'expirado', {ana}, null, now() - interval '3 days', null),
    ({casa}, 'da-elsa', {ana}, 'elsa58@test.pt', now() + interval '3 days', null);
$$);

-- =========================================================================
-- 2. Espaços e convites
-- =========================================================================
select is(pg_temp.como('ana', $$ select create_space(' C ') is not null $$), 'true', 'um espaço pode ter um nome de uma letra');
select is(pg_temp.como('ana', $$ select create_space('   ') $$), '22023 O nome do espaço tem de ter entre 1 e 80 caracteres', 'mas não um nome só de espaços');

select is(pg_temp.como('filipa', $$ select accept_invite('da-elsa') $$), 'P0001 Convite inválido ou expirado',
  'a Filipa não aceita um convite para o email da Elsa');
select is(pg_temp.como('elsa', $$ select accept_invite('da-elsa') $$), 'casa', 'a Elsa aceita-o');

savepoint convites;
select is(pg_temp.como('ana', $$ update space_members set role = 'admin' where space_id = {casa} and user_id = {carla} $$, true),
  '1', 'a Ana volta a dar o papel de admin a quem já o tinha');
select is((select string_agg(format('%s %s', token, extract(day from expires_at - now())), ', ' order by token) from space_invites),
  'aceite 3, da-elsa 3, expirado -3, por-aceitar 3', 'e os convites ficam como estavam');
select is(pg_temp.como('ana', $$ update space_members set role = 'member' where space_id = {casa} and user_id = {carla} $$, true),
  '1', 'a Ana tira o papel de admin à Carla');
select is((select string_agg(format('%s %s', token, extract(day from expires_at - now())), ', ' order by token) from space_invites),
  'aceite 3, da-elsa 0, expirado -3, por-aceitar 0', 'só expiram os que estavam por aceitar');
rollback to savepoint convites;

-- =========================================================================
-- 3. Admins: quem passa a admin vê tudo, e nunca fica um espaço sem admin
-- =========================================================================
savepoint admins;
select is(pg_temp.como('ana', $$ update space_members set role = 'admin' where space_id = {casa} and user_id = {bruno} $$, true),
  '1', 'a Ana promove o Bruno, que não via nem despesas nem tarefas dos outros');
select is((select format('%s %s', can_see_expenses, can_see_others_tasks) from space_members
            where space_id = pg_temp.id('casa') and user_id = pg_temp.id('bruno')), 't t', 'e o Bruno passa a ver as duas');
rollback to savepoint admins;

select is(pg_temp.como('bruno', $$ update space_members set role = 'member' where space_id = {clube} and user_id = {bruno} $$),
  'P0001 O espaço precisa de pelo menos um admin', 'num espaço sem dono, o último admin não deixa de o ser');
select is(pg_temp.como('bruno', $$ delete from space_members where space_id = {clube} and user_id = {bruno} $$),
  'P0001 O espaço precisa de pelo menos um admin', 'nem sai');
select is(pg_temp.como('carla', $$ update space_members set role = 'member' where space_id = {casa} and user_id = {carla} $$),
  '1', 'havendo outro admin, a Carla deixa de o ser quando quiser');

-- =========================================================================
-- 4. R-56: nem uma função do servidor mexe na posse fora da passagem
-- =========================================================================
select is(pg_temp.por_dentro('ana', $$ update space_members set show_in_ranking = true where space_id = {casa} and user_id = {ana} $$),
  '1', 'o que não é a posse muda-se à vontade na linha da dona');
select is(pg_temp.por_dentro('ana', $$ update space_members set relationship = 'tenant' where space_id = {casa} and user_id = {ana} $$),
  '42501 Só o dono mexe na posse do espaço, e só a passa com a passagem de posse', 'a dona não deixa de o ser');
select is(pg_temp.por_dentro('ana', $$ update space_members set role = 'member' where space_id = {casa} and user_id = {ana} $$),
  '42501 Só o dono mexe na posse do espaço, e só a passa com a passagem de posse', 'a dona não deixa de ser admin');
select is(pg_temp.por_dentro('ana', $$ update space_members set user_id = {elsa} where space_id = {casa} and user_id = {ana} $$),
  '42501 Só o dono mexe na posse do espaço, e só a passa com a passagem de posse', 'a linha da dona não muda de pessoa');
select is(pg_temp.por_dentro('ana', $$ update space_members set space_id = {clube} where space_id = {casa} and user_id = {ana} $$),
  '42501 Só o dono mexe na posse do espaço, e só a passa com a passagem de posse', 'a linha da dona não muda de espaço');
select is(pg_temp.por_dentro('bruno', $$ update space_members set relationship = 'owner' where space_id = {clube} and user_id = {bruno} $$),
  '42501 Só o dono mexe na posse do espaço', 'ninguém passa a dono de um espaço que ficou sem dono');

-- =========================================================================
-- 5. R-25: na sucessão, um empate resolve-se sempre da mesma maneira
-- =========================================================================
savepoint sucessao;
select is(pg_temp.como('gil', $$ select delete_my_account() $$, true), '', 'o Gil apaga a conta');
select is((select pg_temp.com_nomes(string_agg(format('%s %s %s', user_id, role, relationship), ', ' order by user_id)) from space_members
            where space_id = pg_temp.id('coro')), 'duarte member other, elsa admin owner, filipa member other',
  'no coro fica uma das que ele juntou, e entre as duas a de identificador mais baixo');
select is((select pg_temp.com_nomes(string_agg(format('%s %s %s', user_id, role, relationship), ', ' order by user_id)) from space_members
            where space_id = pg_temp.id('banda')), 'bruno member other, duarte admin owner, filipa member other',
  'na banda fica o membro mais antigo, com o mesmo desempate');
rollback to savepoint sucessao;

-- =========================================================================
-- 6. Exportação: basta uma ligação para o registo entrar, e só entra com ela
-- =========================================================================
select pg_temp.prepara($$
  insert into tasks (space_id, title, status, created_by, assignee_id, executed_by) values
    ({casa}, 'criada', 'todo', {duarte}, null, null), ({casa}, 'recebida', 'todo', {ana}, {duarte}, null),
    ({casa}, 'feita', 'done', {ana}, null, {duarte}), ({casa}, 'alheia', 'done', {ana}, {bruno}, {bruno});
  insert into shopping_items (space_id, name, status, added_by, bought_by) values
    ({casa}, 'pedido', 'needed', {duarte}, null), ({casa}, 'comprado', 'bought', {ana}, {duarte}), ({casa}, 'alheio', 'bought', {ana}, {bruno});
  insert into expenses (space_id, title, amount_cents, paid_by, created_by) values
    ({casa}, 'paga', 1, {duarte}, {ana}), ({casa}, 'registada', 1, {ana}, {duarte}), ({casa}, 'alheia', 1, {ana}, {bruno});
  insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
    ({casa}, {duarte}, {ana}, 1, {ana}), ({casa}, {ana}, {duarte}, 2, {ana}), ({casa}, {ana}, {bruno}, 3, {duarte}), ({casa}, {ana}, {bruno}, 4, {ana});
$$);
create temp table exportacao (seccao text, campo text, esperado text, descricao text) on commit drop;
insert into exportacao values
  ('tasks', 'title', 'criada, feita, recebida', 'tarefas: as que criou, as que tem e as que fez'),
  ('shopping_items', 'name', 'comprado, pedido', 'compras: as que pediu e as que comprou'),
  ('expenses_paid_or_created', 'title', 'paga, registada', 'despesas: as que pagou e as que registou'),
  ('settlements', 'amount_cents', '1, 2, 3', 'acertos: os que fez, os que recebeu e os que registou');
select is(pg_temp.como('duarte', format($$ select string_agg(x ->> %L, ', ' order by x ->> %L) from jsonb_array_elements(export_my_data() -> %L) x $$, campo, campo, seccao)),
  esperado, descricao) from exportacao order by seccao collate "C";

select * from finish();
rollback;
