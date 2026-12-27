-- Reforço pré-1.0, parte 3: o que cada pessoa consegue escrever diretamente
-- nas tabelas (RLS). Cada recusa vem ao lado do mesmo comando feito por quem
-- pode, para provar que o que falha é a permissão e não o comando.
begin;
create extension if not exists pgtap with schema extensions;
select plan(39);

-- Corre um comando como a pessoa indicada e desfaz tudo. Devolve quantas
-- linhas mudaram (o RLS esconde sem dar erro) ou o código do erro.
create function pg_temp.faz(p_quem text, p_sql text) returns text language plpgsql as $$
declare v int; r text;
begin
  perform set_config('request.jwt.claims', json_build_object('role', 'authenticated',
    'sub', '00000000-0000-0000-0000-0000000053' || p_quem)::text, true);
  set local role authenticated;
  begin
    execute p_sql;
    get diagnostics v = row_count;
    raise exception 'desfaz' using errcode = 'LM001';
  exception
    when sqlstate 'LM001' then r := v::text;
    when others then r := sqlstate;
  end;
  reset role;
  return r;
end $$;

-- Casa 53: Ana (dona e admin), Eva (admin), Bruno e Carla (membros).
-- Garagem 53: Duarte, que é de fora da casa.
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000053a1', 'ana53@test.pt',    '{"display_name":"Ana"}'),
  ('00000000-0000-0000-0000-0000000053b1', 'bruno53@test.pt',  '{"display_name":"Bruno"}'),
  ('00000000-0000-0000-0000-0000000053c1', 'carla53@test.pt',  '{"display_name":"Carla"}'),
  ('00000000-0000-0000-0000-0000000053d1', 'duarte53@test.pt', '{"display_name":"Duarte"}'),
  ('00000000-0000-0000-0000-0000000053e1', 'eva53@test.pt',    '{"display_name":"Eva"}');
insert into spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-000000005301', 'Casa 53',    '00000000-0000-0000-0000-0000000053a1'),
  ('00000000-0000-0000-0000-000000005302', 'Garagem 53', '00000000-0000-0000-0000-0000000053d1');
insert into space_members (space_id, user_id, role) values
  ('00000000-0000-0000-0000-000000005301', '00000000-0000-0000-0000-0000000053b1', 'member'),
  ('00000000-0000-0000-0000-000000005301', '00000000-0000-0000-0000-0000000053c1', 'member'),
  ('00000000-0000-0000-0000-000000005301', '00000000-0000-0000-0000-0000000053e1', 'admin');
insert into shopping_items (space_id, name, added_by) values
  ('00000000-0000-0000-0000-000000005301', 'Leite', '00000000-0000-0000-0000-0000000053a1');
-- A Carla já pagou uma conta: mesmo depois de sair, conta como quem lá viveu
insert into expenses (space_id, title, amount_cents, paid_by) values
  ('00000000-0000-0000-0000-000000005301', 'Luz', 1000, '00000000-0000-0000-0000-0000000053c1');
insert into floorplan_templates (id, space_id, name_key, space_kind) values
  ('00000000-0000-0000-0000-000000005351', '00000000-0000-0000-0000-000000005301', 'modelo53.casa',    'house'),
  ('00000000-0000-0000-0000-000000005352', '00000000-0000-0000-0000-000000005302', 'modelo53.garagem', 'garage'),
  ('00000000-0000-0000-0000-000000005353', null,                                   'modelo53.global',  'house');
insert into floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values
  ('00000000-0000-0000-0000-000000005351', 'zona53.sala',    'living_room', 0, 0, 2, 2),
  ('00000000-0000-0000-0000-000000005352', 'zona53.bancada', 'workspace',   0, 0, 2, 2),
  ('00000000-0000-0000-0000-000000005353', 'zona53.global',  'living_room', 0, 0, 2, 2);

-- =========================================================================
-- 1. Modelos de planta: só o admin do espaço escreve, e só nos do espaço
-- =========================================================================
create temp table modelos (
  n int generated always as identity, quem text, comando text, esperado text, descricao text) on commit drop;
insert into modelos (quem, comando, esperado, descricao) values
  ('a1', $$insert into floorplan_templates (space_id, name_key, space_kind) values ('00000000-0000-0000-0000-000000005301', 'novo', 'house')$$, '1', 'Ana, admin, cria um modelo do espaço'),
  ('a1', $$update floorplan_templates set name_key = 'outro' where id = '00000000-0000-0000-0000-000000005351'$$, '1', 'Ana, admin, muda o modelo do espaço'),
  ('a1', $$delete from floorplan_templates where id = '00000000-0000-0000-0000-000000005351'$$, '1', 'Ana, admin, apaga o modelo do espaço'),
  ('a1', $$insert into floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values ('00000000-0000-0000-0000-000000005351', 'zona', 'bedroom', 2, 0, 2, 2)$$, '1', 'Ana, admin, junta uma divisão ao modelo'),
  ('a1', $$update floorplan_template_zones set width = 3 where template_id = '00000000-0000-0000-0000-000000005351'$$, '1', 'Ana, admin, muda uma divisão do modelo'),
  ('a1', $$delete from floorplan_template_zones where template_id = '00000000-0000-0000-0000-000000005351'$$, '1', 'Ana, admin, apaga uma divisão do modelo'),

  ('b1', $$insert into floorplan_templates (space_id, name_key, space_kind) values ('00000000-0000-0000-0000-000000005301', 'novo', 'house')$$, '42501', 'Bruno, membro, não cria modelos'),
  ('b1', $$update floorplan_templates set name_key = 'outro' where id = '00000000-0000-0000-0000-000000005351'$$, '0', 'Bruno, membro, não muda o modelo que vê'),
  ('b1', $$delete from floorplan_templates where id = '00000000-0000-0000-0000-000000005351'$$, '0', 'Bruno, membro, não apaga o modelo que vê'),
  ('b1', $$insert into floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values ('00000000-0000-0000-0000-000000005351', 'zona', 'bedroom', 2, 0, 2, 2)$$, '42501', 'Bruno, membro, não junta divisões ao modelo'),
  ('b1', $$update floorplan_template_zones set width = 3 where template_id = '00000000-0000-0000-0000-000000005351'$$, '0', 'Bruno, membro, não muda divisões do modelo'),
  ('b1', $$delete from floorplan_template_zones where template_id = '00000000-0000-0000-0000-000000005351'$$, '0', 'Bruno, membro, não apaga divisões do modelo'),

  ('a1', $$insert into floorplan_templates (space_id, name_key, space_kind) values (null, 'novo', 'house')$$, '42501', 'Ana não cria modelos globais'),
  ('a1', $$update floorplan_templates set space_id = null where id = '00000000-0000-0000-0000-000000005351'$$, '42501', 'Ana não torna global o modelo do espaço'),
  ('a1', $$update floorplan_templates set name_key = 'outro' where id = '00000000-0000-0000-0000-000000005353'$$, '0', 'Ana não muda um modelo global'),
  ('a1', $$delete from floorplan_templates where id = '00000000-0000-0000-0000-000000005353'$$, '0', 'Ana não apaga um modelo global'),
  ('a1', $$insert into floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values ('00000000-0000-0000-0000-000000005353', 'zona', 'bedroom', 2, 0, 2, 2)$$, '42501', 'Ana não junta divisões a um modelo global'),

  ('d1', $$insert into floorplan_templates (space_id, name_key, space_kind) values ('00000000-0000-0000-0000-000000005301', 'novo', 'house')$$, '42501', 'Duarte, de fora, não cria modelos na casa'),
  ('d1', $$insert into floorplan_template_zones (template_id, name_key, kind, x, y, width, height) values ('00000000-0000-0000-0000-000000005351', 'zona', 'bedroom', 2, 0, 2, 2)$$, '42501', 'Duarte, de fora, não junta divisões ao modelo da casa'),
  -- Sem WHERE, só conta a regra de escrita: mexe no modelo dele e em mais nada
  ('d1', $$update floorplan_templates set name_key = 'outro'$$, '1', 'Duarte só alcança o modelo dele'),
  ('d1', $$delete from floorplan_template_zones$$, '1', 'Duarte só alcança as divisões do modelo dele');
select is(pg_temp.faz(quem, comando), esperado, descricao) from modelos order by n;

-- =========================================================================
-- 2. Planta em branco: a app cria-a com um INSERT direto
-- =========================================================================
select is(pg_temp.faz('a1', $$insert into floorplans (space_id) values ('00000000-0000-0000-0000-000000005301')$$),
  '1', 'Ana, admin, cria a planta em branco da casa');
select is(pg_temp.faz('b1', $$insert into floorplans (space_id) values ('00000000-0000-0000-0000-000000005301')$$),
  '42501', 'Bruno, membro, não cria a planta da casa');

-- =========================================================================
-- 3. Acertos: quem saiu já não regista nada, mesmo a seu favor
-- =========================================================================
create temp table acerto (comando text) on commit drop;
insert into acerto values ($$insert into settlements (space_id, from_user, to_user, amount_cents, created_by) values
  ('00000000-0000-0000-0000-000000005301', '00000000-0000-0000-0000-0000000053a1', '00000000-0000-0000-0000-0000000053c1', 100, '00000000-0000-0000-0000-0000000053c1')$$);
select is(pg_temp.faz('c1', comando), '1', 'Carla, membro, regista o que recebeu da Ana') from acerto;
savepoint carla_saiu;
delete from space_members
 where space_id = '00000000-0000-0000-0000-000000005301' and user_id = '00000000-0000-0000-0000-0000000053c1';
select is(pg_temp.faz('c1', comando), '42501', 'Carla, que já saiu, não regista acertos') from acerto;
rollback to savepoint carla_saiu;

-- =========================================================================
-- 4. Compras: quem é de fora não alcança nenhuma linha
-- =========================================================================
select is(pg_temp.faz('b1', $$update shopping_items set status = 'bought'$$), '1', 'Bruno, membro, marca o leite como comprado');
select is(pg_temp.faz('d1', $$update shopping_items set status = 'bought'$$), '0', 'Duarte, de fora, não marca nada como comprado');
select is(pg_temp.faz('d1', $$insert into shopping_items (space_id, name) values ('00000000-0000-0000-0000-000000005301', 'Pão')$$),
  '42501', 'Duarte, de fora, não põe nada na lista da casa');

-- =========================================================================
-- 5. Membros: só o admin tira pessoas, cada um pode sair
-- =========================================================================
select is(pg_temp.faz('a1', $$delete from space_members where user_id = '00000000-0000-0000-0000-0000000053c1'$$), '1', 'Ana, admin, tira a Carla');
select is(pg_temp.faz('b1', $$delete from space_members where user_id = '00000000-0000-0000-0000-0000000053c1'$$), '0', 'Bruno, membro, não tira a Carla');
select is(pg_temp.faz('b1', $$delete from space_members where user_id = '00000000-0000-0000-0000-0000000053b1'$$), '1', 'Bruno pode sair');
select is(pg_temp.faz('d1', $$delete from space_members where user_id = '00000000-0000-0000-0000-0000000053c1'$$), '0', 'Duarte, de fora, não tira a Carla');

-- =========================================================================
-- 6. Convites: cada admin assina os seus
-- =========================================================================
select is(pg_temp.faz('a1', $$insert into space_invites (space_id, invited_by) values ('00000000-0000-0000-0000-000000005301', '00000000-0000-0000-0000-0000000053a1')$$),
  '1', 'Ana, admin, cria um convite em nome dela');
select is(pg_temp.faz('a1', $$insert into space_invites (space_id, invited_by) values ('00000000-0000-0000-0000-000000005301', '00000000-0000-0000-0000-0000000053e1')$$),
  '42501', 'Ana não cria um convite em nome da Eva, também admin');
select is(pg_temp.faz('a1', $$insert into space_invites (space_id, invited_by) values ('00000000-0000-0000-0000-000000005301', null)$$),
  '42501', 'Ana não cria um convite sem autor');

-- =========================================================================
-- 7. Perfis: cada um cria só o seu
-- =========================================================================
delete from profiles where id in ('00000000-0000-0000-0000-0000000053b1', '00000000-0000-0000-0000-0000000053c1');
select is(pg_temp.faz('b1', $$insert into profiles (id, display_name) values ('00000000-0000-0000-0000-0000000053b1', 'Bruno')$$), '1', 'Bruno repõe o perfil dele');
select is(pg_temp.faz('b1', $$insert into profiles (id, display_name) values ('00000000-0000-0000-0000-0000000053c1', 'Carla')$$), '42501', 'Bruno não cria o perfil da Carla');
select is(pg_temp.faz('a1', $$update profiles set display_name = 'Outra'$$), '1', 'Ana só alcança o perfil dela');
select is(pg_temp.faz('a1', $$delete from profiles$$), '0', 'Ana não apaga perfis, nem o dela: isso é apagar a conta');

select * from finish();
rollback;
