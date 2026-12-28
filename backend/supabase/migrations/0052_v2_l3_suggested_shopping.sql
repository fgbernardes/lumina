-- 0052: compras sugeridas (bloco L3 do PLANO_LUMINA_2_0).
--
-- As sugestões calculam-se na hora, a partir do que o espaço já comprou. Não se
-- guardam nem entram sozinhas na lista. Só o «Não sugerir mais» fica gravado.

-- Compara nomes sem maiúsculas, acentos nem espaços a mais. Não tenta adivinhar
-- mais nada: «leite» e «leite magro» são artigos diferentes.
create function public.normal_name(p_text text) returns text
language sql immutable strict parallel safe set search_path = public, pg_temp as $$
  select btrim(regexp_replace(regexp_replace(normalize(lower(p_text), nfd), '[\u0300-\u036f]', '', 'g'), '\s+', ' ', 'g'))
$$;
revoke all on function public.normal_name(text) from public, anon;
grant execute on function public.normal_name(text) to authenticated;

-- Vale para o espaço todo, e não diz quem pediu. Apagar a linha volta a sugerir.
create table public.shopping_mutes (
  space_id uuid not null references public.spaces(id) on delete cascade,
  name text not null check (length(btrim(name)) >= 1 and char_length(name) <= 80),
  name_key text generated always as (public.normal_name(name)) stored,
  primary key (space_id, name_key)
);
comment on table public.shopping_mutes is 'Artigos que o espaço não quer que a Luma volte a sugerir.';
alter table public.shopping_mutes enable row level security;
create policy shopping_mutes_select on public.shopping_mutes for select using (space_id in (select my_space_ids()));
create policy shopping_mutes_insert on public.shopping_mutes for insert with check (is_member(space_id));
create policy shopping_mutes_delete on public.shopping_mutes for delete using (space_id in (select my_space_ids()));
revoke all on table public.shopping_mutes from public, anon, authenticated;
grant select, delete on table public.shopping_mutes to authenticated;
grant insert (space_id, name) on table public.shopping_mutes to authenticated;

-- Corre com o papel de quem pergunta: o RLS decide que tarefas e despesas contam.
--
--   task:    uma tarefa que se repete aproxima-se, e as últimas 3 vezes usaram
--            este material
--   usual:   está na altura em que costumam comprar
--   expense: foi comprado há pouco e não tem despesa. Só para quem vê despesas
--
-- Em qualquer dos casos, o artigo foi comprado em pelo menos 3 dias diferentes
-- no último ano. Cada artigo aparece uma só vez.
create function public.suggest_shopping(p_space uuid)
returns table (kind text, name text, quantity numeric, unit text, every_days int, last_bought_on date,
               task_id uuid, shopping_item_id uuid)
language sql stable set search_path = public, pg_temp as $$
  with bought as (
    select s.*, normal_name(s.name) as key, (s.bought_at at time zone 'Europe/Lisbon')::date as day
      from shopping_items s
     where s.space_id = p_space and s.status = 'bought' and s.bought_at >= now() - interval '1 year'
  ), articles as (
    select distinct on (b.key) b.key, b.id, b.name, b.quantity, b.unit, b.bought_at, h.last_day, h.every_days
      from bought b
      join (select key, max(day) as last_day,
                   round((max(day) - min(day))::numeric / nullif(count(distinct day) - 1, 0))::int as every_days
              from bought group by key having count(distinct day) >= 3) h using (key)
     where b.key not in (select m.name_key from shopping_mutes m where m.space_id = p_space)
     order by b.key, b.bought_at desc, b.id
  ), listed as (
    select normal_name(s.name) as key from shopping_items s where s.space_id = p_space and s.status = 'needed'
  ), past as (
    select t.id, t.rule_id, t.completed_at,
           row_number() over (partition by t.rule_id order by t.completed_at desc, t.id) as n
      from tasks t where t.space_id = p_space and t.status = 'done' and t.rule_id is not null
  ), habits as (
    select p.rule_id, normal_name(u.name) as key, max(p.completed_at) as last_used
      from past p join task_supplies u on u.task_id = p.id
     where p.n <= 3
     group by p.rule_id, normal_name(u.name) having count(distinct p.id) = 3
  ), found as (
    select 1 as rank, 'task' as kind, a.*, t.id as task_id, t.due_at
      from articles a
      join habits h using (key)
      join tasks t on t.rule_id = h.rule_id and t.space_id = p_space and t.status in ('todo', 'in_progress')
       and t.due_at <= now() + interval '7 days'
     where a.bought_at <= h.last_used  -- desde então ninguém o comprou
       and a.key not in (select key from listed)
       and not exists (select 1 from task_supplies u where u.task_id = t.id and normal_name(u.name) = a.key)
    union all
    select 2, 'usual', a.*, null, null
      from articles a
     where (now() at time zone 'Europe/Lisbon')::date >= a.last_day + a.every_days
       and a.key not in (select key from listed)
    union all
    select 3, 'expense', a.*, null, null
      from articles a
     where can_see(p_space, 'expenses')
       and a.bought_at >= now() - interval '7 days'
       and not exists (select 1 from expenses e where e.shopping_item_id = a.id)
  )
  select f.kind, f.name, f.quantity, f.unit, f.every_days, f.last_day, f.task_id,
         case when f.kind = 'expense' then f.id end
    from (select distinct on (key) * from found order by key, rank, due_at, task_id) f
   order by f.rank, f.key
$$;
revoke all on function public.suggest_shopping(uuid) from public, anon;
grant execute on function public.suggest_shopping(uuid) to authenticated;
