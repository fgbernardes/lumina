-- 0038: o nome do espaço de um convite, só para quem tem sessão e um convite válido.
-- Todas as asserções falham sem a 0038.
begin;
create extension if not exists pgtap with schema extensions;
select plan(18);

create function pg_temp.sou(p text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub',
    '00000000-0000-0000-0000-0000000038'||p, 'role','authenticated')::text, true);
  perform set_config('role','authenticated', true);
end $$;
grant execute on function pg_temp.sou(text) to authenticated;

insert into auth.users (id, email) values
 ('00000000-0000-0000-0000-0000000038a1','dona@test.pt'),
 ('00000000-0000-0000-0000-0000000038a2','admin@test.pt'),
 ('00000000-0000-0000-0000-0000000038b1','membro@test.pt'),
 ('00000000-0000-0000-0000-0000000038c1','fora@test.pt');
insert into spaces (id,name,created_by) values
 ('00000000-0000-0000-0000-00000038000a','Casa da Ana','00000000-0000-0000-0000-0000000038a1');
insert into space_members (space_id,user_id,role) values
 ('00000000-0000-0000-0000-00000038000a','00000000-0000-0000-0000-0000000038a2','admin'),
 ('00000000-0000-0000-0000-00000038000a','00000000-0000-0000-0000-0000000038b1','member');
insert into space_invites (space_id,token,invited_by,email,expires_at,accepted_at) values
 ('00000000-0000-0000-0000-00000038000a','t38-valido','00000000-0000-0000-0000-0000000038a1',null,now()+interval '1 day',null),
 ('00000000-0000-0000-0000-00000038000a','t38-expirado','00000000-0000-0000-0000-0000000038a1',null,now()-interval '1 minute',null),
 ('00000000-0000-0000-0000-00000038000a','t38-usado','00000000-0000-0000-0000-0000000038a1',null,now()+interval '1 day',now()),
 ('00000000-0000-0000-0000-00000038000a','t38-segundo-admin','00000000-0000-0000-0000-0000000038a2',null,now()+interval '1 day',null),
 ('00000000-0000-0000-0000-00000038000a','t38-para-mim','00000000-0000-0000-0000-0000000038a1',' FORA@test.pt ',now()+interval '1 day',null),
 ('00000000-0000-0000-0000-00000038000a','t38-para-outro','00000000-0000-0000-0000-0000000038a1','outro@test.pt',now()+interval '1 day',null);

-- Quem pode chamar e como a função está feita
select is(has_function_privilege('anon','public.invite_space_name(text)','execute'),false,'anon não a chama');
select is((select count(*)::int from pg_proc p, aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
  where p.oid='public.invite_space_name(text)'::regprocedure and a.grantee=0),0,'public não a chama');
select is(has_function_privilege('authenticated','public.invite_space_name(text)','execute'),true,'quem tem sessão chama-a');
select is((select prosecdef and proconfig @> array['search_path=public, pg_temp'] from pg_proc
  where oid='public.invite_space_name(text)'::regprocedure),true,'SECURITY DEFINER com search_path fixo');
select is((select prorettype::regtype::text||'/'||proretset||'/'||provolatile::text from pg_proc
  where oid='public.invite_space_name(text)'::regprocedure),'text/false/s','devolve um só texto e não escreve nada');

-- Quem está de fora, com um convite válido
select pg_temp.sou('c1');
select is(invite_space_name('t38-valido'),'Casa da Ana','um convite válido mostra o nome do espaço');
select is(invite_space_name('t38-para-mim'),'Casa da Ana','um convite com o meu email mostra o nome');
select is((select count(*)::int from spaces),0,'ver o nome não dá acesso ao espaço');
select is((select count(*)::int from space_invites),0,'nem aos convites');

-- Convites que não servem
select is(invite_space_name('t38-expirado'),null,'expirado: nada');
select is(invite_space_name('t38-usado'),null,'já usado: nada');
select is(invite_space_name('t38-para-outro'),null,'para outro email: nada');
select is(invite_space_name('t38-inventado'),null,'inventado: nada');
select is(invite_space_name(null),null,'sem código: nada');
select is(invite_space_name('t38-segundo-admin'),'Casa da Ana','(contexto) convite de outro admin');

-- Ver o nome não gasta o convite
select is(accept_invite('t38-valido'),'00000000-0000-0000-0000-00000038000a'::uuid,'o convite continua por usar depois de visto');

-- Quem convidou deixou de ser admin. A mudança de papel já expira os convites
-- abertos, por isso o de baixo é criado depois, para provar a condição daqui.
reset role;
update space_members set role='member' where user_id='00000000-0000-0000-0000-0000000038a2';
insert into space_invites (space_id,token,invited_by,expires_at) values
 ('00000000-0000-0000-0000-00000038000a','t38-ex-admin','00000000-0000-0000-0000-0000000038a2',now()+interval '1 day'),
 ('00000000-0000-0000-0000-00000038000a','t38-da-dona','00000000-0000-0000-0000-0000000038a1',now()+interval '1 day');
select pg_temp.sou('c1');
select is(invite_space_name('t38-ex-admin'),null,'de quem deixou de ser admin: nada');

-- Sem sessão
select set_config('request.jwt.claims','{}',true);
select throws_ok($$select invite_space_name('t38-da-dona')$$,'28000','Sessão necessária','sem sessão é recusado');

select * from finish();
rollback;
