-- 0041: a verify_task recusa sempre quem não vê a tarefa.
--
-- Defeito (gravidade baixa, só entre membros da mesma casa): numa tarefa sem
-- responsável, ou cuja pessoa que a criou já apagou a conta, a comparação com
-- auth.uid() dá null. A condição inteira ficava null, o «if not» não entrava e
-- um membro sem acesso às tarefas dos outros confirmava uma tarefa que não vê.
--
-- Correção: um null conta como false. O resto da função fica como na 0022.
-- Reverter: voltar a criar a função com a definição da 0022.

create or replace function public.verify_task(p_task uuid) returns void
language plpgsql security definer set search_path = public as $$
declare t tasks;
begin
  select * into t from tasks where id = p_task for update;
  if not found or not is_member(t.space_id) then raise exception 'Tarefa inválida'; end if;
  -- quem confirma tem de ver a tarefa (a mesma regra do tasks_select)
  if not (can_see(t.space_id, 'others_tasks')
          or coalesce(t.created_by = auth.uid(), false)
          or coalesce(t.assignee_id = auth.uid(), false)) then
    raise exception 'Não podes confirmar uma tarefa que não vês' using errcode = '42501';
  end if;
  if t.status <> 'done' then raise exception 'A tarefa ainda não está concluída'; end if;
  if t.verified_at is not null then raise exception 'Já confirmada'; end if;
  if t.executed_by is null then
    raise exception 'A tarefa concluída não tem executor, reabre-a' using errcode = '22023';
  end if;
  -- ninguém confirma a própria tarefa sozinho, nem o admin
  if t.executed_by = auth.uid() then
    raise exception 'Não podes confirmar a tua própria tarefa';
  end if;

  update tasks set verified_by = auth.uid(), verified_at = now() where id = p_task;

  insert into points_events (space_id, user_id, task_id, reason, points, created_by)
  values (t.space_id, t.executed_by, t.id, 'task_done', t.points, auth.uid());

  if t.due_at is not null and t.completed_at <= t.due_at then
    insert into points_events (space_id, user_id, task_id, reason, points, created_by)
    values (t.space_id, t.executed_by, t.id, 'on_time_bonus', ceil(t.points * 0.2), auth.uid());
  end if;
end $$;
revoke all on function public.verify_task(uuid) from public, anon;
grant execute on function public.verify_task(uuid) to authenticated;
