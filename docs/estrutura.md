lumina/
├─ app/                      # Flutter (Android e Web; a pasta iOS existe mas o iOS está fora da 1.0)
│  ├─ assets/
│  │  ├─ brand/              # Logótipo 03 (symbol, horizontal, logo, logo_night) e luma_estrela.png (PR #16)
│  │  └─ fonts/              # Nunito e Inter (400/700) + LICENSES/OFL-*.txt (PR #16)
│  ├─ lib/
│  │  ├─ core/               # config (env, auth_redirect), errors, router, theme (lumina_tokens, lumina_theme, lumina_widgets), i18n
│  │  ├─ data/               # cliente Supabase e repositories
│  │  ├─ domain/             # models (enums, dashboards, participantes de despesa)
│  │  ├─ features/
│  │  │  ├─ auth/  startup/  spaces/  members/  account/  points/
│  │  │  ├─ floorplan/       # planta, templates, zonas e editor da decoração (`decoration/`)
│  │  │  ├─ tasks/  shopping/  expenses/
│  │  │  ├─ dashboard/       # pessoal (O meu dia) e espaço (O nosso espaço)
│  │  │  ├─ luma/            # assistente e aprovações
│  │  │  ├─ privacy/         # texto de privacidade e exportar os dados
│  │  │  ├─ onboarding/      # ficheiro legado retirado das rotas da 1.0 (ADR-032)
│  │  │  └─ admin_panel/     # ficheiro legado retirado das rotas da 1.0 (ADR-033)
│  │  └─ shared/widgets/     # lumina_shell.dart (NavigationBar mobile + NavigationRail Web), botão de voltar
│  ├─ l10n/app_pt_PT.arb
│  ├─ web/                   # ícones oficiais Logótipo 03, favicons corrigidos, manifest.json, index.html, privacidade.html, 404.html, _redirects, _headers
│  └─ test/                  # testes Flutter; fakes.dart (repositórios falsos) e source_scan.dart (auditorias de lib/)
├─ backend/supabase/
│  ├─ migrations/            # schema SQL + políticas RLS + RPCs (0001 a 0036)
│  ├─ seed/                  # templates de planta
│  └─ tests/                 # testes pgTAP, com tools/ (um por migração)
├─ docs/                     # ROADMAP, STATUS, estrutura, RELEASE, QA, SECURITY_DEFINER_AUDIT, PRIVACIDADE_E_TERMOS_RASCUNHO, archive/, superpowers/
└─ .github/workflows/        # ci.yml (lint, testes, builds, migrações) e android-release.yml (APK assinado, à mão)

Não há pasta `backend/supabase/functions/`: não existem Edge Functions no repositório. A lógica de servidor (distribuição da Luma, rateio de despesas, sincronização das compras) está nas migrações SQL, em funções e triggers do Postgres. Não existe Realtime na 1.0 (ADR-036).

## Migrações e testes por estado (26/12/2026)
- **No `main` (`012cec7`):** `0001_spaces_members` a `0036_rename_space_owner_only`, cada uma com o seu teste pgTAP `00NN_*.test.sql`.
- **Lumina prod:** `0001` a `0036` aplicadas. **Lumina dev:** em pausa desde 25/12/2026, com `0001` a `0033`.
- No Lumina dev há ainda a entrada histórica `20261103120312 | tasks_shopping_fix` (03/11/2026), sem ficheiro próprio.
