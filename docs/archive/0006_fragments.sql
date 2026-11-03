alter table public.tasks add column rule_id uuid references public.task_rules(id) on delete set null;
alter table public.tasks add constraint created_by_or_rule
  check (created_by is not null or rule_id is not null);

select throws_ok(
  $$ insert into task_rules (space_id, title, recurrence) values
     ('11111111-1111-1111-1111-111111111111', 'Hack', 'daily') $$,
  '42501', null, 'Member não cria regras');

create function public.validate_task_rule() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.fixed_user_id is not null and not exists (
    select 1 from space_members
    where space_id = new.space_id and user_id = new.fixed_user_id) then
    raise exception 'O responsável fixo tem de ser membro do espaço';
  end if;
  if new.zone_id is not null and new.space_id <>
     (select space_id from zones where id = new.zone_id) then
    raise exception 'Zona não pertence ao espaço';
  end if;
  return new;
end $$;
create trigger validate_task_rule before insert or update on public.task_rules
  for each row execute function public.validate_task_rule();

check (mode <> 'fixed' or fixed_user_id is not null or not active)

select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select throws_ok(
  $$ insert into task_rules (space_id, title, recurrence, mode, fixed_user_id) values
     ('11111111-1111-1111-1111-111111111111', 'X', 'daily', 'fixed',
      '00000000-0000-0000-0000-0000000000ff') $$,
  'P0001', 'O responsável fixo tem de ser membro do espaço', 'Fixo não-membro bloqueado');

-- no fim: regra fixa de C fica inativa quando C sai
insert into task_rules (id, space_id, title, recurrence, mode, fixed_user_id) values
  ('66666666-6666-6666-6666-666666666663', '11111111-1111-1111-1111-111111111111',
   'Plantas', 'weekly', 'fixed', '00000000-0000-0000-0000-00000000000c');
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select lives_ok(
  $$ delete from space_members where user_id = '00000000-0000-0000-0000-00000000000c' $$,
  'C sai mesmo sendo responsável fixo');
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select ok(not (select active from task_rules
                where id = '66666666-6666-6666-6666-666666666663'),
  'Regra fixa de C fica inativa');
