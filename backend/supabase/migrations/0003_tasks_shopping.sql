-- Tipos
create type task_status as enum ('todo', 'in_progress', 'done', 'cancelled');
create type shopping_status as enum ('needed', 'bought', 'cancelled');

-- Tarefas
create table public.tasks (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  zone_id uuid references public.zones(id) on delete set null,
  title text not null check (char_length(title) between 1 and 120),
  description text,
  status task_status not null default 'todo',
  assignee_id uuid references auth.users(id) on delete set null,
  -- CPE
  conceived_by uuid references auth.users(id) on delete set null,
  planned_by  uuid references auth.users(id) on delete set null,
  executed_by uuid references auth.users(id) on delete set null,
  due_at timestamptz,
  completed_at timestamptz,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on public.tasks (space_id, status);
create index on public.tasks (assignee_id);
create index on public.tasks (zone_id);

-- Itens de que uma tarefa precisa
create table public.task_supplies (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.tasks(id) on delete cascade,
  space_id uuid not null references public.spaces(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  quantity numeric(10,2) not null default 1 check (quantity > 0),
  unit text,
  is_missing boolean not null default false,
  created_at timestamptz not null default now()
);
create index on public.task_supplies (task_id);

-- Lista de compras do espaço
create table public.shopping_items (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references public.spaces(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  quantity numeric(10,2) not null default 1 check (quantity > 0),
  unit text,
  status shopping_status not null default 'needed',
  source_task_id uuid references public.tasks(id) on delete set null,
  source_supply_id uuid unique references public.task_supplies(id) on delete set null,
  added_by uuid references auth.users(id) on delete set null,
  bought_by uuid references auth.users(id) on delete set null,
  bought_at timestamptz,
  created_at timestamptz not null default now()
);
create index on public.shopping_items (space_id, status);

-- Validação e carimbos das tarefas
create function public.validate_task() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.zone_id is not null and new.space_id <>
     (select space_id from zones where id = new.zone_id) then
    raise exception 'Zona não pertence ao espaço';
  end if;
  if (new.assignee_id is not null and not exists (select 1 from space_members
        where space_id = new.space_id and user_id = new.assignee_id))
  or (new.executed_by is not null and not exists (select 1 from space_members
        where space_id = new.space_id and user_id = new.executed_by)) then
    raise exception 'Responsável/executor tem de ser membro do espaço';
  end if;
  if tg_op = 'INSERT' then
    new.created_by := auth.uid();
    new.conceived_by := coalesce(new.conceived_by, auth.uid());
  end if;
  if new.status = 'done' and (tg_op = 'INSERT' or old.status <> 'done') then
    new.completed_at := now();
    new.executed_by := coalesce(new.executed_by, auth.uid());
  elsif new.status <> 'done' then
    new.completed_at := null;
  end if;
  new.updated_at := now();
  return new;
end $$;
create trigger validate_task before insert or update on public.tasks
  for each row execute function public.validate_task();

-- Falta de item -> lista de compras
create function public.sync_supply_to_shopping() returns trigger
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
      set name = excluded.name, quantity = excluded.quantity, unit = excluded.unit,
          status = case when shopping_items.status = 'cancelled'
                        then 'needed' else shopping_items.status end;
  elsif tg_op = 'UPDATE' and old.is_missing then
    update shopping_items set status = 'cancelled'
     where source_supply_id = new.id and status = 'needed';
  end if;
  return new;
end $$;
create trigger sync_supply_to_shopping after insert or update on public.task_supplies
  for each row execute function public.sync_supply_to_shopping();

-- Comprado -> o item deixa de estar em falta
create function public.shopping_bought() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'bought' and old.status <> 'bought' then
    new.bought_at := now();
    new.bought_by := coalesce(new.bought_by, auth.uid());
  end if;
  return new;
end $$;
create trigger shopping_bought before update on public.shopping_items
  for each row execute function public.shopping_bought();

-- Limpar a falta na tarefa tem de ser AFTER: num BEFORE, a cascata
-- task_supplies -> sync_supply_to_shopping volta a mexer nesta linha (27000)
create function public.shopping_bought_sync() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'bought' and old.status <> 'bought' and new.source_supply_id is not null then
    update task_supplies set is_missing = false where id = new.source_supply_id;
  end if;
  return null;
end $$;
create trigger shopping_bought_sync after update on public.shopping_items
  for each row execute function public.shopping_bought_sync();

-- RLS
alter table public.tasks enable row level security;
alter table public.task_supplies enable row level security;
alter table public.shopping_items enable row level security;

-- Tarefas: vês as tuas; as dos outros só com can_see_others_tasks (admins sempre)
create policy tasks_select on public.tasks for select using (
  is_member(space_id) and (
    assignee_id = auth.uid() or created_by = auth.uid()
    or can_see(space_id, 'others_tasks')));
create policy tasks_insert on public.tasks for insert
  with check (is_member(space_id));
-- admin edita tudo; member edita as que criou ou que lhe estão atribuídas
create policy tasks_update on public.tasks for update
  using (is_admin(space_id) or assignee_id = auth.uid() or created_by = auth.uid())
  with check (is_member(space_id));
create policy tasks_delete on public.tasks for delete
  using (is_admin(space_id) or created_by = auth.uid());

-- Itens da tarefa seguem a visibilidade da tarefa
create policy supplies_select on public.task_supplies for select
  using (exists (select 1 from tasks t where t.id = task_id));
create policy supplies_write on public.task_supplies for all
  using (exists (select 1 from tasks t where t.id = task_id
                 and (is_admin(t.space_id) or t.assignee_id = auth.uid()
                      or t.created_by = auth.uid())))
  with check (exists (select 1 from tasks t where t.id = task_id
                 and (is_admin(t.space_id) or t.assignee_id = auth.uid()
                      or t.created_by = auth.uid())));

-- Lista de compras: partilhada por todos os membros
create policy shopping_select on public.shopping_items for select using (is_member(space_id));
create policy shopping_insert on public.shopping_items for insert with check (is_member(space_id));
create policy shopping_update on public.shopping_items for update
  using (is_member(space_id)) with check (is_member(space_id));
create policy shopping_delete on public.shopping_items for delete
  using (is_admin(space_id) or added_by = auth.uid());