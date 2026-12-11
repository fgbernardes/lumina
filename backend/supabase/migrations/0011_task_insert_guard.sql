-- 0011: fecha a lacuna do insert em tasks (R-01).
-- protect_task_points e protect_task_assignment só correm em UPDATE.
-- Um membro comum podia criar uma tarefa com pontos altos, responsável,
-- planned_by ou estado diferente de todo. O admin continua a poder tudo.
-- luma_approve é SECURITY DEFINER: dentro dela current_setting('role')
-- não é 'authenticated', por isso as tarefas da Luma passam.

create function public.guard_task_insert() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if current_setting('role') = 'authenticated' and not is_admin(new.space_id) then
    if new.status is distinct from 'todo' then
      raise exception 'Um membro comum só cria tarefas por fazer'
        using errcode = '42501';
    end if;
    if new.points is distinct from 10 then
      raise exception 'Só admins escolhem os pontos de uma tarefa'
        using errcode = '42501';
    end if;
    if new.assignee_id is not null then
      raise exception 'Só admins escolhem o responsável de uma tarefa'
        using errcode = '42501';
    end if;
    if new.planned_by is not null then
      raise exception 'Só admins definem quem planeou uma tarefa'
        using errcode = '42501';
    end if;
    if new.verified_at is not null or new.verified_by is not null then
      raise exception 'A confirmação de uma tarefa não se escreve ao criar'
        using errcode = '42501';
    end if;
    if new.executed_by is not null then
      raise exception 'O executor de uma tarefa não se escreve ao criar'
        using errcode = '42501';
    end if;
    if new.rule_id is not null then
      raise exception 'Só a Luma liga uma tarefa a uma regra'
        using errcode = '42501';
    end if;
  end if;
  return new;
end $$;

-- Corre antes de validate_task (ordem alfabética: guard_ < validate_),
-- por isso vê o estado e o executor tal como o pedido os enviou.
create trigger guard_task_insert before insert on public.tasks
  for each row execute function public.guard_task_insert();

revoke all on function public.guard_task_insert() from public, anon, authenticated;
