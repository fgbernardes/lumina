-- Dashboards (pessoal e do espaço)
-- RPCs security definer com verificação explícita de pertença e visibilidade,
-- equivalentes às políticas RLS de tasks, points_events e expenses.

-- Dashboard pessoal: só dados do próprio
create function public.my_dashboard(p_space uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := auth.uid();
begin
  if not is_member(p_space) then raise exception 'Não és membro deste espaço'; end if;
  return jsonb_build_object(
    'open_tasks', (select count(*) from tasks
                    where space_id = p_space and assignee_id = me
                      and status in ('todo', 'in_progress')),
    'due_soon',   (select count(*) from tasks
                    where space_id = p_space and assignee_id = me
                      and status in ('todo', 'in_progress')
                      and due_at >= now() and due_at < now() + interval '48 hours'),
    'overdue',    (select count(*) from tasks
                    where space_id = p_space and assignee_id = me
                      and status in ('todo', 'in_progress') and due_at < now()),
    'balance_cents', my_balance(p_space),
    'points', (select coalesce(sum(points), 0)::int from points_events
                where space_id = p_space and user_id = me),
    'my_shopping_needed', (select count(*) from shopping_items
                            where space_id = p_space and added_by = me and status = 'needed'));
end $$;

-- Dashboard do espaço: agregados, filtrados pelo que o próprio pode ver
create function public.space_dashboard(p_space uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := auth.uid(); all_tasks boolean;
begin
  if not is_member(p_space) then raise exception 'Não és membro deste espaço'; end if;
  all_tasks := can_see(p_space, 'others_tasks');   -- admins: sempre true
  return jsonb_build_object(
    -- contagens por zona e estado; zone_id null = tarefas sem zona
    'zones', (select coalesce(jsonb_agg(jsonb_build_object(
                'zone_id', z.zone_id, 'name', z.name,
                'todo', z.todo, 'in_progress', z.in_progress,
                'done', z.done, 'cancelled', z.cancelled) order by z.sort_order, z.name), '[]'::jsonb)
              from (
                select zn.id as zone_id, zn.name, zn.sort_order,
                       count(t.id) filter (where t.status = 'todo') as todo,
                       count(t.id) filter (where t.status = 'in_progress') as in_progress,
                       count(t.id) filter (where t.status = 'done') as done,
                       count(t.id) filter (where t.status = 'cancelled') as cancelled
                  from zones zn
                  left join tasks t on t.zone_id = zn.id
                   and (all_tasks or t.assignee_id = me or t.created_by = me)
                 where zn.space_id = p_space
                 group by zn.id
                union all
                select null, null, 2147483647,
                       count(*) filter (where status = 'todo'),
                       count(*) filter (where status = 'in_progress'),
                       count(*) filter (where status = 'done'),
                       count(*) filter (where status = 'cancelled')
                  from tasks t
                 where t.space_id = p_space and t.zone_id is null
                   and (all_tasks or t.assignee_id = me or t.created_by = me)
              ) z),
    'shopping_needed', (select count(*) from shopping_items
                         where space_id = p_space and status = 'needed'),
    -- total coletivo: só o agregado, sem detalhe por pessoa
    'points_total', (select coalesce(sum(points), 0)::int from points_events
                      where space_id = p_space),
    -- ranking: só quem fez opt-in
    'ranking', (select coalesce(jsonb_agg(jsonb_build_object('user_id', r.user_id, 'total', r.total)
                                          order by r.total desc, r.user_id), '[]'::jsonb)
                  from (select m.user_id, coalesce(sum(e.points), 0)::int as total
                          from space_members m
                          left join points_events e on e.space_id = m.space_id and e.user_id = m.user_id
                         where m.space_id = p_space and m.show_in_ranking
                         group by m.user_id) r),
    -- saldos de todos só com can_see_expenses (admins: sempre); senão null
    'balances', case when can_see(p_space, 'expenses') then
                  (select coalesce(jsonb_agg(jsonb_build_object('user_id', b.user_id,
                                     'balance_cents', b.balance_cents) order by b.user_id), '[]'::jsonb)
                     from (select user_id, sum(delta)::bigint as balance_cents from (
                             select paid_by as user_id, amount_cents as delta from expenses where space_id = p_space
                             union all select user_id, -amount_cents from expense_shares where space_id = p_space
                             union all select from_user, amount_cents from settlements where space_id = p_space
                             union all select to_user, -amount_cents from settlements where space_id = p_space
                           ) x group by user_id) b)
                else null end);
end $$;

revoke execute on function public.my_dashboard(uuid) from public, anon;
revoke execute on function public.space_dashboard(uuid) from public, anon;
grant execute on function public.my_dashboard(uuid) to authenticated;
grant execute on function public.space_dashboard(uuid) to authenticated;
