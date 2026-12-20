-- 0012: fecha as colunas sensíveis de tasks em update (R-01 b, C3 da
-- auditoria do Claude de 10/12/2026).
-- A política tasks_update deixa quem criou ou o responsável editar a linha
-- toda. Os triggers protect_task_points e protect_task_assignment só guardam
-- pontos, responsável e planned_by. Um membro comum ainda podia mudar a
-- tarefa de espaço, trocar o autor, o executor ou a data de conclusão, limpar
-- ou escrever a confirmação, ligar a tarefa a uma regra e mexer no prazo de
-- uma tarefa concluída (o bónus de pontualidade depende dele).
--
-- O trigger é SECURITY INVOKER de propósito: num update direto da API o
-- current_user é authenticated; dentro de uma RPC SECURITY DEFINER
-- (verify_task) ou de outro trigger SECURITY DEFINER é o dono das funções,
-- por isso esses caminhos passam. current_setting('role') não serve aqui,
-- porque não muda dentro de uma função SECURITY DEFINER.
--
-- Nome começado por guard_: corre antes de protect_*, reset_verification e
-- validate_task (ordem alfabética), por isso vê os valores tal como o pedido
-- os enviou, antes de esses triggers preencherem executor, conclusão ou
-- limparem a confirmação ao reabrir.

create function public.guard_task_update() returns trigger
language plpgsql set search_path = public as $$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  -- Identidade da tarefa: ninguém muda por update direto, nem o admin
  if new.space_id is distinct from old.space_id then
    raise exception 'Uma tarefa não muda de espaço' using errcode = '42501';
  end if;
  if new.created_by is distinct from old.created_by
     or new.created_at is distinct from old.created_at then
    raise exception 'O autor e a data de criação de uma tarefa não mudam'
      using errcode = '42501';
  end if;

  if is_admin(old.space_id) then
    return new;
  end if;

  if new.conceived_by is distinct from old.conceived_by then
    raise exception 'Só admins mudam quem concebeu uma tarefa' using errcode = '42501';
  end if;
  if new.rule_id is distinct from old.rule_id then
    raise exception 'Só a Luma liga uma tarefa a uma regra' using errcode = '42501';
  end if;
  if new.executed_by is distinct from old.executed_by then
    raise exception 'Só admins mudam quem fez uma tarefa' using errcode = '42501';
  end if;
  if new.completed_at is distinct from old.completed_at then
    raise exception 'A data de conclusão é automática' using errcode = '42501';
  end if;
  if new.verified_at is distinct from old.verified_at
     or new.verified_by is distinct from old.verified_by then
    raise exception 'A confirmação só se faz com verify_task' using errcode = '42501';
  end if;
  if new.due_at is distinct from old.due_at
     and (old.status = 'done' or new.status = 'done') then
    raise exception 'O prazo não muda numa tarefa concluída' using errcode = '42501';
  end if;
  return new;
end $$;

create trigger guard_task_update before update on public.tasks
  for each row execute function public.guard_task_update();

revoke all on function public.guard_task_update() from public, anon, authenticated;
