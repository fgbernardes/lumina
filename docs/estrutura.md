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
│  ├─ migrations/            # schema SQL + políticas RLS + RPCs (0001 a 0014)
│  ├─ seed/                  # templates de planta
│  └─ tests/                 # testes de RLS (pgTAP), com tools/
├─ docs/                     # ROADMAP, STATUS, archive/, superpowers/ (plans, specs)
└─ .github/workflows/        # CI: lint, testes, migrações

Não há pasta `backend/supabase/functions/`: não existem Edge Functions no repositório. A lógica de servidor (distribuição da Luma, rateio de despesas, sincronização das compras) está nas migrações SQL, em funções e triggers do Postgres.
