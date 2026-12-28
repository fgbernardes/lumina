-- 0018: quem saiu de um espaço não apaga o que lá criou
-- (W1, alta, auditoria do Claude de 20/12/2026). Nomes dos testes tirados da auditoria.
-- Um DELETE ou UPDATE sem filtro não passa pela política de leitura, por isso testa-se sem filtro:
-- com «where» a política de leitura escondia as linhas e o teste passava mesmo sem a regra da 0018.
-- A 0024 e a 0033 apertaram depois três destas políticas; o que aqui se espera é a soma de todas.
begin;
create extension if not exists pgtap with schema extensions;
select plan(43);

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
select lives_ok($$update public.tasks set description = 'mexi'$$, 'Ex-membro corre update sem filtro em tarefas');
reset role;
select is((select count(*)::int from public.tasks where space_id = '00000000-0000-0000-0000-0000000018a1' and description is not null), 0, 'Ex-membro não muda as tarefas que criou');

-- Quem continua membro apaga o que criou (não parte o R-09)
-- Sem sessão ativa: com ela, o validate_task punha C, o último login, como criador
select set_config('request.jwt.claims', '', true);
insert into public.tasks (space_id, title, created_by) values ('00000000-0000-0000-0000-0000000018a1', 'Tarefa de A', '00000000-0000-0000-0000-0000000000a1');
select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select lives_ok($$delete from public.tasks where title = 'Tarefa de A'$$, 'Membro corre delete da tarefa que criou');
reset role;
select is((select count(*)::int from public.tasks where title = 'Tarefa de A'), 0, 'Membro continua a apagar a tarefa que criou');

-- =========================================================================
-- Resto das regras da 0018, num segundo espaço: A (owner), B (membro), C (ex-membro)
-- e D (admin de outro espaço). Cada um tem uma linha sua em cada tabela.
-- =========================================================================
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000b1', 'b@test.pt'),
  ('00000000-0000-0000-0000-0000000000d1', 'd@test.pt');

-- Quantas linhas um comando altera com o papel atual (o RLS esconde sem dar erro).
create or replace function pg_temp.linhas(p_sql text) returns int language plpgsql as $$
declare v int;
begin
  execute p_sql;
  get diagnostics v = row_count;
  return v;
end $$;

insert into public.spaces (id, name, created_by) values
  ('00000000-0000-0000-0000-0000000018a2', 'Casa W1 b', '00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000018d1', 'Casa de D', '00000000-0000-0000-0000-0000000000d1');
insert into public.space_members (space_id, user_id, role, relationship) values
  ('00000000-0000-0000-0000-0000000018a2', '00000000-0000-0000-0000-0000000000b1', 'member', 'other'),
  ('00000000-0000-0000-0000-0000000018a2', '00000000-0000-0000-0000-0000000000c1', 'member', 'other');

-- Sem sessão ativa, para o validate_task respeitar o created_by de cada linha
select set_config('request.jwt.claims', '', true);
insert into public.tasks (space_id, title, created_by, assignee_id) values
  ('00000000-0000-0000-0000-0000000018a2', 'T de A', '00000000-0000-0000-0000-0000000000a1', null),
  ('00000000-0000-0000-0000-0000000018a2', 'T de A para B', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000b1'),
  ('00000000-0000-0000-0000-0000000018a2', 'T de A para C', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000c1'),
  ('00000000-0000-0000-0000-0000000018a2', 'T de B', '00000000-0000-0000-0000-0000000000b1', null),
  ('00000000-0000-0000-0000-0000000018a2', 'T de C', '00000000-0000-0000-0000-0000000000c1', null);
insert into public.shopping_items (space_id, name, added_by) values
  ('00000000-0000-0000-0000-0000000018a2', 'I de A', '00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000018a2', 'I de B', '00000000-0000-0000-0000-0000000000b1'),
  ('00000000-0000-0000-0000-0000000018a2', 'I de C', '00000000-0000-0000-0000-0000000000c1');
insert into public.settlements (space_id, from_user, to_user, amount_cents, created_by) values
  ('00000000-0000-0000-0000-0000000018a2', '00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a1', 100, '00000000-0000-0000-0000-0000000000c1'),
  ('00000000-0000-0000-0000-0000000018a2', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000a1', 200, '00000000-0000-0000-0000-0000000000b1');

-- Cada despesa é criada e paga pela mesma pessoa: desde a 0024 só assim o criador a podia apagar
select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select public.create_expense('00000000-0000-0000-0000-0000000018a2', 'D de A', 3000, '00000000-0000-0000-0000-0000000000a1', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-0000000000a1"},{"user_id":"00000000-0000-0000-0000-0000000000b1"}]'::jsonb);
select pg_temp.login('00000000-0000-0000-0000-0000000000b1');
select public.create_expense('00000000-0000-0000-0000-0000000018a2', 'D de B', 3000, '00000000-0000-0000-0000-0000000000b1', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-0000000000a1"},{"user_id":"00000000-0000-0000-0000-0000000000b1"}]'::jsonb);
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select public.create_expense('00000000-0000-0000-0000-0000000018a2', 'D de C', 3000, '00000000-0000-0000-0000-0000000000c1', 'equal',
  '[{"user_id":"00000000-0000-0000-0000-0000000000a1"},{"user_id":"00000000-0000-0000-0000-0000000000c1"}]'::jsonb);
reset role;

-- C sai. A saída limpa o responsável (0025); repõe-se à mão, sem triggers, para testar
-- também o ramo «assignee_id = auth.uid()» da tasks_update.
delete from public.space_members where space_id = '00000000-0000-0000-0000-0000000018a2' and user_id = '00000000-0000-0000-0000-0000000000c1';
alter table public.tasks disable trigger user;
update public.tasks set assignee_id = '00000000-0000-0000-0000-0000000000c1' where title = 'T de A para C';
alter table public.tasks enable trigger user;
select is((select assignee_id from public.tasks where title = 'T de A para C'), '00000000-0000-0000-0000-0000000000c1'::uuid, 'Preparação: a tarefa de A ainda aponta para o ex-membro C');
select is((select count(distinct created_by)::int from public.tasks where title in ('T de A', 'T de B', 'T de C')), 3, 'Preparação: cada tarefa ficou com o seu criador');

-- 1. Ex-membro (C): nenhuma linha, em nenhuma das seis políticas
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select is(pg_temp.linhas($$update public.tasks set description = 'mexi'$$), 0, 'Ex-membro não muda tarefas que criou nem as que tinha a cargo');
select is(pg_temp.linhas($$update public.expenses set title = 'mexi'$$), 0, 'Ex-membro não muda as despesas que registou');
select is(pg_temp.linhas($$delete from public.tasks$$), 0, 'Ex-membro não apaga nenhuma tarefa');
select is(pg_temp.linhas($$delete from public.shopping_items$$), 0, 'Ex-membro não apaga nenhuma compra');
select is(pg_temp.linhas($$delete from public.expenses$$), 0, 'Ex-membro não apaga a despesa que registou e pagou');
select is(pg_temp.linhas($$delete from public.settlements$$), 0, 'Ex-membro não apaga nenhum acerto');

-- 2. Admin de outro espaço (D): ser admin só conta no próprio espaço
select pg_temp.login('00000000-0000-0000-0000-0000000000d1');
select is(pg_temp.linhas($$update public.tasks set description = 'mexi'$$), 0, 'Admin de outro espaço não muda tarefas');
select is(pg_temp.linhas($$update public.expenses set title = 'mexi'$$), 0, 'Admin de outro espaço não muda despesas');
select is(pg_temp.linhas($$delete from public.tasks$$), 0, 'Admin de outro espaço não apaga tarefas');
select is(pg_temp.linhas($$delete from public.shopping_items$$), 0, 'Admin de outro espaço não apaga compras');
select is(pg_temp.linhas($$delete from public.expenses$$), 0, 'Admin de outro espaço não apaga despesas');
select is(pg_temp.linhas($$delete from public.settlements$$), 0, 'Admin de outro espaço não apaga acertos');

-- 3. Membro comum (B): só o que é seu
select pg_temp.login('00000000-0000-0000-0000-0000000000b1');
select is(pg_temp.linhas($$update public.tasks set description = 'visto por B'$$), 2, 'Membro muda a tarefa que criou e a que tem a cargo, e mais nenhuma');
select is(pg_temp.linhas($$update public.expenses set title = 'D de B revista'$$), 1, 'Membro muda só a despesa que registou');
reset role;
select set_eq($$select title from public.tasks where description = 'visto por B'$$, array['T de B', 'T de A para B'], 'As tarefas mudadas são a criada por B e a que B tem a cargo');
select is((select created_by from public.expenses where title = 'D de B revista'), '00000000-0000-0000-0000-0000000000b1'::uuid, 'A despesa mudada é a de B');

select pg_temp.login('00000000-0000-0000-0000-0000000000b1');
select is(pg_temp.linhas($$delete from public.tasks$$), 1, 'Membro apaga só uma tarefa (ter a cargo não chega para apagar)');
select is(pg_temp.linhas($$delete from public.shopping_items$$), 1, 'Membro apaga só uma compra');
select is(pg_temp.linhas($$delete from public.expenses$$), 1, 'Membro apaga só uma despesa');
select is(pg_temp.linhas($$delete from public.settlements$$), 0, 'Membro comum não apaga acertos, nem os que registou (0024)');
reset role;
select is((select count(*)::int from public.tasks where title = 'T de B'), 0, 'A tarefa apagada é a de B');
select is((select count(*)::int from public.shopping_items where name = 'I de B'), 0, 'A compra apagada é a de B');
select is((select count(*)::int from public.expenses where title = 'D de B revista'), 0, 'A despesa apagada é a de B');

-- 4. Admin do espaço (A): gere também o que o ex-membro lá deixou
select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select is(pg_temp.linhas($$update public.tasks set description = 'visto por A' where title = 'T de C'$$), 1, 'Admin muda a tarefa deixada pelo ex-membro');
select is(pg_temp.linhas($$update public.expenses set title = 'D de C revista' where title = 'D de C'$$), 1, 'Admin muda a despesa deixada pelo ex-membro');
select is(pg_temp.linhas($$delete from public.tasks where title = 'T de C'$$), 1, 'Admin apaga a tarefa deixada pelo ex-membro');
select is(pg_temp.linhas($$delete from public.shopping_items where name = 'I de C'$$), 1, 'Admin apaga a compra deixada pelo ex-membro');
select is(pg_temp.linhas($$delete from public.expenses where title = 'D de C revista'$$), 1, 'Admin apaga a despesa deixada pelo ex-membro');
select is(pg_temp.linhas($$delete from public.settlements where space_id = '00000000-0000-0000-0000-0000000018a2' and amount_cents = 100$$), 1, 'Admin apaga o acerto deixado pelo ex-membro');
reset role;

-- 5. A pertença está escrita nas seis políticas (using) e nas duas de update (with check).
-- Via API o with check não se alcança: guard_task_update e os privilégios de coluna travam antes.
select is((select count(*)::int from pg_policies
            where schemaname = 'public' and qual like '%space_id IN ( SELECT my_space_ids()%'
              and policyname in ('tasks_update', 'tasks_delete', 'shopping_delete', 'expenses_update', 'expenses_delete', 'settlements_delete')),
  6, 'As seis políticas exigem pertença ao espaço no using');
select is((select count(*)::int from pg_policies
            where schemaname = 'public' and with_check like '%is_member(space_id)%'
              and policyname in ('tasks_update', 'expenses_update')),
  2, 'As duas políticas de update exigem pertença ao espaço no with check');

select * from finish();
rollback;
