-- 0014: o executor de uma tarefa (R-01 d)
-- Fecha dois achados das auditorias do Claude de 10/12 e 13/12/2026, mais
-- uma variante encontrada ao testar o N3:
--
-- A2 (alta): ao reabrir uma tarefa ainda por confirmar, o executed_by da
-- pessoa anterior ficava lá. Quem voltasse a concluir não ficava como
-- executor (o coalesce do validate_task mantinha o antigo) e a confirmação
-- dava os pontos à pessoa errada. O reset_verification (0004) só limpava o
-- executor quando a tarefa já estava confirmada.
--
-- N3 (média): o admin trocava o executor de uma tarefa JÁ CONFIRMADA. Ao
-- reabrir, o reset_verification estornava os pontos a quem estivesse no
-- executed_by nessa altura: quem recebeu ficava com os pontos e o outro com
-- pontos negativos. Agora, para corrigir o executor de uma tarefa
-- confirmada, reabre-se primeiro (o estorno vai para quem recebeu) e só
-- depois se corrige.
--
-- Variante do N3: o admin podia limpar verified_at/verified_by por update
-- direto sem reabrir. Sem confirmação, o reset_verification já não estorna
-- nada ao reabrir, e quem recebeu ficava com os pontos para sempre. A
-- confirmação passa a mudar só pela verify_task e pelo reabrir, para todos.
--
-- O resto do validate_task (0006) e do guard_task_update (0012) fica igual.

-- A2: sair de "concluída" limpa sempre o executor. A limpeza vem antes da
-- verificação de pertença, para reabrir não falhar por causa de um executor
-- que já saiu do espaço.
create or replace function public.validate_task() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' and old.status = 'done' and new.status <> 'done' then
    new.executed_by := null;
  end if;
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
    new.created_by := coalesce(auth.uid(), new.created_by);
    new.conceived_by := coalesce(new.conceived_by, new.created_by);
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

-- N3: nem o admin troca o executor de uma tarefa confirmada, nem mexe na
-- confirmação por update direto
create or replace function public.guard_task_update() returns trigger
language plpgsql set search_path = public as $$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  -- Identidade da tarefa: ninguém muda por update direto, nem o admin
  if new.space_id is distinct from old.space_id then
    raise exception 'Uma tarefa não muda de espaço' using errcode = '42501';
  end if;
  if new.created_by is distinct from old.created_by
     or new.created_at is distinct from old.created_at then
    raise exception 'O autor e a data de criação de uma tarefa não mudam'
      using errcode = '42501';
  end if;

  -- Confirmação: só a verify_task a escreve e só o reabrir a limpa
  -- (o reset_verification corre depois deste trigger)
  if new.verified_at is distinct from old.verified_at
     or new.verified_by is distinct from old.verified_by then
    raise exception 'A confirmação só se faz com verify_task' using errcode = '42501';
  end if;

  -- N3: numa tarefa confirmada, o executor só muda depois de reabrir
  if old.verified_at is not null
     and new.executed_by is distinct from old.executed_by then
    raise exception 'Reabre a tarefa antes de mudar quem a fez'
      using errcode = '42501';
  end if;

  if is_admin(old.space_id) then
    return new;
  end if;

  if new.conceived_by is distinct from old.conceived_by then
    raise exception 'Só admins mudam quem concebeu uma tarefa' using errcode = '42501';
  end if;
  if new.rule_id is distinct from old.rule_id then
    raise exception 'Só a Luma liga uma tarefa a uma regra' using errcode = '42501';
  end if;
  if new.executed_by is distinct from old.executed_by then
    raise exception 'Só admins mudam quem fez uma tarefa' using errcode = '42501';
  end if;
  if new.completed_at is distinct from old.completed_at then
    raise exception 'A data de conclusão é automática' using errcode = '42501';
  end if;
  if new.due_at is distinct from old.due_at
     and (old.status = 'done' or new.status = 'done') then
    raise exception 'O prazo não muda numa tarefa concluída' using errcode = '42501';
  end if;
  return new;
end $$;

-- Mantém os grants da 0009 e da 0012 (create or replace não os muda, mas
-- fica explícito)
revoke all on function public.validate_task() from public, anon, authenticated;
revoke all on function public.guard_task_update() from public, anon, authenticated;
