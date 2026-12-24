-- 0025: saída de membros, convites, tarefas, Luma e materiais (R-01 k: S1, S2 e S5)
-- Auditoria semanal do Claude de 13/12/2026:
--   S1: quando um admin sai ou é despromovido, os convites pendentes do espaço
--       caducam e accept_invite exige que quem convidou continue admin.
--   S2: ao sair, o membro perde a atribuição nas tarefas abertas (todo e
--       in_progress) e os seus itens saem das propostas pendentes da Luma;
--       luma_approve também ignora itens cujo responsável já não é membro.
--       (validate_task já só valida pertença quando a coluna muda desde a 0022.)
--   S5: um material que volta a faltar depois de comprado volta a needed e
--       limpa bought_at e bought_by.
--   S3/decisão 29 já está coberto pela 0017, 0019 e 0020.

-- =========================================================================
-- 1. S1: caducar convites pendentes quando um admin sai ou é despromovido
-- =========================================================================
create or replace function public.expire_invites_on_admin_leave() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.role = 'admin' and (tg_op = 'DELETE' or new.role <> 'admin') then
    update space_invites
       set expires_at = now()
     where space_id = old.space_id
       and accepted_at is null
       and expires_at > now();
  end if;
  return null;
end $$;

drop trigger if exists expire_invites_on_admin_leave on public.space_members;
create trigger expire_invites_on_admin_leave
  after delete or update of role on public.space_members
  for each row execute function public.expire_invites_on_admin_leave();

revoke all on function public.expire_invites_on_admin_leave() from public, anon, authenticated;

create or replace function public.accept_invite(p_token text) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  inv space_invites;
  v_inserted int;
begin
  if v_uid is null then
    raise exception 'Sessão necessária' using errcode = '28000';
  end if;
  select * into inv from space_invites
   where token = p_token and accepted_at is null and expires_at > now()
   for update;
  if not found then
    raise exception 'Convite inválido ou expirado';
  end if;
  if not exists (
    select 1 from space_members
     where space_id = inv.space_id
       and user_id = inv.invited_by
       and role = 'admin'
  ) then
    raise exception 'Convite inválido ou expirado';
  end if;
  insert into space_members (space_id, user_id, role, relationship, added_by)
  values (inv.space_id, v_uid, inv.role, inv.relationship, inv.invited_by)
  on conflict do nothing;
  get diagnostics v_inserted = row_count;
  if v_inserted > 0 then
    update space_invites set accepted_at = now() where id = inv.id;
  end if;
  return inv.space_id;
end $$;

revoke all on function public.accept_invite(text) from public, anon;
grant execute on function public.accept_invite(text) to authenticated;

-- =========================================================================
-- 2. S2: limpar tarefas abertas e propostas pendentes da Luma ao sair
-- =========================================================================
create or replace function public.cleanup_rules_on_leave() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from task_rule_members m using task_rules r
   where m.rule_id = r.id and r.space_id = old.space_id and m.user_id = old.user_id;
  update task_rules set active = false, fixed_user_id = null
   where space_id = old.space_id and fixed_user_id = old.user_id;
  update tasks set assignee_id = null
   where space_id = old.space_id
     and assignee_id = old.user_id
     and status in ('todo', 'in_progress');
  delete from luma_proposal_items i using luma_proposals p
   where i.proposal_id = p.id
     and p.space_id = old.space_id
     and p.status = 'pending'
     and i.assignee_id = old.user_id;
  return old;
end $$;

revoke all on function public.cleanup_rules_on_leave() from public, anon, authenticated;

create or replace function public.luma_approve(p_proposal uuid) returns int
language plpgsql security definer set search_path = public as $$
declare p luma_proposals; created int;
begin
  select * into p from luma_proposals where id = p_proposal for update;
  if not found or not is_admin(p.space_id) then raise exception 'Só admins'; end if;
  if p.status <> 'pending' then raise exception 'Proposta já revista'; end if;

  insert into tasks (space_id, zone_id, title, points, assignee_id, due_at,
                     rule_id, created_by, conceived_by, planned_by)
  select p.space_id, r.zone_id, r.title, r.points, i.assignee_id, i.due_at,
         r.id, auth.uid(), r.conceived_by, auth.uid()
    from luma_proposal_items i
    join task_rules r on r.id = i.rule_id
    join space_members m on m.space_id = p.space_id and m.user_id = i.assignee_id
   where i.proposal_id = p_proposal;
  get diagnostics created = row_count;

  update task_rules r set rotation_index = r.rotation_index + x.cnt
    from (select i.rule_id, count(*) cnt
            from luma_proposal_items i
            join space_members m on m.space_id = p.space_id and m.user_id = i.assignee_id
           where i.proposal_id = p_proposal
           group by i.rule_id) x
   where r.id = x.rule_id and r.mode = 'rotation';

  update luma_proposals set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_proposal;
  return created;
end $$;

revoke all on function public.luma_approve(uuid) from public, anon;
grant execute on function public.luma_approve(uuid) to authenticated;

-- =========================================================================
-- 3. S5: material que volta a faltar depois de comprado volta a needed
-- =========================================================================
create or replace function public.sync_supply_to_shopping() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.space_id <> (select space_id from tasks where id = new.task_id) then
    raise exception 'Item e tarefa pertencem a espaços diferentes';
  end if;
  if new.is_missing then
    insert into shopping_items
      (space_id, name, quantity, unit, source_task_id, source_supply_id, added_by)
    values (new.space_id, new.name, new.quantity, new.unit, new.task_id, new.id, auth.uid())
    on conflict (source_supply_id) do update
      set name = excluded.name,
          quantity = excluded.quantity,
          unit = excluded.unit,
          status = case when shopping_items.status in ('cancelled', 'bought')
                        then 'needed' else shopping_items.status end,
          bought_at = case when shopping_items.status in ('cancelled', 'bought')
                           then null else shopping_items.bought_at end,
          bought_by = case when shopping_items.status in ('cancelled', 'bought')
                           then null else shopping_items.bought_by end;
  elsif tg_op = 'UPDATE' and old.is_missing then
    update shopping_items set status = 'cancelled'
     where source_supply_id = new.id and status = 'needed';
  end if;
  return new;
end $$;

revoke all on function public.sync_supply_to_shopping() from public, anon, authenticated;
