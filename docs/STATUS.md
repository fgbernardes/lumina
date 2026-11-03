# Estado do repositório

## Presentes (versões finais)
- `backend/supabase/migrations/0001_spaces_members.sql`
- `backend/supabase/migrations/0002_floorplan.sql`
- `backend/supabase/migrations/0003_tasks_shopping.sql` (inclui a correção do `shopping_bought`: o BEFORE só preenche bought_at/bought_by; o trigger AFTER `shopping_bought_sync` limpa a falta em `task_supplies`)
- `backend/supabase/migrations/0004_points.sql` (montada: original + `0004_fixes_patch`)
- `backend/supabase/migrations/0005_expenses.sql` (montada: original + `0005_fixes_patch` + fragmento do loop)
- `backend/supabase/migrations/0006_luma.sql` (montada: original + `0006_fragments`)
- `backend/supabase/migrations/0007_dashboards.sql` (RPCs `my_dashboard` e `space_dashboard`)
- `backend/supabase/seed/0002_floorplan_templates.sql`
- `backend/supabase/tests/0001_rls_spaces_members.test.sql` (plan 20)
- `backend/supabase/tests/0002_rls_floorplan.test.sql` (plan 24)
- `backend/supabase/tests/0003_rls_tasks_shopping.test.sql` (plan 20)
- `backend/supabase/tests/0004_rls_points.test.sql` (plan 25, montado)
- `backend/supabase/tests/0005_rls_expenses.test.sql` (plan 22, montado)
- `backend/supabase/tests/0006_luma.test.sql` (plan 21, montado)
- `backend/supabase/tests/0007_dashboards.test.sql` (plan 24)
- `docs/estrutura.md`
- `docs/archive/`: originais, patches e fragmentos substituídos (só para referência)

Nota: os planos 25/22/21 foram calculados na montagem (não vinham indicados); batem certo com o número de asserts e passaram todos.

## Em falta
- Nada nas migrações 0001-0007.

## Projeto Supabase `Lumina dev` (ref `oilmnibrvcvppqzpfnyl`, eu-west-1)
- Migrações aplicadas: `spaces_members`, `floorplan`, `tasks_shopping`, `tasks_shopping_fix` (correção da 0003, idempotente), `points`, `expenses`, `luma`, `dashboards` (sem erros, 2026-11-03).
  - Num projeto novo basta a 0003 atual; `tasks_shopping_fix` só existe no Lumina dev porque a 0003 original já lá estava.
- Seed `0002_floorplan_templates` aplicado.
- Extensão `pgtap` ativa no schema `extensions`.

## Resultados de testes (Lumina dev, 2026-11-03, captura TAP com rollback)
- 0001: 20/20
- 0002: 24/24
- 0003: 20/20
- 0004: 25/25
- 0005: 22/22
- 0006: 21/21
- 0007: 24/24

Execução via `execute_sql` do MCP com captura TAP adaptada (ver `backend/supabase/tests/tools/README.md`). A lógica dos testes não foi alterada.

## Histórico
- O teste 0003 falhava com a 0003 original (`ERROR: 27000: tuple to be updated was already modified by an operation triggered by the current command`): o BEFORE `shopping_bought` atualizava `task_supplies` e o `sync_supply_to_shopping` voltava a mexer na mesma linha. Corrigido na própria 0003.

## 0007 Dashboards: decisões
- `my_dashboard(space)` e `space_dashboard(space)` devolvem `jsonb`; são `security definer` com `search_path = public` e verificam pertença (não-membro: exceção `Não és membro deste espaço`). Execução só para `authenticated`.
- Pessoal: `open_tasks` (todo/in_progress atribuídas a mim), `due_soon` (prazo nas próximas 48h), `overdue`, `balance_cents` (= `my_balance`), `points`, `my_shopping_needed` (needed adicionados por mim).
- Espaço: `zones` com contagens por estado (entrada `zone_id` null para tarefas sem zona); sem `can_see_others_tasks` só conta tarefas atribuídas ou criadas pelo próprio (igual à RLS de tasks). `shopping_needed`, `points_total` (agregado de todos), `ranking` só com opt-in, `balances` só com `can_see_expenses` (admins sempre), senão `null`.
