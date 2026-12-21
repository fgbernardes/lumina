-- 0018: quem saiu de um espaço não apaga nem muda o que lá criou
-- W1 (alta) da auditoria do Claude de 20/12/2026: as políticas de DELETE
-- aceitavam «fui eu que criei» sem verificar a pertença, e um DELETE sem
-- filtro de um ex-membro apagava as suas tarefas, compras, despesas e acertos.
-- Junta is_member(space_id) às quatro políticas de DELETE e, por defesa, ao
-- using de tasks_update e expenses_update. Sem funções novas.

drop policy if exists tasks_update on public.tasks;
create policy tasks_update on public.tasks for update
  using (is_member(space_id) and (is_admin(space_id) or assignee_id = auth.uid() or created_by = auth.uid()))
  with check (is_member(space_id));

drop policy if exists tasks_delete on public.tasks;
create policy tasks_delete on public.tasks for delete
  using (is_member(space_id) and (is_admin(space_id) or created_by = auth.uid()));

drop policy if exists shopping_delete on public.shopping_items;
create policy shopping_delete on public.shopping_items for delete
  using (is_member(space_id) and (is_admin(space_id) or added_by = auth.uid()));

drop policy if exists expenses_update on public.expenses;
create policy expenses_update on public.expenses for update
  using (is_member(space_id) and (is_admin(space_id) or created_by = auth.uid()))
  with check (is_member(space_id));

drop policy if exists expenses_delete on public.expenses;
create policy expenses_delete on public.expenses for delete
  using (is_member(space_id) and (is_admin(space_id) or created_by = auth.uid()));

drop policy if exists settlements_delete on public.settlements;
create policy settlements_delete on public.settlements for delete
  using (is_member(space_id) and (is_admin(space_id) or created_by = auth.uid()));
