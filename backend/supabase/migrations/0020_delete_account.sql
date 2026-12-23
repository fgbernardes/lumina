-- 0020: apagar a conta (R-01 f, parte 2: decisão 8, decisão 29 com pendente 30, Q2)
--
-- Decisão 8 (13/12/2026): apagar a conta remove o que é pessoal (auth.users,
-- perfil, pontos e linhas de space_members) e deixa despesas e acertos marcados
-- como «Membro removido» nos saldos, para os saldos dos outros continuarem a
-- fechar a zero.
--
-- Decisão 29 (20/12/2026, confirmada a 21/12/2026 pela decisão 33) e pendente
-- 30 (20/12/2026): quando o owner apaga a conta, a posse passa sozinha ao
-- primeiro membro atual que o owner adicionou (space_members.added_by, por
-- ordem de joined_at); se esse já saiu, ao segundo, e assim por diante; se não
-- restar ninguém adicionado pelo owner, passa ao membro atual mais antigo; quem
-- recebe a posse fica também admin; se não restar mais ninguém no espaço, o
-- espaço é apagado com a conta.
--
-- Q2 (revisão do Claude de 20/12/2026): o bypass por auth.uid() nulo do
-- guard_owner não vale dentro de funções SECURITY DEFINER chamadas por
-- authenticated. Agora o bypass aceita uma definição local de transação
-- (lumina.owner_handover = 'on') apenas quando current_user não é
-- authenticated nem anon, impedindo forja direta por utilizadores.

-- 1. Registar quem adicionou cada membro (decisão 29, ponto 3)
alter table public.space_members
  add column if not exists added_by uuid references auth.users(id) on delete set null;

create or replace function public.accept_invite(p_token text) returns uuid
language plpgsql security definer set search_path = public as $$
declare inv space_invites;
begin
  select * into inv from space_invites
   where token = p_token and accepted_at is null and expires_at > now()
   for update;
  if not found then raise exception 'Convite inválido ou expirado'; end if;
  insert into space_members (space_id, user_id, role, relationship, added_by)
  values (inv.space_id, auth.uid(), inv.role, inv.relationship, inv.invited_by)
  on conflict do nothing;
  update space_invites set accepted_at = now() where id = inv.id;
  return inv.space_id;
end $$;
revoke all on function public.accept_invite(text) from public, anon;
grant execute on function public.accept_invite(text) to authenticated;

-- 2. Rever chaves estrangeiras para auth.users sem ON DELETE
do $$
declare
  r record;
begin
  -- Remover FKs antigas para auth.users nas tabelas e colunas alvo
  for r in
    select c.conname, c.conrelid::regclass as tbl, a.attname as col
      from pg_constraint c
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
     where c.contype = 'f'
       and c.confrelid = 'auth.users'::regclass
       and (
            (c.conrelid = 'public.spaces'::regclass and a.attname = 'created_by')
         or (c.conrelid = 'public.space_invites'::regclass and a.attname = 'invited_by')
         or (c.conrelid = 'public.tasks'::regclass and a.attname = 'created_by')
         or (c.conrelid = 'public.points_events'::regclass and a.attname = 'created_by')
         or (c.conrelid = 'public.task_rules'::regclass and a.attname = 'conceived_by')
         or (c.conrelid = 'public.luma_proposals'::regclass and a.attname = 'reviewed_by')
         or (c.conrelid = 'public.luma_proposal_items'::regclass and a.attname = 'assignee_id')
         or (c.conrelid = 'public.expenses'::regclass and a.attname in ('paid_by', 'created_by'))
         or (c.conrelid = 'public.expense_shares'::regclass and a.attname = 'user_id')
         or (c.conrelid = 'public.settlements'::regclass and a.attname in ('from_user', 'to_user', 'created_by'))
       )
  loop
    execute format('alter table %s drop constraint %I', r.tbl, r.conname);
  end loop;
end $$;

-- Colunas de autoria/referência passam a nullable com ON DELETE SET NULL
alter table public.spaces alter column created_by drop not null;
alter table public.spaces
  add constraint spaces_created_by_fkey foreign key (created_by) references auth.users(id) on delete set null;

alter table public.space_invites alter column invited_by drop not null;
alter table public.space_invites
  add constraint space_invites_invited_by_fkey foreign key (invited_by) references auth.users(id) on delete set null;

alter table public.tasks drop constraint if exists created_by_or_rule;
alter table public.tasks alter column created_by drop not null;
alter table public.tasks
  add constraint tasks_created_by_fkey foreign key (created_by) references auth.users(id) on delete set null;

alter table public.points_events
  add constraint points_events_created_by_fkey foreign key (created_by) references auth.users(id) on delete set null;

alter table public.task_rules
  add constraint task_rules_conceived_by_fkey foreign key (conceived_by) references auth.users(id) on delete set null;

alter table public.luma_proposals
  add constraint luma_proposals_reviewed_by_fkey foreign key (reviewed_by) references auth.users(id) on delete set null;

alter table public.luma_proposal_items alter column assignee_id drop not null;
alter table public.luma_proposal_items
  add constraint luma_proposal_items_assignee_id_fkey foreign key (assignee_id) references auth.users(id) on delete set null;

alter table public.expenses alter column created_by drop not null;
alter table public.expenses
  add constraint expenses_created_by_fkey foreign key (created_by) references auth.users(id) on delete set null;

alter table public.settlements alter column created_by drop not null;
alter table public.settlements
  add constraint settlements_created_by_fkey foreign key (created_by) references auth.users(id) on delete set null;

-- expenses.paid_by, expense_shares.user_id, settlements.from_user e settlements.to_user
-- ficam sem FK para auth.users para manter o uuid opaco na contabilidade quando
-- a conta é apagada (os novos movimentos continuam validados em create_expense e
-- settlements_insert via space_members / belongs_or_belonged).

-- 3. guard_owner com suporte seguro a funções SECURITY DEFINER (Q2)
create or replace function public.guard_owner() returns trigger
language plpgsql set search_path = public as $$
begin
  if current_user not in ('authenticated', 'anon')
     and (auth.uid() is null or current_setting('lumina.owner_handover', true) = 'on') then
    return coalesce(new, old);
  end if;
  if tg_op = 'DELETE' and not exists (select 1 from spaces where id = old.space_id) then
    return old;
  end if;
  if old.relationship = 'owner' and (
       auth.uid() <> old.user_id
    -- sem outro admin, quem trava é o ensure_admin_left (mensagem de sempre)
    or (tg_op = 'DELETE' and exists (select 1 from space_members
          where space_id = old.space_id and role = 'admin' and user_id <> old.user_id))
    or new.role <> 'admin' or new.relationship <> 'owner'
    or new.user_id <> old.user_id or new.space_id <> old.space_id
  ) then
    raise exception 'Só o dono mexe na posse do espaço, e só a passa com a passagem de posse'
      using errcode = '42501';
  end if;
  if tg_op = 'UPDATE' and old.relationship <> 'owner' and new.relationship = 'owner' then
    raise exception 'Só o dono mexe na posse do espaço' using errcode = '42501';
  end if;
  return coalesce(new, old);
end $$;
revoke all on function public.guard_owner() from public, anon, authenticated;

-- 4. Passagem automática de posse e limpeza ao apagar a conta (decisões 8, 29 e 30)
create or replace function public.handle_user_deleted() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_space_id uuid;
  v_next_owner uuid;
begin
  -- Desativar regras fixas da Luma atribuídas a este utilizador para não violar o check
  update public.task_rules
     set active = false, fixed_user_id = null
   where fixed_user_id = old.id and mode = 'fixed';

  perform set_config('lumina.owner_handover', 'on', true);
  begin
    for v_space_id in
      select space_id
        from public.space_members
       where user_id = old.id and relationship = 'owner'
    loop
      -- 1ª prioridade: primeiro membro atual adicionado pelo owner
      select user_id into v_next_owner
        from public.space_members
       where space_id = v_space_id
         and user_id <> old.id
         and added_by = old.id
       order by joined_at asc, user_id asc
       limit 1;

      -- 2ª prioridade (pendente 30): membro atual mais antigo
      if v_next_owner is null then
        select user_id into v_next_owner
          from public.space_members
         where space_id = v_space_id
           and user_id <> old.id
         order by joined_at asc, user_id asc
         limit 1;
      end if;

      if v_next_owner is not null then
        update public.space_members
           set relationship = 'owner', role = 'admin'
         where space_id = v_space_id and user_id = v_next_owner;

        delete from public.space_members
         where space_id = v_space_id and user_id = old.id;
      else
        -- Sem mais ninguém no espaço: o espaço é apagado com a conta
        delete from public.spaces where id = v_space_id;
      end if;
    end loop;

    -- Limpar added_by dentro da janela (evita que ON DELETE SET NULL dispare guard_owner sobre o novo owner)
    update public.space_members set added_by = null where added_by = old.id;
  exception when others then
    perform set_config('lumina.owner_handover', '', true);
    raise;
  end;
  perform set_config('lumina.owner_handover', '', true);

  return old;
end $$;
revoke all on function public.handle_user_deleted() from public, anon, authenticated;

drop trigger if exists on_auth_user_deleted on auth.users;
create trigger on_auth_user_deleted before delete on auth.users
  for each row execute function public.handle_user_deleted();

-- 5. RPC para o próprio utilizador autenticado apagar a sua conta
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Sessão necessária' using errcode = '28000';
  end if;
  delete from auth.users where id = v_uid;
end $$;
revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- 6. space_dashboard: saldos sem perfil (conta apagada) mostram «Membro removido»
create or replace function public.space_dashboard(p_space uuid)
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
    'ranking', (select coalesce(jsonb_agg(jsonb_build_object('user_id', r.user_id,
                                          'display_name', coalesce(nullif(btrim(p.display_name), ''), 'Membro'),
                                          'total', r.total)
                                          order by r.total desc, r.user_id), '[]'::jsonb)
                  from (select m.user_id, coalesce(sum(e.points), 0)::int as total
                          from space_members m
                          left join points_events e on e.space_id = m.space_id and e.user_id = m.user_id
                         where m.space_id = p_space and m.show_in_ranking
                         group by m.user_id) r
                  left join profiles p on p.id = r.user_id),
    -- saldos de todos só com can_see_expenses (admins: sempre); senão null
    'balances', case when can_see(p_space, 'expenses') then
                  (select coalesce(jsonb_agg(jsonb_build_object('user_id', b.user_id,
                                     'display_name', case
                                       when p.id is null then 'Membro removido'
                                       else coalesce(nullif(btrim(p.display_name), ''), 'Membro')
                                     end,
                                     'balance_cents', b.balance_cents) order by b.user_id), '[]'::jsonb)
                     from (select user_id, sum(delta)::bigint as balance_cents from (
                             select paid_by as user_id, amount_cents as delta from expenses where space_id = p_space
                             union all select user_id, -amount_cents from expense_shares where space_id = p_space
                             union all select from_user, amount_cents from settlements where space_id = p_space
                             union all select to_user, -amount_cents from settlements where space_id = p_space
                           ) x group by user_id) b
                     left join profiles p on p.id = b.user_id)
                else null end);
end $$;
revoke all on function public.space_dashboard(uuid) from public, anon;
grant execute on function public.space_dashboard(uuid) to authenticated;
