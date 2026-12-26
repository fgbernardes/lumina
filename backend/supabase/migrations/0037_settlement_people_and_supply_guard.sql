-- 0037: correções K1 e K2 da revisão de 25/12/2026
--
-- K1: public.settlement_people(p_space uuid) devolve apenas ex-membros que
--   partilharam despesas ou acertos com o utilizador autenticado nesse espaço,
--   sem valores monetarios, para o diálogo de acerto de contas quando o membro
--   não tem acesso aos saldos.
-- K2: impede membros não admin de inserir, alterar ou apagar materiais em
--   public.task_supplies de tarefas já confirmadas (verified_at is not null),
--   mantendo intactas a sincronização compras -> materiais e as cascatas.

create function public.settlement_people(p_space uuid)
returns table(id uuid, display_name text)
language plpgsql stable security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null or not public.is_member(p_space) then
    raise exception 'Sem acesso ao espaço' using errcode = '42501';
  end if;

  return query
  with shared_users as (
    -- Despesas no espaco pagas por mim onde o outro tem parte
    select es.user_id
      from public.expenses e
      join public.expense_shares es on es.expense_id = e.id and es.space_id = e.space_id
     where e.space_id = p_space
       and e.paid_by = v_uid
    union
    -- Despesas no espaco pagas pelo outro onde eu tenho parte
    select e.paid_by as user_id
      from public.expenses e
      join public.expense_shares es on es.expense_id = e.id and es.space_id = e.space_id
     where e.space_id = p_space
       and es.user_id = v_uid
    union
    -- Despesas no espaco onde ambos temos parte
    select es2.user_id
      from public.expense_shares es1
      join public.expense_shares es2
        on es2.expense_id = es1.expense_id
       and es2.space_id = es1.space_id
     where es1.space_id = p_space
       and es1.user_id = v_uid
    union
    -- Acertos no espaco entre mim e o outro
    select s.to_user as user_id
      from public.settlements s
     where s.space_id = p_space
       and s.from_user = v_uid
    union
    select s.from_user as user_id
      from public.settlements s
     where s.space_id = p_space
       and s.to_user = v_uid
  )
  select u.user_id as id, p.display_name
    from shared_users u
    left join public.profiles p on p.id = u.user_id
   where u.user_id is not null
     and u.user_id <> v_uid
     and not exists (
       select 1
         from public.space_members sm
        where sm.space_id = p_space
          and sm.user_id = u.user_id
     )
   order by p.display_name nulls last, u.user_id;
end $$;

revoke all on function public.settlement_people(uuid) from public, anon;
grant execute on function public.settlement_people(uuid) to authenticated;

comment on function public.settlement_people(uuid) is
  'K1: lista ex-membros com despesas ou acertos em comum com auth.uid() no espaço, sem valores monetários.';

create function public.guard_task_supply_verified() returns trigger
language plpgsql security invoker set search_path = public as $$
declare
  v_task_id uuid;
  v_space_id uuid;
  v_verified_at timestamptz;
begin
  if current_user not in ('authenticated', 'anon') then
    return case when tg_op = 'DELETE' then old else new end;
  end if;

  v_task_id := case when tg_op = 'DELETE' then old.task_id else new.task_id end;

  select t.space_id, t.verified_at
    into v_space_id, v_verified_at
    from public.tasks t
   where t.id = v_task_id;

  if not found then
    return case when tg_op = 'DELETE' then old else new end;
  end if;

  if v_verified_at is not null and not public.is_admin(v_space_id) then
    raise exception 'Só um admin pode alterar materiais de uma tarefa confirmada'
      using errcode = '42501';
  end if;

  return case when tg_op = 'DELETE' then old else new end;
end $$;

revoke all on function public.guard_task_supply_verified() from public, anon, authenticated;

create trigger guard_task_supply_verified
  before insert or update or delete on public.task_supplies
  for each row execute function public.guard_task_supply_verified();
