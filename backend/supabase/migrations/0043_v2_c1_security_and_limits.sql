-- 0043: segurança e limites (bloco C1 do PLANO_LUMINA_2_0).
--
-- Corrige A-05, A-06, A-09, A-15, A-16 e A-17 da AUDITORIA_SEGURANCA_E_QA_1_0.
-- Só acrescenta regras. Nada do que já está gravado é alterado ou apagado, e um
-- valor antigo fora dos limites novos continua a poder ser usado: só se verifica
-- o que é novo ou o que muda.

-- =========================================================================
-- search_path: as tabelas temporárias ficam sempre para o fim
-- =========================================================================
-- Com `search_path = public`, o Postgres procura primeiro nas tabelas
-- temporárias da sessão. Com pg_temp escrito no fim, ninguém consegue pôr uma
-- tabela sua à frente de uma da app.
do $$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p
            where p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
              and not exists (select 1 from pg_depend d
                               where d.objid = p.oid and d.deptype = 'e') loop
    execute format('alter function %s set search_path = public, pg_temp', f);
  end loop;
end $$;

-- =========================================================================
-- A-05: o histórico de pontos é do próprio e do admin
-- =========================================================================
-- Quem aceita aparecer no ranking mostra aos outros só o total, que continua a
-- vir do space_dashboard. A app 1.0 só lê os eventos da própria pessoa.
alter policy points_select on public.points_events
  using (is_member(space_id) and (user_id = auth.uid() or is_admin(space_id)));

-- =========================================================================
-- A-06: despesas entre terceiros
-- =========================================================================
-- Igual à da 0034, mais a verificação de quem regista.
create or replace function public.create_expense(
  p_space uuid, p_title text, p_amount bigint, p_paid_by uuid,
  p_split split_method, p_participants jsonb,
  p_spent_at date default current_date,
  p_shopping_item uuid default null, p_task uuid default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare
  eid uuid; n int; total_w numeric;
begin
  if not is_member(p_space) then raise exception 'Não és membro deste espaço'; end if;
  if p_shopping_item is not null
     and not exists (select 1 from shopping_items
                      where id = p_shopping_item and space_id = p_space) then
    raise exception 'Item de compras inválido para este espaço' using errcode = '22023';
  end if;
  if p_task is not null
     and not exists (select 1 from tasks
                      where id = p_task and space_id = p_space) then
    raise exception 'Tarefa inválida para este espaço' using errcode = '22023';
  end if;
  if jsonb_typeof(p_participants) is distinct from 'array' then
    raise exception 'A despesa precisa de participantes';
  end if;
  n := jsonb_array_length(p_participants);
  if n = 0 then raise exception 'A despesa precisa de participantes'; end if;
  if exists (select 1 from jsonb_array_elements(p_participants) e
             where not exists (select 1 from space_members
                               where space_id = p_space and user_id = (e->>'user_id')::uuid))
     or not exists (select 1 from space_members where space_id = p_space and user_id = p_paid_by)
  then raise exception 'Todos os envolvidos têm de ser membros'; end if;
  -- C1 (A-06): quem regista pagou ou participa. Um admin regista por outros.
  if p_paid_by is distinct from auth.uid()
     and not exists (select 1 from jsonb_array_elements(p_participants) e
                      where (e->>'user_id')::uuid = auth.uid())
     and not is_admin(p_space) then
    raise exception 'Só registas despesas que pagaste ou em que participas' using errcode = '42501';
  end if;
  if p_split = 'exact' and exists (select 1 from jsonb_array_elements(p_participants) e
                                   where e->>'amount_cents' is null) then
    raise exception 'No rateio exato cada participante leva um valor';
  end if;
  if p_split = 'shares' and exists (
    select 1 from jsonb_array_elements(p_participants) e
    where coalesce((e->>'weight')::numeric, 1) <= 0
  ) then
    raise exception 'Os pesos têm de ser maiores do que zero' using errcode = '22023';
  end if;
  if exists (
    select 1 from jsonb_array_elements(p_participants) e
    where (p_split = 'shares' or e->>'weight' is not null)
      and not (
        coalesce((e->>'weight')::numeric, 1) between 0.01 and 999999.99
        and round(coalesce((e->>'weight')::numeric, 1), 2) = coalesce((e->>'weight')::numeric, 1)
      )
  ) then
    raise exception 'O peso do rateio tem de estar entre 0,01 e 999999,99 com até 2 casas decimais'
      using errcode = '22023';
  end if;

  insert into expenses (space_id, title, amount_cents, paid_by, split, spent_at,
                        shopping_item_id, task_id, created_by)
  values (p_space, p_title, p_amount, p_paid_by, p_split, p_spent_at,
          p_shopping_item, p_task, auth.uid())
  returning id into eid;

  if p_split = 'exact' then
    insert into expense_shares (expense_id, space_id, user_id, weight, amount_cents)
    select eid, p_space, (e->>'user_id')::uuid,
           coalesce((e->>'weight')::numeric, 1), (e->>'amount_cents')::bigint
      from jsonb_array_elements(p_participants) e;
  else
    -- Igual é um rateio por partes com o mesmo peso para todos.
    select sum(case when p_split = 'shares' then coalesce((e->>'weight')::numeric, 1) else 1 end)
      into total_w from jsonb_array_elements(p_participants) e;
    -- Maiores restos: cada um leva a parte inteira e os cêntimos que sobram vão,
    -- um a um, para quem perdeu mais. Em empate, primeiro para quem pagou.
    -- div e o resto exato evitam arredondamentos do numeric.
    insert into expense_shares (expense_id, space_id, user_id, weight, amount_cents)
    select eid, p_space, r.uid, r.w,
           r.base + case when r.pos <= p_amount - r.dado then 1 else 0 end
      from (
        select q.uid, q.w, q.base, sum(q.base) over () as dado,
               row_number() over (order by q.num - q.base * total_w desc,
                                           (q.uid = p_paid_by) desc, q.uid) as pos
          from (
            select s.uid, s.w, s.num, div(s.num, total_w) as base
              from (
                select (e->>'user_id')::uuid as uid,
                       coalesce((e->>'weight')::numeric, 1) as w,
                       p_amount * case when p_split = 'shares'
                                       then coalesce((e->>'weight')::numeric, 1) else 1 end as num
                  from jsonb_array_elements(p_participants) e
              ) s
          ) q
      ) r;
  end if;

  if (select sum(amount_cents) from expense_shares where expense_id = eid) is distinct from p_amount then
    raise exception 'As partes não somam o total';
  end if;
  return eid;
end $$;
revoke all on function public.create_expense(uuid, text, bigint, uuid, split_method, jsonb, date, uuid, uuid) from public, anon;
grant execute on function public.create_expense(uuid, text, bigint, uuid, split_method, jsonb, date, uuid, uuid) to authenticated;

-- =========================================================================
-- A-09 e A-15: limites de texto
-- =========================================================================
-- É um trigger e não um check para não prender o que já existe: com um check, uma
-- tarefa antiga só com espaços no título deixava de se poder concluir. Os limites
-- que já tinham check (títulos e nomes) ficam como estão.
--
-- Argumentos aos pares: a coluna e o máximo de caracteres, ou a coluna e
-- 'visible' para recusar um texto só com espaços.
create function public.check_text_limits() returns trigger
language plpgsql set search_path = public, pg_temp as $$
declare
  v_new jsonb := to_jsonb(new);
  v_old jsonb := case when tg_op = 'UPDATE' then to_jsonb(old) end;
  v_text text;
  i int := 0;
begin
  while i < tg_nargs loop
    v_text := v_new ->> tg_argv[i];
    if v_text is distinct from (v_old ->> tg_argv[i]) then
      if tg_argv[i + 1] = 'visible' then
        if v_text ~ '^\s+$' then
          raise exception 'O campo % precisa de texto', tg_argv[i] using errcode = '23514';
        end if;
      elsif char_length(v_text) > tg_argv[i + 1]::int then
        raise exception 'O campo % tem no máximo % caracteres', tg_argv[i], tg_argv[i + 1]
          using errcode = '23514';
      end if;
    end if;
    i := i + 2;
  end loop;
  return new;
end $$;
revoke all on function public.check_text_limits() from public, anon, authenticated;

create trigger check_text_limits before insert or update of name on public.spaces
  for each row execute function public.check_text_limits('name', 'visible');
create trigger check_text_limits before insert or update of name on public.zones
  for each row execute function public.check_text_limits('name', 'visible');
create trigger check_text_limits before insert or update of title, description on public.tasks
  for each row execute function public.check_text_limits('title', 'visible', 'description', '2000');
create trigger check_text_limits before insert or update of title on public.task_rules
  for each row execute function public.check_text_limits('title', 'visible');
create trigger check_text_limits before insert or update of title on public.expenses
  for each row execute function public.check_text_limits('title', 'visible');
create trigger check_text_limits before insert or update of name, unit on public.task_supplies
  for each row execute function public.check_text_limits('name', 'visible', 'unit', '20');
create trigger check_text_limits before insert or update of name, unit on public.shopping_items
  for each row execute function public.check_text_limits('name', 'visible', 'unit', '20');
-- A app aceita 200 letras visíveis, mas um só emoji pode valer 7 ou mais
-- caracteres aqui. Com 200, uma nota que a app 1.0 aceita podia ser recusada.
create trigger check_text_limits before insert or update of note on public.points_events
  for each row execute function public.check_text_limits('note', '500');
create trigger check_text_limits before insert or update of email on public.space_invites
  for each row execute function public.check_text_limits('email', '254');
create trigger check_text_limits before insert or update of avatar_url, locale on public.profiles
  for each row execute function public.check_text_limits('avatar_url', '2048', 'locale', '35');
create trigger check_text_limits before insert or update of name_key on public.floorplan_templates
  for each row execute function public.check_text_limits('name_key', 'visible', 'name_key', '80');
-- Passa a nome da divisão ao aplicar o modelo, e por isso tem o mesmo limite.
create trigger check_text_limits before insert or update of name_key on public.floorplan_template_zones
  for each row execute function public.check_text_limits('name_key', 'visible', 'name_key', '60');

-- =========================================================================
-- A-16: o código e a validade de um convite nascem sempre no servidor
-- =========================================================================
-- A app 1.0 manda space_id, invited_by e role.
revoke insert on table public.space_invites from authenticated;
grant insert (space_id, email, role, relationship, invited_by)
  on table public.space_invites to authenticated;

-- =========================================================================
-- A-17: divisões dentro da grelha e posições da rotação
-- =========================================================================
create function public.check_zone_in_grid() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  -- Mudar o nome de uma divisão antiga fora da grelha continua a funcionar.
  if tg_op = 'UPDATE' and (new.x, new.y, new.width, new.height)
     is not distinct from (old.x, old.y, old.width, old.height) then
    return new;
  end if;
  -- Contas em bigint, para números enormes darem este erro e não outro.
  if exists (select 1 from floorplans f
              where f.id = new.floorplan_id
                and (new.x::bigint + new.width > f.grid_cols
                     or new.y::bigint + new.height > f.grid_rows)) then
    raise exception 'A divisão não cabe na grelha da planta' using errcode = '23514';
  end if;
  return new;
end $$;
revoke all on function public.check_zone_in_grid() from public, anon, authenticated;
create trigger check_zone_in_grid before insert or update of x, y, width, height on public.zones
  for each row execute function public.check_zone_in_grid();

create function public.check_grid_holds_zones() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if (new.grid_cols < old.grid_cols or new.grid_rows < old.grid_rows)
     and exists (select 1 from zones z
                  where z.floorplan_id = new.id
                    and (z.x::bigint + z.width > new.grid_cols
                         or z.y::bigint + z.height > new.grid_rows)) then
    raise exception 'Há divisões que não cabem na grelha nova' using errcode = '23514';
  end if;
  return new;
end $$;
revoke all on function public.check_grid_holds_zones() from public, anon, authenticated;
create trigger check_grid_holds_zones before update of grid_cols, grid_rows on public.floorplans
  for each row execute function public.check_grid_holds_zones();

-- `not valid`: vale para tudo o que se grava a partir de agora, sem a migração
-- falhar se houver alguma linha antiga fora do limite.
alter table public.floorplan_template_zones add constraint floorplan_template_zones_in_grid
  check (x::bigint + width <= 48 and y::bigint + height <= 48) not valid;
alter table public.task_rule_members add constraint task_rule_members_position_check
  check ("position" >= 0) not valid;
