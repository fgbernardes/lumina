-- 0051: distribuição justa (bloco L2 do PLANO_LUMINA_2_0, ADR-042).
--
-- A Luma soma o que cada pessoa fez nos últimos 30 dias, em pontos: 20% para quem
-- concebeu, 20% para quem planeou e 60% para quem executou. Ajusta à
-- disponibilidade que cada uma indicou, tira quem está ausente e sugere quem tem
-- a carga mais baixa. Em caso de empate, segue a rotação.
--
-- É uma função nova. A luma_propose fica igual, porque a app 1.0 mostra uma
-- pré-visualização feita com as contas dela.

-- =========================================================================
-- Disponibilidade
-- =========================================================================
-- Cada pessoa indica a sua, por espaço. Sai com ela quando deixa o espaço. Não se
-- pergunta o motivo de uma ausência.
create table public.member_availability (
  space_id uuid not null,
  user_id uuid not null default auth.uid(),
  level text not null default 'all' check (level in ('all', 'half', 'little')),
  away_from date,
  away_until date,
  primary key (space_id, user_id),
  foreign key (space_id, user_id) references public.space_members (space_id, user_id) on delete cascade,
  constraint member_availability_away_check check (
    num_nonnulls(away_from, away_until) in (0, 2) and away_until >= away_from)
);
comment on table public.member_availability is
  'Quanto tempo cada pessoa tem (all, half ou little) e quando está ausente. Sem linha: tem todo o tempo.';
alter table public.member_availability enable row level security;
create policy member_availability_select on public.member_availability for select
  using (user_id = (select auth.uid()) or space_id in (select my_admin_space_ids()));
create policy member_availability_insert on public.member_availability for insert
  with check (user_id = (select auth.uid()));
create policy member_availability_update on public.member_availability for update
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy member_availability_delete on public.member_availability for delete
  using (user_id = (select auth.uid()));
revoke all on table public.member_availability from public, anon, authenticated;
grant select, delete on table public.member_availability to authenticated;
-- O user_id não se escreve: vem da sessão
grant insert (space_id, level, away_from, away_until), update (space_id, level, away_from, away_until)
  on table public.member_availability to authenticated;

-- =========================================================================
-- Carga de cada pessoa
-- =========================================================================
-- Só números inteiros, para a mesma história dar sempre a mesma conta: load são os
-- pontos vezes 100. A janela começa à meia-noite de Lisboa, para não mudar a meio
-- do dia.
create function public.luma_load(p_space uuid)
returns table (user_id uuid, conceived bigint, planned bigint, executed bigint, load bigint)
language sql stable security definer set search_path = public, pg_temp as $$
  select m.user_id, s.conceived, s.planned, s.executed, 20 * s.conceived + 20 * s.planned + 60 * s.executed
    from space_members m
   cross join lateral (
     select coalesce(sum(t.points) filter (where t.conceived_by = m.user_id), 0) as conceived,
            coalesce(sum(t.points) filter (where t.planned_by = m.user_id), 0) as planned,
            coalesce(sum(t.points) filter (where t.executed_by = m.user_id), 0) as executed
       from tasks t
      where t.space_id = p_space and t.status = 'done'
        and t.completed_at >= ((now() at time zone 'Europe/Lisbon')::date - 30)::timestamp at time zone 'Europe/Lisbon') s
   where m.space_id = p_space
$$;
revoke all on function public.luma_load(uuid) from public, anon, authenticated;

-- O que a app mostra: um admin vê todos, os outros só a sua linha.
create function public.luma_workload(p_space uuid)
returns table (user_id uuid, conceived bigint, planned bigint, executed bigint, total numeric, level text)
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if not is_member(p_space) then
    raise exception 'Não és membro deste espaço' using errcode = '42501';
  end if;
  return query
    select l.user_id, l.conceived, l.planned, l.executed, round(l.load / 100.0, 1), coalesce(a.level, 'all')
      from luma_load(p_space) l
      left join member_availability a on a.space_id = p_space and a.user_id = l.user_id
     where l.user_id = auth.uid() or is_admin(p_space)
     order by l.user_id;
end $$;

-- =========================================================================
-- Propor
-- =========================================================================
-- Parte da proposta de sempre (as mesmas datas, regras e recusas) e escolhe outra
-- vez a pessoa de cada tarefa em rotação. O motivo não leva nomes: a app já mostra
-- a pessoa ao lado, e assim nada fica para trás se ela apagar a conta.
create function public.luma_propose_fair(p_space uuid, p_start date, p_end date) returns uuid
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_id uuid := luma_propose(p_space, p_start, p_end);
  v_fair boolean;
  v_loads jsonb;
  v_day text;
  i record;
  c record;
begin
  select count(*) >= 10 into v_fair from tasks
   where space_id = p_space and status = 'done'
     and completed_at >= ((now() at time zone 'Europe/Lisbon')::date - 30)::timestamp at time zone 'Europe/Lisbon';
  select jsonb_object_agg(user_id, load) into v_loads from luma_load(p_space);

  for i in
    select x.id, x.day, r.id as rule_id, r.mode, r.points, x.assignee_id,
           r.rotation_index + row_number() over (partition by r.id order by x.day) - 1 as turn
      from (select it.*, (it.due_at at time zone 'Europe/Lisbon')::date as day from luma_proposal_items it) x
      join task_rules r on r.id = x.rule_id
     where x.proposal_id = v_id
     -- em cada dia, primeiro as que têm sempre a mesma pessoa
     order by x.day, r.mode = 'rotation', r.created_at, r.id
  loop
    v_day := (array['na segunda-feira', 'na terça-feira', 'na quarta-feira', 'na quinta-feira',
                    'na sexta-feira', 'no sábado', 'no domingo'])[extract(isodow from i.day)];
    if i.mode = 'fixed' then
      if exists (select 1 from member_availability
                  where space_id = p_space and user_id = i.assignee_id and i.day between away_from and away_until) then
        update luma_proposal_items
           set reason = 'Esta tarefa é sempre da mesma pessoa, que está ausente ' || v_day || '.' where id = i.id;
      end if;
      select i.assignee_id as user_id into c;
    else
      select p.user_id, p.people, count(*) over () as available, count(*) over (partition by p.weighted) as tied
        into c
        from (
          select m.user_id, count(*) over () as people,
                 -- lugar na rotação a contar de quem vem a seguir
                 mod(row_number() over (order by m.position) - 1 - i.turn % count(*) over () + count(*) over (),
                     count(*) over ()) as seat,
                 -- metade do tempo faz a carga pesar o dobro, e pouco tempo o quádruplo
                 case when v_fair then coalesce((v_loads ->> m.user_id::text)::bigint, 0)
                   * case a.level when 'half' then 2 when 'little' then 4 else 1 end else 0 end as weighted,
                 coalesce(i.day between a.away_from and a.away_until, false) as away
            from task_rule_members m
            left join member_availability a on a.space_id = p_space and a.user_id = m.user_id
           where m.rule_id = i.rule_id) p
       where not p.away
       order by p.weighted, p.seat
       limit 1;
      update luma_proposal_items
         set assignee_id = c.user_id,
             reason = case
               when c.user_id is null then
                 'Ninguém da rotação está disponível ' || v_day || '. Escolhe alguém, ou a tarefa não é criada.'
               when c.people = 1 then 'É a única pessoa nesta rotação.'
               when c.available = 1 then 'É a única pessoa da rotação disponível ' || v_day || '.'
               when not v_fair then
                 'Segui a rotação, porque houve menos de 10 tarefas concluídas nos últimos 30 dias.'
               when c.tied > 1 then 'Há um empate na carga, por isso segui a rotação.'
               else 'Tem a menor carga para a disponibilidade que indicou, a contar com os últimos 30 dias e esta proposta. Está disponível '
                    || v_day || '.' end
       where id = i.id;
    end if;
    -- O que já foi sugerido conta, para não calhar tudo à mesma pessoa
    if c.user_id is not null then
      v_loads := jsonb_set(v_loads, array[c.user_id::text],
        to_jsonb(coalesce((v_loads ->> c.user_id::text)::bigint, 0) + 60 * i.points));
    end if;
  end loop;
  return v_id;
end $$;

-- O admin pode trocar a pessoa antes de aprovar
create function public.luma_reassign_item(p_item uuid, p_user uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare p luma_proposals;
begin
  select lp.* into p from luma_proposals lp join luma_proposal_items it on it.proposal_id = lp.id
   where it.id = p_item for update of lp;
  if not found or not is_admin(p.space_id) then
    raise exception 'Só admins trocam a pessoa de uma proposta' using errcode = '42501';
  end if;
  if p.status <> 'pending' then
    raise exception 'Esta proposta já foi revista' using errcode = 'PT409';
  end if;
  if not exists (select 1 from space_members where space_id = p.space_id and user_id = p_user) then
    raise exception 'A pessoa tem de ser membro do espaço' using errcode = '22023';
  end if;
  update luma_proposal_items set assignee_id = p_user, reason = 'Escolha de um admin.' where id = p_item;
end $$;

revoke all on function public.luma_workload(uuid), public.luma_propose_fair(uuid, date, date),
  public.luma_reassign_item(uuid, uuid) from public, anon;
grant execute on function public.luma_workload(uuid), public.luma_propose_fair(uuid, date, date),
  public.luma_reassign_item(uuid, uuid) to authenticated;
