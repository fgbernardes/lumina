-- 0045: regras de acesso mais rápidas e índices (bloco C3 do PLANO_LUMINA_2_0).
--
-- As regras dão exatamente os mesmos resultados. Até aqui, is_member, is_admin e
-- can_see corriam uma vez por cada linha lida, e cada uma fazia a sua consulta.
-- Agora a lista dos espaços da pessoa é calculada uma vez por pedido e as linhas
-- só se comparam com ela.
--
-- Só muda o USING (o que se lê, altera e apaga). O WITH CHECK (o que se grava)
-- fica como estava, porque se avalia só para as linhas gravadas.

-- =========================================================================
-- Os espaços de quem pergunta
-- =========================================================================
-- São SECURITY DEFINER pela mesma razão da is_member: a política de
-- space_members usa-as, e com o papel de quem pergunta chamava-se a si própria.
create function public.my_space_ids() returns setof uuid
language sql stable security definer rows 10 set search_path = public, pg_temp as $$
  select space_id from space_members where user_id = auth.uid();
$$;

create function public.my_admin_space_ids() returns setof uuid
language sql stable security definer rows 10 set search_path = public, pg_temp as $$
  select space_id from space_members where user_id = auth.uid() and role = 'admin';
$$;

-- As mesmas condições da can_see
create function public.my_visible_space_ids(flag text) returns setof uuid
language sql stable security definer rows 10 set search_path = public, pg_temp as $$
  select space_id from space_members
   where user_id = auth.uid()
     and (role = 'admin'
          or (flag = 'expenses' and can_see_expenses)
          or (flag = 'others_tasks' and can_see_others_tasks));
$$;

revoke all on function public.my_space_ids(), public.my_admin_space_ids(),
  public.my_visible_space_ids(text) from public, anon;
grant execute on function public.my_space_ids(), public.my_admin_space_ids(),
  public.my_visible_space_ids(text) to authenticated;

-- =========================================================================
-- Tarefas e compras
-- =========================================================================
alter policy tasks_select on public.tasks
  using (space_id in (select my_space_ids())
         and (assignee_id = (select auth.uid())
              or created_by = (select auth.uid())
              or space_id in (select my_visible_space_ids('others_tasks'))));
alter policy tasks_update on public.tasks
  using (space_id in (select my_space_ids())
         and (space_id in (select my_admin_space_ids())
              or assignee_id = (select auth.uid())
              or created_by = (select auth.uid())));
alter policy tasks_delete on public.tasks
  using (space_id in (select my_space_ids())
         and (space_id in (select my_admin_space_ids())
              or (created_by = (select auth.uid()) and verified_at is null)));
alter policy supplies_write on public.task_supplies
  using (exists (select 1 from tasks t
                  where t.id = task_supplies.task_id
                    and (t.space_id in (select my_admin_space_ids())
                         or t.assignee_id = (select auth.uid())
                         or t.created_by = (select auth.uid()))));
alter policy shopping_select on public.shopping_items
  using (space_id in (select my_space_ids()));
alter policy shopping_update on public.shopping_items
  using (space_id in (select my_space_ids()));
alter policy shopping_delete on public.shopping_items
  using (space_id in (select my_space_ids())
         and (space_id in (select my_admin_space_ids()) or added_by = (select auth.uid())));

-- =========================================================================
-- Pontos, despesas e acertos
-- =========================================================================
alter policy points_select on public.points_events
  using (space_id in (select my_space_ids())
         and (user_id = (select auth.uid()) or space_id in (select my_admin_space_ids())));
alter policy expenses_select on public.expenses
  using (space_id in (select my_space_ids())
         and (space_id in (select my_visible_space_ids('expenses'))
              or paid_by = (select auth.uid())
              or id in (select s.expense_id from expense_shares s
                         where s.user_id = (select auth.uid()))));
alter policy expenses_update on public.expenses
  using (space_id in (select my_space_ids())
         and (space_id in (select my_admin_space_ids()) or created_by = (select auth.uid())));
alter policy expenses_delete on public.expenses
  using (space_id in (select my_space_ids())
         and (space_id in (select my_admin_space_ids())
              or (created_by = (select auth.uid()) and paid_by = (select auth.uid()))));
alter policy shares_select on public.expense_shares
  using (space_id in (select my_space_ids())
         and (space_id in (select my_visible_space_ids('expenses'))
              or user_id = (select auth.uid())));
alter policy settlements_select on public.settlements
  using (space_id in (select my_space_ids())
         and (space_id in (select my_visible_space_ids('expenses'))
              or from_user = (select auth.uid())
              or to_user = (select auth.uid())));
alter policy settlements_delete on public.settlements
  using (space_id in (select my_space_ids()) and space_id in (select my_admin_space_ids()));

-- =========================================================================
-- Espaços, membros, convites e perfis
-- =========================================================================
alter policy spaces_select on public.spaces using (id in (select my_space_ids()));
alter policy members_select on public.space_members using (space_id in (select my_space_ids()));
alter policy members_update on public.space_members using (space_id in (select my_admin_space_ids()));
alter policy members_delete on public.space_members
  using (space_id in (select my_admin_space_ids()) or user_id = (select auth.uid()));
alter policy invites_admin on public.space_invites using (space_id in (select my_admin_space_ids()));
alter policy profiles_select on public.profiles
  using (id = (select auth.uid())
         or id in (select m.user_id from space_members m where m.space_id in (select my_space_ids())));
alter policy profiles_update on public.profiles using (id = (select auth.uid()));
alter policy avatars_select on public.avatars
  using (owner_id = (select auth.uid())
         or owner_id in (select m.user_id from space_members m where m.space_id in (select my_space_ids())));
alter policy avatars_update on public.avatars using (owner_id = (select auth.uid()));
alter policy avatars_delete on public.avatars using (owner_id = (select auth.uid()));

-- =========================================================================
-- Planta e decoração
-- =========================================================================
alter policy floorplans_select on public.floorplans using (space_id in (select my_space_ids()));
alter policy floorplans_admin on public.floorplans using (space_id in (select my_admin_space_ids()));
alter policy zones_select on public.zones using (space_id in (select my_space_ids()));
alter policy zones_admin on public.zones using (space_id in (select my_admin_space_ids()));
alter policy zone_styles_select on public.zone_styles using (space_id in (select my_space_ids()));
alter policy zone_styles_admin on public.zone_styles using (space_id in (select my_admin_space_ids()));
alter policy zone_objects_select on public.zone_objects using (space_id in (select my_space_ids()));
alter policy zone_objects_admin on public.zone_objects using (space_id in (select my_admin_space_ids()));
alter policy zone_plants_select on public.zone_plants using (space_id in (select my_space_ids()));
alter policy zone_plants_care on public.zone_plants using (space_id in (select my_space_ids()));
alter policy templates_select on public.floorplan_templates
  using (space_id is null or space_id in (select my_space_ids()));
alter policy templates_admin on public.floorplan_templates
  using (space_id in (select my_admin_space_ids()));
alter policy tzones_select on public.floorplan_template_zones
  using (exists (select 1 from floorplan_templates t
                  where t.id = floorplan_template_zones.template_id
                    and (t.space_id is null or t.space_id in (select my_space_ids()))));
alter policy tzones_admin on public.floorplan_template_zones
  using (exists (select 1 from floorplan_templates t
                  where t.id = floorplan_template_zones.template_id
                    and t.space_id in (select my_admin_space_ids())));

-- =========================================================================
-- Regras e propostas da Luma
-- =========================================================================
alter policy rules_select on public.task_rules using (space_id in (select my_space_ids()));
alter policy rules_admin on public.task_rules using (space_id in (select my_admin_space_ids()));
alter policy rmembers_select on public.task_rule_members
  using (exists (select 1 from task_rules r
                  where r.id = task_rule_members.rule_id and r.space_id in (select my_space_ids())));
alter policy rmembers_admin on public.task_rule_members
  using (exists (select 1 from task_rules r
                  where r.id = task_rule_members.rule_id and r.space_id in (select my_admin_space_ids())));
alter policy proposals_admin on public.luma_proposals using (space_id in (select my_admin_space_ids()));
alter policy pitems_admin on public.luma_proposal_items
  using (exists (select 1 from luma_proposals p
                  where p.id = luma_proposal_items.proposal_id
                    and p.space_id in (select my_admin_space_ids())));

-- =========================================================================
-- Índices
-- =========================================================================
-- As duas listas de tarefas da app 1.0: por fazer (por id, em páginas) e
-- histórico (as mais recentes primeiro).
create index tasks_space_id_id_idx on public.tasks (space_id, id);
create index tasks_space_id_created_at_idx on public.tasks (space_id, created_at desc);
-- As despesas em que a pessoa participa
create index expense_shares_user_id_idx on public.expense_shares (user_id);
-- Listas por espaço que ainda liam a tabela toda
create index settlements_space_id_idx on public.settlements (space_id, settled_at desc);
create index space_invites_space_id_idx on public.space_invites (space_id);
create index task_rules_space_id_idx on public.task_rules (space_id);
create index luma_proposals_space_id_idx on public.luma_proposals (space_id);
create index floorplan_templates_space_id_idx on public.floorplan_templates (space_id);
-- Ligações entre tabelas: sem índice, apagar de um lado lê o outro todo
create index floorplan_template_zones_template_id_idx on public.floorplan_template_zones (template_id);
create index luma_proposal_items_proposal_id_idx on public.luma_proposal_items (proposal_id);
create index luma_proposal_items_rule_id_idx on public.luma_proposal_items (rule_id);
create index task_rule_members_user_id_idx on public.task_rule_members (user_id);
create index tasks_rule_id_idx on public.tasks (rule_id) where rule_id is not null;
create index expenses_task_id_idx on public.expenses (task_id) where task_id is not null;
create index expenses_shopping_item_id_idx on public.expenses (shopping_item_id) where shopping_item_id is not null;
create index shopping_items_source_task_id_idx on public.shopping_items (source_task_id) where source_task_id is not null;
