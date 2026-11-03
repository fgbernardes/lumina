create or replace function public.shopping_bought() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'bought' and old.status <> 'bought' then
    new.bought_at := now();
    new.bought_by := coalesce(new.bought_by, auth.uid());
  end if;
  return new;
end $$;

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
