-- 0033: Parte A da revisão do Gemini de 25/12/2026 (GA-01 a GA-08).
-- 22 das 25 asserções iniciais falhavam antes da 0033; as 3 dos convites com o email certo vieram com o GD-06.
-- Os savepoints desfazem a contagem do pgTAP, por isso não há finish().
begin;
create extension if not exists pgtap with schema extensions;
select plan(28);

create function pg_temp.sou(p text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub',
    '00000000-0000-0000-0000-0000000033'||p, 'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
end $$;
grant execute on function pg_temp.sou(text) to authenticated;

insert into auth.users (id, email) values
 ('00000000-0000-0000-0000-0000000033a1','dono@test.pt'),
 ('00000000-0000-0000-0000-0000000033a2','admin2@test.pt'),
 ('00000000-0000-0000-0000-0000000033b1','membro@test.pt'),
 ('00000000-0000-0000-0000-0000000033b2','outro@test.pt'),
 ('00000000-0000-0000-0000-0000000033c1','fora@test.pt');
-- A: dono a1, admin convidado a2, membros b1 e b2. B: dono a2, membro c1. C: dono b1.
insert into spaces (id,name,created_by) values
 ('00000000-0000-0000-0000-00000033000a','A','00000000-0000-0000-0000-0000000033a1'),
 ('00000000-0000-0000-0000-00000033000b','B','00000000-0000-0000-0000-0000000033a2'),
 ('00000000-0000-0000-0000-00000033000c','C','00000000-0000-0000-0000-0000000033b1');
insert into space_members (space_id,user_id,role) values
 ('00000000-0000-0000-0000-00000033000a','00000000-0000-0000-0000-0000000033a2','admin'),
 ('00000000-0000-0000-0000-00000033000a','00000000-0000-0000-0000-0000000033b1','member'),
 ('00000000-0000-0000-0000-00000033000a','00000000-0000-0000-0000-0000000033b2','member'),
 ('00000000-0000-0000-0000-00000033000b','00000000-0000-0000-0000-0000000033c1','member');

-- ===== GA-01 =====
savepoint s;
select pg_temp.sou('b1');
insert into tasks (id,space_id,title) values
 ('00000000-0000-0000-0000-000000330101','00000000-0000-0000-0000-00000033000a','T_A'),
 ('00000000-0000-0000-0000-000000330102','00000000-0000-0000-0000-00000033000c','T_C');
insert into task_supplies (id,task_id,space_id,name,is_missing) values
 ('00000000-0000-0000-0000-000000330103','00000000-0000-0000-0000-000000330101','00000000-0000-0000-0000-00000033000a','Leite',true);
select throws_ok($$update task_supplies set task_id='00000000-0000-0000-0000-000000330102',
  space_id='00000000-0000-0000-0000-00000033000c' where id='00000000-0000-0000-0000-000000330103'$$,
  '42501',null,'GA-01: um material não muda de tarefa nem de espaço');
delete from space_members where space_id='00000000-0000-0000-0000-00000033000a' and user_id=auth.uid();
select pg_temp.sou('b2');
update shopping_items set status='bought' where source_supply_id='00000000-0000-0000-0000-000000330103';
select pg_temp.sou('b1');
select is((select count(*)::int from shopping_items where space_id='00000000-0000-0000-0000-00000033000a'),0,'GA-01: (contexto) o ex-membro já não vê as compras de A');
update task_supplies set name='Alterado',quantity=99,is_missing=true where id='00000000-0000-0000-0000-000000330103';
reset role;
select is((select name||'/'||status||'/'||coalesce(bought_by::text,'sem comprador') from shopping_items where source_supply_id='00000000-0000-0000-0000-000000330103'),
 'Leite/bought/00000000-0000-0000-0000-0000000033b2','GA-01: o ex-membro não altera a lista de A');
rollback to s;

-- ===== GA-02 =====
savepoint s;
insert into floorplans (id,space_id) values
 ('00000000-0000-0000-0000-000000330201','00000000-0000-0000-0000-00000033000a'),
 ('00000000-0000-0000-0000-000000330202','00000000-0000-0000-0000-00000033000b');
insert into zones (id,floorplan_id,space_id,name,x,y,width,height) values
 ('00000000-0000-0000-0000-000000330203','00000000-0000-0000-0000-000000330201','00000000-0000-0000-0000-00000033000a','Quarto',0,0,2,2);
select pg_temp.sou('a1');
insert into tasks (space_id,zone_id,title) values ('00000000-0000-0000-0000-00000033000a','00000000-0000-0000-0000-000000330203','Secreta');
select pg_temp.sou('a2');
select throws_ok($$update zones set space_id='00000000-0000-0000-0000-00000033000b',floorplan_id='00000000-0000-0000-0000-000000330202'
 where id='00000000-0000-0000-0000-000000330203'$$,'42501',null,'GA-02: uma zona não muda de espaço');
select pg_temp.sou('c1');
select is((select coalesce(sum((z->>'todo')::int),0)::int from jsonb_array_elements(space_dashboard('00000000-0000-0000-0000-00000033000b')->'zones') z),
 0,'GA-02: quem só está em B não vê contagens de tarefas de A');
rollback to s;

savepoint s;
select pg_temp.sou('a2');
insert into task_rules (id,space_id,title,recurrence,mode,points) values
 ('00000000-0000-0000-0000-000000330204','00000000-0000-0000-0000-00000033000a','Lixo','daily','rotation',5);
insert into task_rule_members (rule_id,user_id,position) values
 ('00000000-0000-0000-0000-000000330204','00000000-0000-0000-0000-0000000033b2',0);
select luma_propose('00000000-0000-0000-0000-00000033000a',current_date+1,current_date+1);
select throws_ok($$update task_rules set space_id='00000000-0000-0000-0000-00000033000b' where id='00000000-0000-0000-0000-000000330204'$$,
 '42501',null,'GA-02: uma regra não muda de espaço');
select pg_temp.sou('c1');
select is((select count(*)::int from task_rule_members),0,'GA-02: quem só está em B não vê a rotação de A');
select pg_temp.sou('a1');
delete from space_members where space_id='00000000-0000-0000-0000-00000033000a' and user_id='00000000-0000-0000-0000-0000000033a2';
select pg_temp.sou('a2');
update task_rules set title='Injetada',points=50 where id='00000000-0000-0000-0000-000000330204';
select pg_temp.sou('a1');
select lives_ok($$select luma_approve((select id from luma_proposals where space_id='00000000-0000-0000-0000-00000033000a'))$$,'GA-02: (contexto) o dono de A aprova');
select is((select title||'/'||points from tasks where space_id='00000000-0000-0000-0000-00000033000a'),'Lixo/5',
 'GA-02: um ex-admin não muda título e pontos das tarefas de A');
rollback to s;

savepoint s;
insert into floorplans (id,space_id) values ('00000000-0000-0000-0000-000000330201','00000000-0000-0000-0000-00000033000a');
insert into zones (floorplan_id,space_id,name,x,y,width,height) values
 ('00000000-0000-0000-0000-000000330201','00000000-0000-0000-0000-00000033000a','Quarto',0,0,2,2),
 ('00000000-0000-0000-0000-000000330201','00000000-0000-0000-0000-00000033000a','Sala',2,0,2,2);
select pg_temp.sou('a2');
select throws_ok($$update floorplans set space_id='00000000-0000-0000-0000-00000033000b' where id='00000000-0000-0000-0000-000000330201'$$,
 '42501',null,'GA-02: uma planta não muda de espaço');
select pg_temp.sou('a1');
delete from space_members where space_id='00000000-0000-0000-0000-00000033000a' and user_id='00000000-0000-0000-0000-0000000033a2';
select pg_temp.sou('a2');
delete from floorplans where id='00000000-0000-0000-0000-000000330201';
reset role;
select is((select count(*)::int from zones where space_id='00000000-0000-0000-0000-00000033000a'),2,
 'GA-02 (extra nosso): um ex-admin não apaga todas as zonas de A');
rollback to s;

-- ===== GA-03 (a parte sem concorrência) =====
savepoint s;
select throws_ok($$update space_members set relationship='owner' where space_id='00000000-0000-0000-0000-00000033000a' and user_id='00000000-0000-0000-0000-0000000033b2'$$,
 '23505',null,'GA-03: a BD não aceita dois donos no mesmo espaço');
rollback to s;

-- ===== GA-04 =====
savepoint s;
select pg_temp.sou('b1');
insert into tasks (id,space_id,title) values
 ('00000000-0000-0000-0000-000000330401','00000000-0000-0000-0000-00000033000a','T'),
 ('00000000-0000-0000-0000-000000330402','00000000-0000-0000-0000-00000033000a','U');
select pg_temp.sou('a1');
update tasks set points=50, assignee_id='00000000-0000-0000-0000-0000000033b2' where space_id='00000000-0000-0000-0000-00000033000a';
select pg_temp.sou('b2');
update tasks set status='done' where space_id='00000000-0000-0000-0000-00000033000a';
select pg_temp.sou('a1');
select verify_task('00000000-0000-0000-0000-000000330401');
select pg_temp.sou('b1');
select throws_ok($$update tasks set title='Outra' where id='00000000-0000-0000-0000-000000330401'$$,'42501',null,
 'GA-04: o autor não reescreve uma tarefa confirmada');
delete from tasks where id='00000000-0000-0000-0000-000000330401';
reset role;
select is((select count(*)::int from tasks where id='00000000-0000-0000-0000-000000330401'),1,'GA-04: o autor não apaga uma tarefa confirmada');
select is((select count(*)::int from points_events where user_id='00000000-0000-0000-0000-0000000033b2' and task_id is null),0,
 'GA-04: não ficam pontos sem tarefa');
rollback to s;

-- ===== GA-05 =====
savepoint s;
select pg_temp.sou('a1');
-- Só o servidor escolhe o código de um convite (0043), por isso os de teste
-- entram sem o papel da app.
reset role;
insert into space_invites (space_id,token,email,role,invited_by) values
 ('00000000-0000-0000-0000-00000033000a','tok-maria-330500000000','maria@exemplo.pt','admin','00000000-0000-0000-0000-0000000033a1');
set local role authenticated;
select pg_temp.sou('c1');
select throws_ok($$select accept_invite('tok-maria-330500000000')$$,'P0001','Convite inválido ou expirado','GA-05: um convite com email só serve a esse email');
reset role;
select is((select accepted_at from space_invites where token='tok-maria-330500000000'),null::timestamptz,'GA-05: a recusa não gasta o convite');
rollback to s;
-- O mesmo convite serve a quem tem esse email, sem ligar a maiúsculas nem a espaços nas pontas.
savepoint s;
update auth.users set email='Maria@Exemplo.pt' where id='00000000-0000-0000-0000-0000000033c1';
select pg_temp.sou('a1');
reset role;
insert into space_invites (space_id,token,email,role,invited_by) values
 ('00000000-0000-0000-0000-00000033000a','tok-maria-330500000000',' maria@exemplo.PT ','admin','00000000-0000-0000-0000-0000000033a1');
set local role authenticated;
select pg_temp.sou('c1');
select is(accept_invite('tok-maria-330500000000'),'00000000-0000-0000-0000-00000033000a'::uuid,'GA-05: o convite com email serve à pessoa certa');
reset role;
select is((select role::text from space_members where space_id='00000000-0000-0000-0000-00000033000a' and user_id='00000000-0000-0000-0000-0000000033c1'),'admin','GA-05: a pessoa certa entra com o papel do convite');
rollback to s;
savepoint s;
select pg_temp.sou('a1');
insert into space_invites (space_id,invited_by) values ('00000000-0000-0000-0000-00000033000a','00000000-0000-0000-0000-0000000033a1');
select throws_ok($$update space_invites set accepted_at=null, expires_at='2099-01-01' where space_id='00000000-0000-0000-0000-00000033000a'$$,'42501',null,
 'GA-05: um convite não se altera nem se reabre');
rollback to s;

-- ===== GA-06 =====
savepoint s;
insert into space_invites (space_id,email,invited_by,accepted_at) values
 ('00000000-0000-0000-0000-00000033000a','fora@test.pt','00000000-0000-0000-0000-0000000033a1',now());
select pg_temp.sou('c1');
select delete_my_account();
reset role;
select is((select count(*)::int from space_invites where email='fora@test.pt'),0,'GA-06: apagar a conta apaga o email dos convites');
rollback to s;

-- ===== GA-07 =====
savepoint s;
select pg_temp.sou('b1');
insert into tasks (id,space_id,title) values ('00000000-0000-0000-0000-000000330701','00000000-0000-0000-0000-00000033000a','Minha');
insert into shopping_items (id,space_id,name) values ('00000000-0000-0000-0000-000000330702','00000000-0000-0000-0000-00000033000a','Pão');
select pg_temp.sou('a1');
delete from space_members where space_id='00000000-0000-0000-0000-00000033000a' and user_id='00000000-0000-0000-0000-0000000033b1';
update tasks set title='Novo segredo', assignee_id='00000000-0000-0000-0000-0000000033b2' where id='00000000-0000-0000-0000-000000330701';
update shopping_items set status='bought' where id='00000000-0000-0000-0000-000000330702';
select pg_temp.sou('b1');
select ok(position('Novo segredo' in export_my_data()::text)=0,'GA-07: o ex-membro não lê edições feitas depois de sair');
select ok(position('0000000033b2' in export_my_data()::text)=0,'GA-07: o ex-membro não vê ids de quem lá ficou');
select ok(position('0000000033a1' in export_my_data()::text)=0,'GA-07: nem de quem comprou');
rollback to s;

-- ===== GA-08 =====
savepoint s;
insert into floorplan_templates (id,space_id,name_key,space_kind) values
 ('00000000-0000-0000-0000-000000330801','00000000-0000-0000-0000-00000033000c','privado','house');
insert into task_rules (id,space_id,title,recurrence,mode) values
 ('00000000-0000-0000-0000-000000330802','00000000-0000-0000-0000-00000033000c','R_C','daily','rotation');
insert into floorplans (id,space_id) values ('00000000-0000-0000-0000-000000330201','00000000-0000-0000-0000-00000033000a');
select pg_temp.sou('a1');
select throws_ok($$update floorplans set template_id='00000000-0000-0000-0000-000000330801' where space_id='00000000-0000-0000-0000-00000033000a'$$,
 '22023',null,'GA-08: modelo de planta de outro espaço');
select throws_ok($$insert into tasks (space_id,title,rule_id) values ('00000000-0000-0000-0000-00000033000a','x','00000000-0000-0000-0000-000000330802')$$,
 '22023',null,'GA-08: regra de outro espaço');
select throws_ok($$insert into tasks (space_id,title,planned_by) values ('00000000-0000-0000-0000-00000033000a','x','00000000-0000-0000-0000-0000000033c1')$$,
 '22023',null,'GA-08: planeador de fora');
rollback to s;
-- a aprovação da Luma não pode partir quando quem criou a regra já saiu
savepoint s;
insert into task_rules (id,space_id,title,recurrence,mode,fixed_user_id,conceived_by) values
 ('00000000-0000-0000-0000-000000330803','00000000-0000-0000-0000-00000033000a','Lixo','daily','fixed','00000000-0000-0000-0000-0000000033b2','00000000-0000-0000-0000-0000000033a2');
select pg_temp.sou('a1');
delete from space_members where space_id='00000000-0000-0000-0000-00000033000a' and user_id='00000000-0000-0000-0000-0000000033a2';
select luma_propose('00000000-0000-0000-0000-00000033000a',current_date+1,current_date+1);
select lives_ok($$select luma_approve((select id from luma_proposals where space_id='00000000-0000-0000-0000-00000033000a'))$$,
 'Regressão: a Luma aprova regras de quem já saiu');
rollback to s;
rollback;
