-- 0044: pedidos sem repetição e ecrãs desatualizados (bloco C2 do
-- PLANO_LUMINA_2_0).
--
-- Corrige A-07 e A-08 da AUDITORIA_SEGURANCA_E_QA_1_0. As funções novas têm
-- nomes novos, e a app 1.0 continua a usar as de sempre, sem mudar nada.

-- =========================================================================
-- A-07: cada pedido tem um número único
-- =========================================================================
-- A app escolhe o número uma vez, antes da primeira tentativa, e manda sempre o
-- mesmo até ter resposta. Os pedidos da app 1.0 ficam com null e não se
-- comparam entre si.
alter table public.expenses add column request_id uuid;
alter table public.settlements add column request_id uuid;
comment on column public.expenses.request_id is
  'Número do pedido que criou a despesa. Null nos pedidos da app 1.0.';
comment on column public.settlements.request_id is
  'Número do pedido que criou o acerto. Null nos pedidos da app 1.0.';
create unique index expenses_request_idx on public.expenses (created_by, request_id)
  where request_id is not null;
create unique index settlements_request_idx on public.settlements (created_by, request_id)
  where request_id is not null;

create function public.create_expense_once(
  p_request_id uuid, p_space uuid, p_title text, p_amount bigint, p_paid_by uuid,
  p_split split_method, p_participants jsonb,
  p_spent_at date default current_date,
  p_shopping_item uuid default null, p_task uuid default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
  e expenses;
begin
  if auth.uid() is null then raise exception 'Sessão necessária' using errcode = '28000'; end if;
  if p_request_id is null then
    raise exception 'O pedido precisa de um número' using errcode = '22023';
  end if;
  -- Dois pedidos iguais ao mesmo tempo: o segundo espera e já encontra a despesa.
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text || p_request_id::text, 0));

  select * into e from expenses where created_by = auth.uid() and request_id = p_request_id;
  if not found then
    v_id := create_expense(p_space, p_title, p_amount, p_paid_by, p_split, p_participants,
                           p_spent_at, p_shopping_item, p_task);
    update expenses set request_id = p_request_id where id = v_id;
    return v_id;
  end if;

  -- Só se compara o que nunca muda depois de criada. O título e a data podem ter
  -- sido corrigidos entretanto, e o pedido continua a ser o mesmo.
  if not is_member(e.space_id)
     or (e.space_id, e.amount_cents, e.paid_by, e.split)
        is distinct from (p_space, p_amount, p_paid_by, p_split)
     or jsonb_typeof(p_participants) is distinct from 'array'
     or exists (
       select 1
         from (select (j ->> 'user_id')::uuid as user_id, coalesce((j ->> 'weight')::numeric, 1) as weight,
                      (j ->> 'amount_cents')::bigint as amount_cents
                 from jsonb_array_elements(p_participants) j) p
         full join (select user_id, weight, amount_cents from expense_shares where expense_id = e.id) s
           using (user_id)
        where p.weight is distinct from s.weight
           or (p_split = 'exact' and p.amount_cents is distinct from s.amount_cents)) then
    raise exception 'Este número de pedido já foi usado noutra despesa' using errcode = '22023';
  end if;
  return e.id;
end $$;
revoke all on function public.create_expense_once(uuid, uuid, text, bigint, uuid, split_method, jsonb, date, uuid, uuid) from public, anon;
grant execute on function public.create_expense_once(uuid, uuid, text, bigint, uuid, split_method, jsonb, date, uuid, uuid) to authenticated;

-- Corre com o papel de quem pede: quem pode registar um acerto continua a ser
-- decidido pela política settlements_insert.
create function public.create_settlement_once(
  p_request_id uuid, p_space uuid, p_from uuid, p_to uuid, p_amount bigint)
returns uuid language plpgsql set search_path = public, pg_temp as $$
declare
  v_id uuid;
  s settlements;
begin
  if auth.uid() is null then raise exception 'Sessão necessária' using errcode = '28000'; end if;
  if p_request_id is null then
    raise exception 'O pedido precisa de um número' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text || p_request_id::text, 0));

  select * into s from settlements where created_by = auth.uid() and request_id = p_request_id;
  if not found then
    insert into settlements (space_id, from_user, to_user, amount_cents, created_by, request_id)
    values (p_space, p_from, p_to, p_amount, auth.uid(), p_request_id)
    returning id into v_id;
    return v_id;
  end if;

  if (s.space_id, s.from_user, s.to_user, s.amount_cents)
     is distinct from (p_space, p_from, p_to, p_amount) then
    raise exception 'Este número de pedido já foi usado noutro acerto' using errcode = '22023';
  end if;
  return s.id;
end $$;
revoke all on function public.create_settlement_once(uuid, uuid, uuid, uuid, bigint) from public, anon;
grant execute on function public.create_settlement_once(uuid, uuid, uuid, uuid, bigint) to authenticated;

-- =========================================================================
-- A-08: tarefas e ecrãs desatualizados
-- =========================================================================
-- PT409 chega à app como conflito (HTTP 409), como já acontece na decoração.

-- Vale para todas as apps, incluindo a 1.0. Nenhum ecrã oferece começar ou
-- cancelar uma tarefa já confirmada: se o pedido chega, o ecrã está antigo.
-- Corre depois da guard_task_update (ordem alfabética), que já recusou quem não
-- é admin.
create function public.guard_verified_task() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;
  if old.verified_at is not null and new.status in ('in_progress', 'cancelled') then
    raise exception 'Esta tarefa já foi confirmada. Reabre-a primeiro' using errcode = 'PT409';
  end if;
  return new;
end $$;
revoke all on function public.guard_verified_task() from public, anon, authenticated;
create trigger guard_verified_task before update of status on public.tasks
  for each row execute function public.guard_verified_task();

-- Muda o estado só se a tarefa ainda está como o ecrã a mostrou. Reabrir uma
-- tarefa confirmada passa por aqui: um ecrã antigo de antes da confirmação traz
-- outro updated_at e é recusado. Devolve o updated_at novo.
create function public.set_task_status(
  p_task uuid, p_status task_status, p_expected_updated_at timestamptz)
returns timestamptz language plpgsql set search_path = public, pg_temp as $$
declare v_updated timestamptz;
begin
  select updated_at into v_updated from tasks where id = p_task for update;
  if not found then
    raise exception 'Sem permissão para mudar esta tarefa' using errcode = '42501';
  end if;
  if v_updated is distinct from p_expected_updated_at then
    raise exception 'A tarefa foi alterada por outra pessoa' using errcode = 'PT409';
  end if;
  update tasks set status = p_status where id = p_task returning updated_at into v_updated;
  return v_updated;
end $$;
revoke all on function public.set_task_status(uuid, task_status, timestamptz) from public, anon;
grant execute on function public.set_task_status(uuid, task_status, timestamptz) to authenticated;

-- Confirma só se a tarefa ainda está como o ecrã a mostrou (o mesmo responsável,
-- os mesmos pontos, o mesmo prazo). É SECURITY DEFINER porque quem confirma pode
-- ver a tarefa sem a poder alterar. As regras são todas da verify_task.
create function public.verify_task_if_current(p_task uuid, p_expected_updated_at timestamptz)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare t tasks;
begin
  select * into t from tasks where id = p_task for update;
  -- Só diz que mudou a quem a pode ver. Aos outros, a verify_task dá o erro.
  if found and t.updated_at is distinct from p_expected_updated_at
     and is_member(t.space_id)
     and (can_see(t.space_id, 'others_tasks')
          or coalesce(t.created_by = auth.uid(), false)
          or coalesce(t.assignee_id = auth.uid(), false)) then
    raise exception 'A tarefa foi alterada por outra pessoa' using errcode = 'PT409';
  end if;
  perform verify_task(p_task);
end $$;
revoke all on function public.verify_task_if_current(uuid, timestamptz) from public, anon;
grant execute on function public.verify_task_if_current(uuid, timestamptz) to authenticated;
