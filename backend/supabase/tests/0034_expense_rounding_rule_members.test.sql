-- Parte B da revisão do Gemini (25/12/2026): GB-02, GB-04 e GB-06.
begin;
create extension if not exists pgtap with schema extensions;
select plan(19);

create function pg_temp.sou(p text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub',
    '00000000-0000-0000-0000-0000000034'||p, 'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
end $$;
grant execute on function pg_temp.sou(text) to authenticated;

-- 01 é a dona, 02 a 10 são membros, 11 é de fora.
insert into auth.users (id, email)
select ('00000000-0000-0000-0000-0000000034'||lpad(i::text,2,'0'))::uuid, 'b'||i||'@test.pt'
  from generate_series(1,11) i;
insert into spaces (id,name,created_by) values
 ('00000000-0000-0000-0000-00000034000a','A','00000000-0000-0000-0000-000000003401');
insert into space_members (space_id,user_id,role)
select '00000000-0000-0000-0000-00000034000a',
       ('00000000-0000-0000-0000-0000000034'||lpad(i::text,2,'0'))::uuid, 'member'
  from generate_series(2,10) i;

create function pg_temp.partes(p_titulo text) returns bigint[] language sql as $$
  select array_agg(s.amount_cents order by s.user_id)
    from public.expense_shares s join public.expenses e on e.id = s.expense_id
   where e.title = p_titulo $$;
grant execute on function pg_temp.partes(text) to authenticated;

-- ===== GB-02 =====
select pg_temp.sou('01');
select lives_ok($$select create_expense('00000000-0000-0000-0000-00000034000a','igual',109,
  '00000000-0000-0000-0000-000000003401','equal',
  (select jsonb_agg(jsonb_build_object('user_id',user_id)) from space_members
    where space_id='00000000-0000-0000-0000-00000034000a'))$$, 'GB-02: rateio igual por 10');
select is((select max(x)-min(x) from unnest(pg_temp.partes('igual')) x), 1::bigint,
  'GB-02: no rateio igual ninguém fica a mais de 1 cêntimo dos outros');
select is((select sum(x)::bigint from unnest(pg_temp.partes('igual')) x), 109::bigint,
  'GB-02: o rateio igual soma o total');

select lives_ok($$select create_expense('00000000-0000-0000-0000-00000034000a','partes',100,
  '00000000-0000-0000-0000-000000003401','shares',
  (select jsonb_agg(jsonb_build_object('user_id',user_id,'weight',
     case when user_id='00000000-0000-0000-0000-000000003401' then 1 else 10 end))
     from space_members where space_id='00000000-0000-0000-0000-00000034000a'))$$,
  'GB-02: rateio por partes com pesos diferentes');
select is(pg_temp.partes('partes'), array[1,11,11,11,11,11,11,11,11,11]::bigint[],
  'GB-02: quem pagou com peso 1 fica com 1 cêntimo, não com 10');

select lives_ok($$select create_expense('00000000-0000-0000-0000-00000034000a','empate',100,
  '00000000-0000-0000-0000-000000003403','equal',
  '[{"user_id":"00000000-0000-0000-0000-000000003401"},
    {"user_id":"00000000-0000-0000-0000-000000003402"},
    {"user_id":"00000000-0000-0000-0000-000000003403"}]')$$, 'GB-02: 1 euro por 3');
select is(pg_temp.partes('empate'), array[33,33,34]::bigint[],
  'GB-02: em empate, o cêntimo continua a ir para quem pagou');

-- ===== GB-04 =====
reset role;
insert into task_rules (id,space_id,title,points,recurrence,mode) values
 ('00000000-0000-0000-0000-000000340001','00000000-0000-0000-0000-00000034000a','R',5,'daily','rotation');
insert into task_rule_members (rule_id,user_id,position) values
 ('00000000-0000-0000-0000-000000340001','00000000-0000-0000-0000-000000003402',0);

select pg_temp.sou('01');
select throws_ok($$select replace_task_rule_members('00000000-0000-0000-0000-000000340001',
  array['00000000-0000-0000-0000-000000003403','00000000-0000-0000-0000-000000003411']::uuid[])$$,
  '42501', null, 'GB-04: quem não é do espaço não entra na rotação');
select is((select array_agg(user_id order by position) from task_rule_members
            where rule_id='00000000-0000-0000-0000-000000340001'),
  array['00000000-0000-0000-0000-000000003402']::uuid[], 'GB-04: se a troca falha, ficam os membros antigos');
select lives_ok($$select replace_task_rule_members('00000000-0000-0000-0000-000000340001',
  array['00000000-0000-0000-0000-000000003404','00000000-0000-0000-0000-000000003402']::uuid[])$$,
  'GB-04: o admin troca a rotação');
select is((select array_agg(user_id order by position) from task_rule_members
            where rule_id='00000000-0000-0000-0000-000000340001'),
  array['00000000-0000-0000-0000-000000003404','00000000-0000-0000-0000-000000003402']::uuid[],
  'GB-04: a rotação fica pela ordem pedida');
select pg_temp.sou('02');
select throws_ok($$select replace_task_rule_members('00000000-0000-0000-0000-000000340001','{}'::uuid[])$$,
  '42501', null, 'GB-04: um membro comum não esvazia a rotação');
reset role;
select ok(not has_function_privilege('anon','public.replace_task_rule_members(uuid,uuid[])','execute'),
  'GB-04: sem sessão não se chama a função');

-- ===== GB-06 =====
insert into tasks (id,space_id,title,created_by) values
 ('00000000-0000-0000-0000-000000340101','00000000-0000-0000-0000-00000034000a','T','00000000-0000-0000-0000-000000003402');
select pg_temp.sou('02');
insert into task_supplies (task_id,space_id,name,is_missing)
select '00000000-0000-0000-0000-000000340101','00000000-0000-0000-0000-00000034000a',n,true
  from unnest(array['Cancelado','Apagado','Por comprar']) n;
create function pg_temp.falta(p_nome text) returns boolean language sql as $$
  select is_missing from public.task_supplies where name = p_nome $$;

update shopping_items set status='cancelled' where name='Cancelado';
select is(pg_temp.falta('Cancelado'), false, 'GB-06: cancelar a compra tira o «Em falta»');
delete from shopping_items where name='Apagado';
select is(pg_temp.falta('Apagado'), false, 'GB-06: apagar a compra tira o «Em falta»');
select is(pg_temp.falta('Por comprar'), true, 'GB-06: os outros materiais não mudam');

update task_supplies set is_missing=true where name in ('Cancelado','Apagado');
select is((select count(*)::int from shopping_items
            where status='needed' and name in ('Cancelado','Apagado')), 2,
  'GB-06: voltar a marcar «Em falta» volta a pedir a compra');
select lives_ok($$delete from tasks where id='00000000-0000-0000-0000-000000340101'$$,
  'GB-06: apagar a tarefa com materiais em falta continua a funcionar');
select pg_temp.sou('01');
select lives_ok($$delete from spaces where id='00000000-0000-0000-0000-00000034000a'$$,
  'GB-06: apagar o espaço com compras pendentes continua a funcionar');
reset role;

select * from finish();
rollback;
