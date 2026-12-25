-- 0035: nome do perfil nas contas criadas com Google ou Spotify
begin;
select plan(7);

insert into auth.users (id, email, raw_user_meta_data) values
  ('35000000-0000-0000-0000-000000000001', 'g35@lumina.test',
   '{"full_name": "Ana Google", "name": "Ana G"}'),
  ('35000000-0000-0000-0000-000000000002', 's35@lumina.test',
   '{"full_name": "", "name": "  Rui Spotify  "}'),
  ('35000000-0000-0000-0000-000000000003', 'e35@lumina.test',
   '{"display_name": "Eva", "full_name": "Outro Nome"}'),
  ('35000000-0000-0000-0000-000000000004', 'soemail35@lumina.test', '{}'),
  ('35000000-0000-0000-0000-000000000005', null, '{}'),
  ('35000000-0000-0000-0000-000000000006', 'l35@lumina.test',
   jsonb_build_object('full_name', repeat('a', 90)));

select is((select display_name from profiles where id = '35000000-0000-0000-0000-000000000001'),
  'Ana Google', 'Google: usa full_name');
select is((select display_name from profiles where id = '35000000-0000-0000-0000-000000000002'),
  'Rui Spotify', 'sem full_name usa name, sem espaços nas pontas');
select is((select display_name from profiles where id = '35000000-0000-0000-0000-000000000003'),
  'Eva', 'registo por email: display_name continua a mandar');
select is((select display_name from profiles where id = '35000000-0000-0000-0000-000000000004'),
  'soemail35', 'sem nome usa o início do email');
select is((select display_name from profiles where id = '35000000-0000-0000-0000-000000000005'),
  'Membro', 'sem nome nem email fica Membro');
select is((select char_length(display_name) from profiles where id = '35000000-0000-0000-0000-000000000006'),
  60, 'nome comprido é cortado aos 60 e não impede a conta');
select ok(
  not has_function_privilege('authenticated', 'public.handle_new_user()', 'execute')
  and not has_function_privilege('anon', 'public.handle_new_user()', 'execute'),
  'a função continua sem execução para anon e authenticated');

select * from finish();
rollback;
