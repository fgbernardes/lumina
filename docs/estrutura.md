lumina/
├─ app/                      # Flutter (Android e Web; a pasta iOS existe mas o iOS está fora da 1.0)
│  ├─ assets/
│  │  ├─ brand/              # Logótipo 03 (symbol, horizontal, logo, logo_night) e luma_estrela.png (PR #16)
│  │  └─ fonts/              # Nunito e Inter (400/700) + LICENSES/OFL-*.txt (PR #16)
│  ├─ lib/
│  │  ├─ core/               # config (env, auth_redirect), router, theme (lumina_tokens, lumina_theme, lumina_widgets), i18n
│  │  ├─ data/               # cliente Supabase e repositories
│  │  ├─ domain/             # models (enums, dashboards, participantes de despesa)
│  │  ├─ features/
│  │  │  ├─ auth/  startup/  spaces/  members/
│  │  │  ├─ floorplan/       # planta, templates, zonas
│  │  │  ├─ tasks/  shopping/  expenses/
│  │  │  ├─ dashboard/       # pessoal (O meu dia) e espaço (O nosso espaço)
│  │  │  ├─ luma/            # assistente e aprovações
│  │  │  ├─ privacy/         # texto de privacidade e apagar conta
│  │  │  ├─ onboarding/      # ficheiro legado retirado das rotas da 1.0 (ADR-032)
│  │  │  └─ admin_panel/     # ficheiro legado retirado das rotas da 1.0 (ADR-033)
│  │  └─ shared/widgets/     # lumina_shell.dart (NavigationBar mobile + NavigationRail Web)
│  ├─ l10n/app_pt_PT.arb
│  ├─ web/                   # ícones oficiais Logótipo 03, favicons corrigidos, manifest.json, index.html
│  └─ test/                  # 185 testes Flutter (incluindo theme_contrast_test.dart e visual_v1_widgets_test.dart)
├─ backend/supabase/
│  ├─ migrations/            # schema SQL + políticas RLS + RPCs (0001 a 0022 no main; 0023 no PR #17)
│  ├─ seed/                  # templates de planta
│  └─ tests/                 # testes pgTAP, com tools/ (22 no main; +0023 no PR #17)
├─ docs/                     # ROADMAP, STATUS, estrutura, SECURITY_DEFINER_AUDIT (PR #17), PRIVACIDADE_E_TERMOS_RASCUNHO (PR #16), archive/, superpowers/
└─ .github/workflows/        # CI: lint, testes, migrações

Não há pasta `backend/supabase/functions/`: não existem Edge Functions no repositório. A lógica de servidor (distribuição da Luma, rateio de despesas, sincronização das compras) está nas migrações SQL, em funções e triggers do Postgres. Não existe Realtime na 1.0 (ADR-036).

## Migrações e testes por estado (23/12/2026)
- **No `main` (`221dcd4`):** `0001_spaces_members` a `0022_delete_account_points_verify`, cada uma com o seu teste pgTAP `00NN_*.test.sql` (22 ficheiros de teste, 387 asserções).
- **Pendente no PR #17:** `0023_security_definer_hardening.sql`, `0023_security_definer_hardening.test.sql` e [SECURITY_DEFINER_AUDIT.md](SECURITY_DEFINER_AUDIT.md) (404 asserções em 23 ficheiros).
- **Pendente no PR #16:** só alterações em `app/` e `docs/` (zero alterações em `backend/supabase/`), 185 testes Flutter verdes.
- No Supabase Lumina dev há ainda a entrada histórica `20261103120312 | tasks_shopping_fix` (03/11/2026), sem ficheiro próprio entre as migrações atuais (22 registos em `schema_migrations`).
