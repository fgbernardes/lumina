lumina/
├─ app/                      # Flutter (Android e Web; a pasta iOS existe mas o iOS está fora)
│  ├─ lib/
│  │  ├─ core/               # config (env, auth_redirect), router, theme, i18n (formatters e gen)
│  │  ├─ data/               # cliente Supabase e repositories
│  │  ├─ domain/             # models (enums, dashboards, participantes de despesa)
│  │  ├─ features/
│  │  │  ├─ auth/  startup/  onboarding/  spaces/  members/
│  │  │  ├─ floorplan/       # planta, templates, zonas
│  │  │  ├─ tasks/  shopping/  expenses/
│  │  │  ├─ dashboard/       # pessoal e espaço
│  │  │  ├─ luma/            # assistente e aprovações
│  │  │  ├─ privacy/         # texto de privacidade
│  │  │  └─ admin_panel/     # vistas só web
│  │  └─ shared/widgets/
│  ├─ l10n/app_pt_PT.arb
│  └─ test/
├─ backend/supabase/
│  ├─ migrations/            # schema SQL + políticas RLS + RPCs (0001 a 0021 no main; 0022 no PR #13; 0023 no PR #14)
│  ├─ seed/                  # templates de planta
│  └─ tests/                 # testes pgTAP, com tools/ (21 no main; +0022 no PR #13; +0023 no PR #14)
├─ docs/                     # ROADMAP, STATUS, estrutura, SECURITY_DEFINER_AUDIT (PR #14), archive/, superpowers/ (plans, specs)
└─ .github/workflows/        # CI: lint, testes, migrações

Não há pasta `backend/supabase/functions/`: não existem Edge Functions no repositório. A lógica de servidor (distribuição da Luma, rateio de despesas, sincronização das compras) está nas migrações SQL, em funções e triggers do Postgres.

## Migrações e testes por estado (23/12/2026)
- **No `main` (`e9ebab1`):** `0001_spaces_members` a `0021_task_points_guards`, cada uma com o seu teste pgTAP `00NN_*.test.sql` (21 ficheiros de teste, 374 asserções).
- **Pendente no PR #13:** `0022_delete_account_points_verify.sql` e `0022_delete_account_points_verify.test.sql`, mais o ajuste em `0007_dashboards.test.sql` (387 asserções em 22 ficheiros).
- **Pendente no PR #14:** `0023_security_definer_hardening.sql`, `0023_security_definer_hardening.test.sql` e [SECURITY_DEFINER_AUDIT.md](SECURITY_DEFINER_AUDIT.md) (404 asserções em 23 ficheiros).
- No Supabase Lumina dev há ainda a entrada histórica `20261103120312 | tasks_shopping_fix` (03/11/2026), sem ficheiro próprio entre as migrações atuais (22 registos em `schema_migrations`).
