-- 1) Novo motivo para estornos
create type points_reason as enum ('task_done', 'on_time_bonus', 'task_reopened', 'manual_adjust');

-- 2) points_events sem o unique (task_id, reason)
create table public.points_events (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  task_id uuid references public.tasks(id) on delete set null,
  reason points_reason not null,
  points int not null,
  note text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);
create index on public.points_events (space_id, user_id);
create index on public.points_events (task_id);

-- 3) Reabrir: estorna os pontos ganhos e limpa a confirmação
create function public.reset_verification() returns trigger
language plpgsql security definer set search_path = public as $$
declare net int; uid uuid;
begin
  if old.status = 'done' and new.status <> 'done' and old.verified_at is not null then
    select coalesce(sum(points), 0) into net
      from points_events where task_id = old.id and reason <> 'manual_adjust';
    if net <> 0 then
      insert into points_events (space_id, user_id, task_id, reason, points, created_by)
      values (old.space_id, old.executed_by, old.id, 'task_reopened', -net, auth.uid());
    end if;
    new.verified_by := null; new.verified_at := null; new.executed_by := null;
  end if;
  return new;
end $$;

-- 4) Opt-in no ranking decidido por cada pessoa
create function public.set_my_ranking(p_space uuid, p_show boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  update space_members set show_in_ranking = p_show
   where space_id = p_space and user_id = auth.uid();
  if not found then raise exception 'Não és membro deste espaço'; end if;
end $$;