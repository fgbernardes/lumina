-- 0030: R-56, passar a posse do espaço (transfer_ownership).
-- Decisão 18 (S3, 14/12/2026): passar a posse fica para a RPC transfer_ownership.
-- Decisão 29 (20/12/2026, confirmada pela decisão 33 a 21/12/2026): o owner só
-- sai do espaço depois de passar a posse. Testes escritos primeiro (TDD).
begin;
create extension if not exists pgtap with schema extensions;
select plan(36);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000030a1', 'a30@test.pt'),
  ('00000000-0000-0000-0000-0000000030b1', 'b30@test.pt'),
  ('00000000-0000-0000-0000-0000000030c1', 'c30@test.pt'),
  ('00000000-0000-0000-0000-0000000030d1', 'd30@test.pt'),
  ('00000000-0000-0000-0000-0000000030e1', 'e30@test.pt'),
  ('00000000-0000-0000-0000-0000000030f1', 'f30@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

create or replace function pg_temp.login_without_sub() returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('role', 'authenticated')::text, true);
$$;

-- ===== 1. Privilégios e search_path =====
select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = 'transfer_ownership'
              and p.prosecdef
              and coalesce(p.proconfig, '{}') @> array['search_path=public, pg_temp']),
  1, 'transfer_ownership existe, é SECURITY DEFINER e tem search_path=public, pg_temp');

select ok(not coalesce(has_function_privilege('anon', to_regprocedure('public.transfer_ownership(uuid, uuid)'), 'execute'), false),
  'anon não tem EXECUTE em transfer_ownership');
select ok(not coalesce(has_function_privilege('public', to_regprocedure('public.transfer_ownership(uuid, uuid)'), 'execute'), false),
  'PUBLIC não tem EXECUTE em transfer_ownership');
select ok(coalesce(has_function_privilege('authenticated', to_regprocedure('public.transfer_ownership(uuid, uuid)'), 'execute'), false),
  'authenticated tem EXECUTE em transfer_ownership');

select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef
              and has_function_privilege('authenticated', p.oid, 'execute')),
  40, 'São 40 (23 na 0030, mais 5 na 0044 e na 0045, 4 na 0047 e na 0048 e 8 da 0050 à 0053) as funções SECURITY DEFINER de API/RLS executáveis por authenticated');

-- Espaço principal: A owner/admin, B admin convidado, C membro, D ex-membro
-- Outro espaço: E owner/admin, F membro
insert into public.spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-000000003001', 'Casa R56', '00000000-0000-0000-0000-0000000030a1'),
  ('00000000-0000-0000-0000-000000003002', 'Garagem R56', '00000000-0000-0000-0000-0000000030e1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030b1', 'admin', 'other'),
  ('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030c1', 'member', 'tenant'),
  ('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030d1', 'member', 'other'),
  ('00000000-0000-0000-0000-000000003002', '00000000-0000-0000-0000-0000000030f1', 'member', 'other');
delete from public.space_members
 where space_id = '00000000-0000-0000-0000-000000003001'
   and user_id = '00000000-0000-0000-0000-0000000030d1';

-- ===== 2. Sessão e parâmetros =====
select pg_temp.login_without_sub();
select throws_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030c1')$$,
  '28000', 'Sessão necessária',
  'Sem sessão, transfer_ownership dá 28000');

select pg_temp.login('00000000-0000-0000-0000-0000000030a1');
select throws_ok(
  $$select public.transfer_ownership(null, '00000000-0000-0000-0000-0000000030c1')$$,
  '22023', 'Espaço e novo dono são obrigatórios',
  'Espaço nulo é recusado');
select throws_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003001', null)$$,
  '22023', 'Espaço e novo dono são obrigatórios',
  'Novo dono nulo é recusado');

-- ===== 3. Só o owner atual passa a posse =====
select pg_temp.login('00000000-0000-0000-0000-0000000030b1');
select throws_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030c1')$$,
  '42501', 'Só o dono passa a posse do espaço',
  'Admin comum não passa a posse');

select pg_temp.login('00000000-0000-0000-0000-0000000030c1');
select throws_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030b1')$$,
  '42501', 'Só o dono passa a posse do espaço',
  'Membro comum não passa a posse');

-- E é owner de outro espaço, mas não deste
select pg_temp.login('00000000-0000-0000-0000-0000000030e1');
select throws_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030c1')$$,
  '42501', 'Só o dono passa a posse do espaço',
  'Utilizador de outro espaço não passa a posse');

select pg_temp.login('00000000-0000-0000-0000-0000000030a1');
select throws_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030a1')$$,
  '22023', 'Não podes passar a posse a ti próprio',
  'Owner não passa a posse a si próprio');

select throws_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030d1')$$,
  '22023', 'O novo dono tem de ser membro do espaço',
  'Owner não passa a posse a um ex-membro');

select throws_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030f1')$$,
  '22023', 'O novo dono tem de ser membro do espaço',
  'Owner não passa a posse a um membro de outro espaço');

reset role;
select is((select user_id::text from public.space_members
            where space_id = '00000000-0000-0000-0000-000000003001' and relationship = 'owner'),
  '00000000-0000-0000-0000-0000000030a1', 'Depois das tentativas recusadas, A continua a ser o owner');
select is((select count(*)::int from public.space_members
            where space_id = '00000000-0000-0000-0000-000000003001' and relationship = 'owner'),
  1, 'Depois das tentativas recusadas, continua a haver exatamente 1 owner');

-- ===== 4. Escrita direta de relationship pelos clientes continua travada =====
select pg_temp.login('00000000-0000-0000-0000-0000000030b1');
select throws_ok(
  $$update public.space_members set relationship = 'owner'
     where space_id = '00000000-0000-0000-0000-000000003001'
       and user_id = '00000000-0000-0000-0000-0000000030b1'$$,
  '42501', 'Só o dono mexe na posse do espaço',
  'Admin comum continua impedido de se fazer owner por UPDATE direto');

select pg_temp.login('00000000-0000-0000-0000-0000000030a1');
select throws_ok(
  $$update public.space_members set relationship = 'owner'
     where space_id = '00000000-0000-0000-0000-000000003001'
       and user_id = '00000000-0000-0000-0000-0000000030c1'$$,
  '42501', 'Só o dono mexe na posse do espaço',
  'Owner continua impedido de promover outra pessoa a owner por UPDATE direto');

select throws_ok(
  $$update public.space_members set relationship = 'other'
     where space_id = '00000000-0000-0000-0000-000000003001'
       and user_id = '00000000-0000-0000-0000-0000000030a1'$$,
  '42501', 'Só o dono mexe na posse do espaço, e só a passa com a passagem de posse',
  'Owner continua impedido de largar a posse por UPDATE direto');

-- ===== 5. O owner passa a posse a um membro =====
select pg_temp.login('00000000-0000-0000-0000-0000000030a1');
select lives_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030c1')$$,
  'Owner passa a posse a um membro do espaço');

reset role;
select is((select relationship::text || '/' || role::text from public.space_members
            where space_id = '00000000-0000-0000-0000-000000003001'
              and user_id = '00000000-0000-0000-0000-0000000030c1'),
  'owner/admin', 'Novo owner fica relationship = owner e role = admin');
select is((select relationship::text || '/' || role::text from public.space_members
            where space_id = '00000000-0000-0000-0000-000000003001'
              and user_id = '00000000-0000-0000-0000-0000000030a1'),
  'other/admin', 'Owner antigo deixa de ser owner e continua admin');
select is((select count(*)::int from public.space_members
            where space_id = '00000000-0000-0000-0000-000000003001' and relationship = 'owner'),
  1, 'Depois da passagem continua a haver exatamente 1 owner');
select is((select count(*)::int from public.space_members
            where space_id = '00000000-0000-0000-0000-000000003002' and relationship = 'owner'
              and user_id = '00000000-0000-0000-0000-0000000030e1'),
  1, 'A passagem não mexe no owner do outro espaço');

-- Owner antigo já não apaga o espaço nem volta a passar a posse
select pg_temp.login('00000000-0000-0000-0000-0000000030a1');
select lives_ok($$delete from public.spaces where id = '00000000-0000-0000-0000-000000003001'$$,
  'Owner antigo a apagar o espaço não dá erro (a RLS apaga 0 linhas)');
reset role;
select is((select count(*)::int from public.spaces where id = '00000000-0000-0000-0000-000000003001'),
  1, 'Owner antigo já não apaga o espaço');

select pg_temp.login('00000000-0000-0000-0000-0000000030a1');
select throws_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030b1')$$,
  '42501', 'Só o dono passa a posse do espaço',
  'Owner antigo já não passa a posse');

-- Novo owner passa a posse a um admin e apaga o espaço
select pg_temp.login('00000000-0000-0000-0000-0000000030c1');
select lives_ok(
  $$select public.transfer_ownership('00000000-0000-0000-0000-000000003001', '00000000-0000-0000-0000-0000000030b1')$$,
  'Novo owner passa a posse a um admin do espaço');
reset role;
select is((select relationship::text || '/' || role::text from public.space_members
            where space_id = '00000000-0000-0000-0000-000000003001'
              and user_id = '00000000-0000-0000-0000-0000000030b1'),
  'owner/admin', 'Admin que recebe a posse fica owner e admin');
select is((select relationship::text from public.space_members
            where space_id = '00000000-0000-0000-0000-000000003001'
              and user_id = '00000000-0000-0000-0000-0000000030c1'),
  'other', 'Quem passou a posse deixa de ser owner');
select is((select count(*)::int from public.space_members
            where space_id = '00000000-0000-0000-0000-000000003001' and relationship = 'owner'),
  1, 'Depois da segunda passagem continua a haver exatamente 1 owner');

-- Escrita direta continua travada depois das passagens
select pg_temp.login('00000000-0000-0000-0000-0000000030a1');
select throws_ok(
  $$update public.space_members set relationship = 'owner'
     where space_id = '00000000-0000-0000-0000-000000003001'
       and user_id = '00000000-0000-0000-0000-0000000030a1'$$,
  '42501', 'Só o dono mexe na posse do espaço',
  'Depois da passagem, o owner antigo continua impedido de voltar a ser owner por UPDATE direto');

-- Decisão 29: depois de passar a posse, o owner antigo já pode sair
select pg_temp.login('00000000-0000-0000-0000-0000000030a1');
select lives_ok(
  $$delete from public.space_members
     where space_id = '00000000-0000-0000-0000-000000003001'
       and user_id = '00000000-0000-0000-0000-0000000030a1'$$,
  'Depois de passar a posse, o owner antigo já sai do espaço');
reset role;
select is((select count(*)::int from public.space_members
            where space_id = '00000000-0000-0000-0000-000000003001'
              and user_id = '00000000-0000-0000-0000-0000000030a1'),
  0, 'Owner antigo saiu do espaço depois de passar a posse');

select pg_temp.login('00000000-0000-0000-0000-0000000030b1');
select lives_ok($$delete from public.spaces where id = '00000000-0000-0000-0000-000000003001'$$,
  'Novo owner apaga o espaço');
reset role;
select is((select count(*)::int from public.spaces where id = '00000000-0000-0000-0000-000000003001'),
  0, 'O espaço foi apagado pelo novo owner');

select * from finish();
rollback;
