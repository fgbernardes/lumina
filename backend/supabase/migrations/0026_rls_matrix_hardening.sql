-- 0026: endurecimento de privilégios de tabelas (R-02)
-- Auditoria do Claude de 10/12/2026 (revista a 20/12/2026):
--   1. Revogar privilégios de tabela/vista ao papel anon (toda a app exige sessão).
--   2. Revogar escrita direta (INSERT/UPDATE/DELETE/TRUNCATE) a authenticated nas
--      tabelas que só mudam por RPC (points_events, expense_shares, luma_proposals,
--      luma_proposal_items) e nas vistas de leitura (expense_balances, points_balance),
--      bem como INSERT direto em expenses (criadas só via create_expense).

revoke all on table
  public.spaces,
  public.space_members,
  public.space_invites,
  public.profiles,
  public.zones,
  public.floorplans,
  public.floorplan_templates,
  public.floorplan_template_zones,
  public.tasks,
  public.task_supplies,
  public.shopping_items,
  public.points_events,
  public.expenses,
  public.expense_shares,
  public.settlements,
  public.task_rules,
  public.task_rule_members,
  public.luma_proposals,
  public.luma_proposal_items,
  public.expense_balances,
  public.points_balance
from anon;

revoke insert, update, delete, truncate on table
  public.points_events,
  public.expense_shares,
  public.luma_proposals,
  public.luma_proposal_items,
  public.expense_balances,
  public.points_balance
from authenticated;

revoke insert, truncate on table public.expenses from authenticated;
