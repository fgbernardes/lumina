-- 0018: quem saiu de um espaço não apaga o que lá criou
-- (W1, alta, auditoria do Claude de 20/12/2026). Nomes dos testes tirados da auditoria.
-- Um DELETE sem filtro não passa pela política de leitura, por isso testa-se sem filtro.
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'a@test.pt'),
  ('00000000-0000-0000-0000-0000000000c1', 'c@test.pt');

create or replace function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- A cria o espaço (admin e owner); C entra como membro comum
insert into public.spaces (id, name, created_by) values ('00000000-0000-0000-0000-0000000018a1', 'Casa W1', '00000000-0000-0000-0000-0000000000a1');
insert into public.space_members (space_id, user_id, role, relationship) values ('00000000-0000-0000-0000-0000000018a1', '00000000-0000-0000-0000-0000000000c1', 'member', 'other');

-- C cria uma tarefa, um item de compras, uma despesa paga por A e regista um acerto que recebeu
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
insert into public.tasks (space_id, title, created_by) values ('00000000-0000-0000-0000-0000000018a1', 'Tarefa de C', '00000000-0000-0000-0000-0000000000c1');
insert into public.shopping_items (space_id, name, added_by) values ('00000000-0000-0000-0000-0000000018a1', 'Leite', '00000000-0000-0000-0000-0000000000c1');
select public.create_expense('00000000-0000-0000-0000-0000000018a1', 'Luz', 10000, '00000000-0000-0000-0000-0000000000a1', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-0000000000a1"},{"user_id":"00000000-0000-0000-0000-0000000000c1"}]'::jsonb);
insert into public.settlements (space_id, from_user, to_user, amount_cents, created_by) values ('00000000-0000-0000-0000-0000000018a1', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000c1', 1000, '00000000-0000-0000-0000-0000000000c1');
reset role;

-- C sai do espaço
delete from public.space_members where space_id = '00000000-0000-0000-0000-0000000018a1' and user_id = '00000000-0000-0000-0000-0000000000c1';

select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select lives_ok($$delete from public.tasks$$, 'Ex-membro corre delete sem filtro em tarefas');
reset role;
select is((select count(*)::int from public.tasks where space_id = '00000000-0000-0000-0000-0000000018a1'), 1, 'Ex-membro não apaga as tarefas que criou');

select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select lives_ok($$delete from public.shopping_items$$, 'Ex-membro corre delete sem filtro em compras');
reset role;
select is((select count(*)::int from public.shopping_items where space_id = '00000000-0000-0000-0000-0000000018a1'), 1, 'Ex-membro não apaga as compras que pôs');

select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
delete from public.expenses;
reset role;
select is((select count(*)::int from public.expenses where space_id = '00000000-0000-0000-0000-0000000018a1'), 1, 'Ex-membro não apaga as despesas que registou');

select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
delete from public.settlements;
reset role;
select is((select count(*)::int from public.settlements where space_id = '00000000-0000-0000-0000-0000000018a1'), 1, 'Ex-membro não apaga os acertos que registou');

-- Ex-membro também não mexe na tarefa nem na despesa (defesa no using do update)
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
update public.tasks set description = 'mexi' where space_id = '00000000-0000-0000-0000-0000000018a1';
reset role;
select is((select count(*)::int from public.tasks where space_id = '00000000-0000-0000-0000-0000000018a1' and description is not null), 0, 'Ex-membro não muda as tarefas que criou');

-- Quem continua membro apaga o que criou (não parte o R-09)
insert into public.tasks (space_id, title, created_by) values ('00000000-0000-0000-0000-0000000018a1', 'Tarefa de A', '00000000-0000-0000-0000-0000000000a1');
select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select lives_ok($$delete from public.tasks where title = 'Tarefa de A'$$, 'Membro corre delete da tarefa que criou');
reset role;
select is((select count(*)::int from public.tasks where title = 'Tarefa de A'), 0, 'Membro continua a apagar a tarefa que criou');

select * from finish();
rollback;
