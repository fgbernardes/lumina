-- 0028: R-03 / S13 (luma_propose usa 20:00 no fuso Europe/Lisbon)
create or replace function public.luma_propose(p_space uuid, p_start date, p_end date)
returns uuid language plpgsql security definer set search_path = public as $$
declare pid uuid; r task_rules; d date; who uuid; n int; idx int;
begin
  if not is_admin(p_space) then raise exception 'Só admins'; end if;
  if p_start is null or p_end is null or p_end < p_start or p_end - p_start > 30 then
    raise exception 'O período de uma proposta vai de 1 a 31 dias' using errcode = '22023';
  end if;
  -- serializa pedidos em paralelo no mesmo espaço
  perform 1 from spaces where id = p_space for update;
  if exists (select 1 from luma_proposals where space_id = p_space and status = 'pending') then
    raise exception 'Já há uma proposta pendente neste espaço' using errcode = '23505';
  end if;
  if exists (select 1 from luma_proposals where space_id = p_space and status = 'approved'
              and period_start <= p_end and period_end >= p_start) then
    raise exception 'O período sobrepõe-se a uma proposta já aprovada' using errcode = '23505';
  end if;

  insert into luma_proposals (space_id, period_start, period_end)
  values (p_space, p_start, p_end) returning id into pid;

  for r in select * from task_rules where space_id = p_space and active loop
    idx := r.rotation_index;
    select count(*) into n from task_rule_members where rule_id = r.id;
    for d in select g::date from generate_series(p_start, p_end, interval '1 day') g loop
      continue when r.recurrence = 'weekly' and extract(isodow from d) <> coalesce(r.weekday, 1);
      continue when r.recurrence = 'monthly' and extract(day from d) <> 1;
      if r.mode = 'fixed' then
        who := r.fixed_user_id;
      else
        continue when n = 0;
        select user_id into who from task_rule_members
         where rule_id = r.id order by position offset (idx % n) limit 1;
        idx := idx + 1;
      end if;
      insert into luma_proposal_items (proposal_id, rule_id, assignee_id, due_at, reason)
      values (pid, r.id, who, (d + time '20:00') at time zone 'Europe/Lisbon',
              case r.mode when 'fixed' then 'fixa' else 'rotação' end);
    end loop;
  end loop;
  return pid;
end $$;
revoke all on function public.luma_propose(uuid, date, date) from public, anon;
grant execute on function public.luma_propose(uuid, date, date) to authenticated;
