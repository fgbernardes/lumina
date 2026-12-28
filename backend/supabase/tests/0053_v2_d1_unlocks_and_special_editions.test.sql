-- 0053: testes pgTAP dos desbloqueios e das Edições Especiais. Uma peça premium
-- bloqueada é recusada pela base de dados, o acesso da edição é da pessoa e não
-- passa para a família, e cada convite serve uma só vez a uma só pessoa.
begin;
create extension if not exists pgtap with schema extensions;
select plan(78);

create function pg_temp.pessoa(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-000000053' || lpad(n::text, 3, '0'))::uuid
$$;
create function pg_temp.id(p text) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-00053' || lpad(p, 7, '0'))::uuid
$$;
create function pg_temp.sou(n int) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.pessoa(n), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
grant execute on function pg_temp.pessoa(int), pg_temp.id(text), pg_temp.sou(int) to authenticated;

-- 1: admin do espaço da edição. 2: João, convidado. 3: familiar do João, admin na
-- casa dele. 4: de fora. 5: membro do espaço da edição. 6: outro admin da edição.
-- 7: conta com o email por confirmar.
insert into auth.users (id, email, email_confirmed_at)
select pg_temp.pessoa(n), 'p' || n || '.53@test.pt', case when n <> 7 then now() end from generate_series(1, 7) n;
insert into spaces (id, name, created_by) values
  (pg_temp.id('a'), 'AVA', pg_temp.pessoa(1)), (pg_temp.id('c'), 'AVA 2', pg_temp.pessoa(6)),
  (pg_temp.id('b'), 'Casa do João', pg_temp.pessoa(2)), (pg_temp.id('d'), 'Casa de fora', pg_temp.pessoa(4));
insert into space_members (space_id, user_id, role) values
  (pg_temp.id('b'), pg_temp.pessoa(3), 'admin'), (pg_temp.id('a'), pg_temp.pessoa(5), 'member');
insert into edition_spaces (space_id, edition_key) values (pg_temp.id('a'), 'lumina_ava'), (pg_temp.id('c'), 'lumina_ava');
insert into floorplans (id, space_id) values (pg_temp.id('fb'), pg_temp.id('b')), (pg_temp.id('fa'), pg_temp.id('a'));
insert into zones (id, floorplan_id, space_id, name, x, y, width, height) values
  (pg_temp.id('e1'), pg_temp.id('fb'), pg_temp.id('b'), 'Sala', 0, 0, 2, 2),
  (pg_temp.id('e2'), pg_temp.id('fb'), pg_temp.id('b'), 'Quarto', 2, 0, 2, 2),
  (pg_temp.id('e3'), pg_temp.id('fa'), pg_temp.id('a'), 'Entrada', 0, 0, 2, 2);

-- Peças premium, que hoje ainda não existem
insert into decor_catalog (key, kind, category, width, height, price_cents, is_premium) values
  ('piano', 'object', 'living', 2, 1, 50, true), ('harpa', 'object', 'living', 1, 1, 50, true);
insert into decor_catalog (key, kind, is_premium) values ('floor_ouro', 'floor', true), ('wall_ouro', 'wall', true);
insert into avatar_premium_items (key, price_cents) values ('avatar-coroa-01', 50), ('avatar-capa-01', 50);

create function pg_temp.obj(p_id text, p_key text, p_mais jsonb default '{}') returns jsonb language sql immutable as $$
  select jsonb_build_object('id', pg_temp.id(p_id), 'catalog_key', p_key, 'x', 1, 'y', 1, 'rotation', 0, 'sort_order', 0) || p_mais
$$;
create function pg_temp.grava(p_zona text, p_objs jsonb, p_chao text default null, p_parede text default null) returns void
language sql as $$
  select save_zone_decoration(pg_temp.id(p_zona), p_chao, p_parede, p_objs, (
    select greatest((select updated_at from zone_styles where zone_id = pg_temp.id(p_zona)),
                    (select max(updated_at) from zone_objects where zone_id = pg_temp.id(p_zona)))))
$$;
create function pg_temp.receita(p_peca text, p_extra text default 'avatar-oculos-01') returns jsonb language sql immutable as $$
  select jsonb_build_object('type', 'pessoa', 'layers', jsonb_build_object('headwear', p_peca), 'accessories', jsonb_build_array(p_extra))
$$;
grant execute on function pg_temp.obj(text, text, jsonb), pg_temp.grava(text, jsonb, text, text), pg_temp.receita(text, text) to authenticated;

-- =========================================================================
-- 1. Convidar
-- =========================================================================
select pg_temp.sou(1);
select results_eq($$ select name, invite_prefix from special_editions $$, $$ values ('Lumina AVA · Edição Especial', 'AVA') $$, 'a primeira edição já existe');
select throws_ok($$ select last_number from special_editions $$, '42501', null, 'a contagem não se lê');
select is(create_edition_invite(pg_temp.id('a'), 'João Silva', ' P2.53@Test.pt '), 'AVAjoao1', 'um admin dá só o nome e o email, e a contagem começa em 1');
select is(create_edition_invite(pg_temp.id('a'), 'João', 'p2.53@test.pt'), 'AVAjoao1', 'carregar duas vezes devolve o mesmo código');
select is(create_edition_invite(pg_temp.id('a'), 'André', 'andre@test.pt'), 'AVAandre2', 'o seguinte leva o número seguinte, sem acentos');
select results_eq($$ select guest_name, email, emailed_at, accepted_at from edition_invites where code = 'AVAjoao1' $$,
  $$ values ('João Silva', 'p2.53@test.pt', null::timestamptz, null::timestamptz) $$, 'o registo fica pronto para enviar por email');
select throws_ok($$ select create_edition_invite(pg_temp.id('a'), 'Rui', 'sem arroba') $$, '23514', null, 'um email inválido é recusado');
select throws_ok($$ select create_edition_invite(pg_temp.id('a'), ' ', 'x@test.pt') $$, '23514', null, 'e um nome vazio também');
select pg_temp.sou(6);
select is(create_edition_invite(pg_temp.id('c'), 'Ana 3000', 'p7.53@test.pt'), 'AVAana3', 'a contagem é da edição, e não do espaço nem do pedido falhado');
select is(create_edition_invite(pg_temp.id('c'), '李', 'li@test.pt'), 'AVAconvite4', 'um nome sem letras latinas também serve');
select is((select count(*)::int from edition_invites), 2, 'cada admin só vê os convites do seu espaço');
select pg_temp.sou(5);
select throws_ok($$ select create_edition_invite(pg_temp.id('a'), 'Rui', 'rui@test.pt') $$, '42501', null, 'um membro não convida');
select is_empty($$ select 1 from edition_invites $$, 'nem vê nomes e emails');
select pg_temp.sou(4);
select throws_ok($$ select create_edition_invite(pg_temp.id('a'), 'Rui', 'rui@test.pt') $$, '42501', null, 'quem é de fora não convida');
select throws_ok($$ select create_edition_invite(pg_temp.id('d'), 'Rui', 'rui@test.pt') $$, '42501', null, 'nem um admin de um espaço que não é da edição');
select throws_ok($$ insert into edition_invites (edition_key, space_id, guest_name, email, code) values ('lumina_ava', pg_temp.id('d'), 'X', 'x@y.pt', 'AVAx9') $$, '42501', null, 'um convite não se escreve à mão');
select throws_ok($$ insert into edition_guests (edition_key, user_id) values ('lumina_ava', pg_temp.pessoa(4)) $$, '42501', null, 'nem o acesso');
select throws_ok($$ insert into edition_spaces (space_id, edition_key) values (pg_temp.id('d'), 'lumina_ava') $$, '42501', null, 'nem se junta um espaço à edição');
select throws_ok($$ insert into person_unlocks (user_id, item_key) values (pg_temp.pessoa(4), 'avatar-coroa-01') $$, '42501', null, 'nem um desbloqueio');
select throws_ok($$ insert into space_unlocks (space_id, item_key) values (pg_temp.id('d'), 'piano') $$, '42501', null, 'nem o da casa');

-- =========================================================================
-- 2. Aceitar: só aquela pessoa, e uma só vez
-- =========================================================================
select throws_ok($$ select accept_edition_invite('AVAjoao1') $$, 'P0001', 'Convite inválido ou expirado', 'outra pessoa com o código certo é recusada');
select throws_ok($$ select accept_edition_invite('AVAjoao99') $$, 'P0001', 'Convite inválido ou expirado', 'adivinhar dá a mesma resposta');
select pg_temp.sou(7);
select throws_ok($$ select accept_edition_invite('AVAana3') $$, 'P0001', 'Convite inválido ou expirado', 'com o email por confirmar, também não');
select pg_temp.sou(2);
select ok(not has_edition_access(), 'antes de aceitar, o João não tem acesso');
select throws_ok($$ select pg_temp.grava('e1', jsonb_build_array(pg_temp.obj('91', 'piano'))) $$, '23514', 'Esta peça é premium e ainda não está desbloqueada', 'e uma peça premium é recusada');
select is(accept_edition_invite(' avaJOAO1 '), 'lumina_ava', 'o João aceita, mesmo a escrever o código de outra forma');
select ok(has_edition_access(), 'e fica com acesso');
select is(accept_edition_invite('AVAjoao1'), 'lumina_ava', 'carregar duas vezes não dá erro');
select is((select count(*)::int from edition_guests), 1, 'nem acesso a dobrar');
select is_empty($$ select 1 from spaces where id = pg_temp.id('a') $$, 'o convite não abre o espaço de quem convidou');
reset role;
-- Alguém que passe a ter o mesmo email não aproveita um convite já usado
update auth.users set email = 'antigo@test.pt' where id = pg_temp.pessoa(2);
update auth.users set email = 'p2.53@test.pt' where id = pg_temp.pessoa(4);
select pg_temp.sou(4);
select throws_ok($$ select accept_edition_invite('AVAjoao1') $$, 'P0001', 'Convite inválido ou expirado', 'um convite usado não volta a servir');
select pg_temp.sou(1);
select throws_ok($$ select create_edition_invite(pg_temp.id('a'), 'João', 'p2.53@test.pt') $$, '23505', null, 'nem se convida outra vez quem já aceitou');
with x as (delete from edition_invites returning code) select is((select string_agg(code, ',') from x), 'AVAandre2', 'um admin apaga só os que ainda não foram aceites');
select is(create_edition_invite(pg_temp.id('a'), 'André', 'andre@test.pt'), 'AVAandre5', 'e um número apagado não se repete');
reset role;
update auth.users set email = 'andre@test.pt' where id = pg_temp.pessoa(4);

savepoint validade;
update edition_invites set expires_at = now() where code = 'AVAandre5';
select pg_temp.sou(4);
select throws_ok($$ select accept_edition_invite('AVAandre5') $$, 'P0001', null, 'fora do prazo não serve');
rollback to savepoint validade;
update special_editions set active = false;
select pg_temp.sou(4);
select throws_ok($$ select accept_edition_invite('AVAandre5') $$, 'P0001', null, 'com a edição desligada também não');
select pg_temp.sou(2);
select ok(not has_edition_access(), 'e desligá-la tira o acesso a peças novas');
rollback to savepoint validade;
update edition_invites set invited_by = pg_temp.pessoa(5) where code = 'AVAandre5';
select pg_temp.sou(4);
select throws_ok($$ select accept_edition_invite('AVAandre5') $$, 'P0001', null, 'nem se quem convidou já não for admin');
rollback to savepoint validade;
delete from edition_spaces where space_id = pg_temp.id('a');
select pg_temp.sou(4);
select throws_ok($$ select accept_edition_invite('AVAandre5') $$, 'P0001', null, 'nem se o espaço sair da edição');
rollback to savepoint validade;

-- =========================================================================
-- 3. O João em casa: tudo gratuito, com o símbolo à vista
-- =========================================================================
select pg_temp.sou(2);
select lives_ok($$ select pg_temp.grava('e1', jsonb_build_array(pg_temp.obj('91', 'piano'), pg_temp.obj('92', 'chair')), 'floor_ouro', 'wall_ouro') $$,
  'o convidado usa peças premium no espaço pessoal dele');
select ok((select bool_and(is_premium) from decor_catalog where key in ('piano', 'floor_ouro', 'wall_ouro')), 'e o símbolo premium mantém-se');
select is_empty($$ select 1 from space_unlocks $$, 'sem desbloquear nada para o espaço');

-- =========================================================================
-- 4. O familiar não herda
-- =========================================================================
select pg_temp.sou(3);
select ok((select is_premium from decor_catalog where key = 'piano'), 'o familiar também vê o símbolo');
select ok(not has_edition_access(), 'mas não tem o acesso');
select lives_ok($$ select pg_temp.grava('e1', jsonb_build_array(pg_temp.obj('91', 'piano', '{"x": 500}'), pg_temp.obj('92', 'chair')), 'floor_ouro', 'wall_ouro') $$,
  'grava a sala com as peças que já lá estavam, e até as muda de sítio');
select throws_ok($$ select pg_temp.grava('e1', jsonb_build_array(pg_temp.obj('91', 'piano'), pg_temp.obj('93', 'piano')), 'floor_ouro', 'wall_ouro') $$,
  '23514', 'Esta peça é premium e ainda não está desbloqueada', 'um segundo piano é recusado');
select throws_ok($$ select pg_temp.grava('e1', jsonb_build_array(pg_temp.obj('91', 'harpa')), 'floor_ouro', 'wall_ouro') $$, '23514', null, 'trocar o piano por outra peça premium também');
select throws_ok($$ select pg_temp.grava('e2', '[]', 'floor_ouro') $$, '23514', null, 'o chão premium noutra divisão');
select throws_ok($$ select pg_temp.grava('e2', '[]', null, 'wall_ouro') $$, '23514', null, 'e a parede');
select throws_ok($$ insert into zone_objects (zone_id, space_id, catalog_key, x, y) values (pg_temp.id('e2'), pg_temp.id('b'), 'piano', 1, 1) $$, '23514', null, 'nem a escrever diretamente na tabela');
select throws_ok($$ update zone_objects set catalog_key = 'harpa' where catalog_key = 'chair' $$, '23514', null, 'nem a transformar uma cadeira');
select lives_ok($$ select pg_temp.grava('e2', jsonb_build_array(pg_temp.obj('94', 'chair')), 'floor_grass', 'wall_ink') $$, 'tudo o que é gratuito continua gratuito');
select lives_ok($$ select pg_temp.grava('e1', jsonb_build_array(pg_temp.obj('92', 'chair')), 'floor_grass', null) $$, 'e pode tirar as peças premium');
select throws_ok($$ select pg_temp.grava('e1', jsonb_build_array(pg_temp.obj('92', 'chair')), 'floor_ouro', null) $$, '23514', null, 'mas não as volta a pôr');

-- Desbloqueado para o espaço, serve a todos os admins dele, e só nesse espaço
reset role;
insert into space_unlocks (space_id, item_key) values (pg_temp.id('b'), 'piano');
select pg_temp.sou(3);
select lives_ok($$ select pg_temp.grava('e2', jsonb_build_array(pg_temp.obj('94', 'chair'), pg_temp.obj('95', 'piano')), 'floor_grass', 'wall_ink') $$, 'uma peça da casa desbloqueada pertence ao espaço');
select throws_ok($$ select pg_temp.grava('e2', jsonb_build_array(pg_temp.obj('96', 'harpa')), 'floor_grass', 'wall_ink') $$, '23514', null, 'e só essa peça');
select pg_temp.sou(1);
select throws_ok($$ select pg_temp.grava('e3', jsonb_build_array(pg_temp.obj('97', 'piano'))) $$, '23514', null, 'noutro espaço continua bloqueada, mesmo para um admin da edição');

-- Pedras premium e recompensas
reset role;
savepoint pedras;
update decor_catalog set is_premium = true where key = 'pebbles_white';
select pg_temp.sou(3);
select throws_ok($$ select pg_temp.grava('e2', jsonb_build_array(pg_temp.obj('98', 'plant_fern', '{"pebbles": true}')), 'floor_grass', 'wall_ink') $$, '23514', null, 'um extra premium também se recusa');
rollback to savepoint pedras;
select pg_temp.sou(2);
select throws_ok($$ select pg_temp.grava('e2', jsonb_build_array(pg_temp.obj('99', 'fruit_basket')), 'floor_grass', 'wall_ink') $$, '23514', 'O espaço ainda não ganhou esta peça', 'e a edição não dá as recompensas, que só se ganham');

-- =========================================================================
-- 5. Avatar: pertence à pessoa
-- =========================================================================
select lives_ok($$ insert into avatars (kind, recipe) values ('pessoa', pg_temp.receita('avatar-coroa-01', 'avatar-capa-01')) $$, 'o convidado usa peças de avatar premium');
select pg_temp.sou(3);
select throws_ok($$ insert into avatars (kind, recipe) values ('pessoa', pg_temp.receita('avatar-coroa-01')) $$, '23514', 'Esta peça é premium e ainda não está desbloqueada', 'o familiar não');
select throws_ok($$ insert into avatars (kind, recipe) values ('pessoa', pg_temp.receita('avatar-cabeca-01', 'avatar-coroa-01')) $$, '23514', null, 'nem dentro de uma lista de acessórios');
select lives_ok($$ insert into avatars (kind, recipe) values ('pessoa', pg_temp.receita('avatar-cabeca-01')) $$, 'com peças gratuitas grava como na app 1.0');
select throws_ok($$ insert into child_profiles (space_id, name, recipe) values (pg_temp.id('b'), 'Rita', pg_temp.receita('avatar-coroa-01')) $$, '23514', null, 'o avatar de uma criança segue a mesma regra');
select throws_ok($$ insert into space_animals (space_id, species, name, recipe) values (pg_temp.id('b'), 'cao', 'Bobi', '{"type": "animal", "species": "cao", "layers": {"x": "avatar-coroa-01"}}') $$, '23514', null, 'e o de um animal também');
reset role;
insert into person_unlocks (user_id, item_key) values (pg_temp.pessoa(3), 'avatar-coroa-01');
select pg_temp.sou(3);
select lives_ok($$ update avatars set recipe = pg_temp.receita('avatar-coroa-01') where owner_id = pg_temp.pessoa(3) $$, 'desbloqueada para a pessoa, já a usa');
select throws_ok($$ update avatars set recipe = pg_temp.receita('avatar-coroa-01', 'avatar-capa-01') where owner_id = pg_temp.pessoa(3) $$, '23514', null, 'mas só essa');
select throws_ok($$ select pg_temp.grava('e2', jsonb_build_array(pg_temp.obj('96', 'harpa')), 'floor_grass', 'wall_ink') $$, '23514', null, 'e não abre nada na casa');
reset role;
delete from person_unlocks;
select pg_temp.sou(3);
select lives_ok($$ update avatars set recipe = pg_temp.receita('avatar-coroa-01', 'avatar-oculos-02') where owner_id = pg_temp.pessoa(3) $$, 'o que já tinha vestido nunca é recusado');
select is((select count(*)::int from edition_guests) + (select count(*)::int from person_unlocks), 0, 'ninguém vê a edição nem os desbloqueios dos outros');

-- =========================================================================
-- 6. Exportar e apagar a conta
-- =========================================================================
reset role;
insert into person_unlocks (user_id, item_key) values (pg_temp.pessoa(2), 'avatar-capa-01');
insert into maintenance_items (space_id, title, every_count, created_by) values
  (pg_temp.id('b'), 'Caldeira', 12, pg_temp.pessoa(2)), (pg_temp.id('b'), 'Portão', 6, pg_temp.pessoa(3));
insert into member_availability (space_id, user_id, level) values (pg_temp.id('b'), pg_temp.pessoa(2), 'half');
select pg_temp.sou(2);
create temp table exportado on commit drop as select export_my_data() as d;
select results_eq($$ select d #>> '{maintenance_items,0,title}', jsonb_array_length(d -> 'maintenance_items'), d #>> '{availability,0,level}', d #>> '{unlocks,0,item_key}' from exportado $$,
  $$ values ('Caldeira', 1, 'half', 'avatar-capa-01') $$, 'a exportação traz a manutenção, a disponibilidade e os desbloqueios da pessoa');
select results_eq($$ select d #>> '{special_editions,0,name}', d #>> '{special_editions,0,invites,0,code}', d #>> '{special_editions,0,invites,0,email}' from exportado $$,
  $$ values ('Lumina AVA · Edição Especial', 'AVAjoao1', 'p2.53@test.pt') $$, 'e a edição, com o convite que aceitou');
select ok((select d ?& array['exported_at', 'user_id', 'profile', 'avatars', 'memberships', 'tasks', 'shopping_items', 'points_events',
    'expenses_paid_or_created', 'expense_shares', 'settlements', 'child_profiles'] from exportado), 'sem perder nada do que já trazia');
select lives_ok($$ select delete_my_account() $$, 'o João apaga a conta');
reset role;
select is((select count(*)::int from edition_guests) + (select count(*)::int from person_unlocks)
        + (select count(*)::int from edition_invites where email = 'p2.53@test.pt'), 0, 'e saem o acesso, os desbloqueios e o convite com o nome dele');
select is((select count(*)::int from maintenance_items), 2, 'a manutenção da casa fica');
select ok(exists (select 1 from space_unlocks where space_id = pg_temp.id('b')), 'e o que a casa desbloqueou também');
select pg_temp.sou(4);
select delete_my_account();
reset role;
select is_empty($$ select 1 from edition_invites where email = 'andre@test.pt' $$, 'um convite por aceitar também sai com a conta');

select * from finish();
rollback;
