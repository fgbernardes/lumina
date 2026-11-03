# Estado do repositório

## Presentes
- `backend/supabase/migrations/0001_spaces_members.sql`
- `backend/supabase/migrations/0002_floorplan.sql`
- `backend/supabase/migrations/0003_tasks_shopping.sql`
- `backend/supabase/seed/0002_floorplan_templates.sql`
- `backend/supabase/tests/0001_rls_spaces_members.test.sql`
- `docs/estrutura.md`
- `docs/archive/0001_v1_obsoleta.sql` (versão antiga da 0001, só para referência)

## Em falta
- Testes da 0002 e da 0003
- Migrações 0004 (pontos), 0005 (despesas), 0006 (Luma)
- Testes da 0004, 0005 e 0006

## Resultados de testes
- 0001: 20/20 passaram em Postgres 15 + pgTAP local (emulação de auth/roles do Supabase). Por confirmar com `supabase test db`.
