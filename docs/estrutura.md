lumina/
├─ app/                      # Flutter (Android, iOS, Web)
│  ├─ lib/
│  │  ├─ core/               # config, router, theme, i18n, errors
│  │  ├─ data/               # clientes Supabase, repositories, DTOs
│  │  ├─ domain/             # entidades e regras (rateio, rotação)
│  │  ├─ features/
│  │  │  ├─ auth/  onboarding/  spaces/  members/
│  │  │  ├─ floorplan/       # planta, templates, zonas
│  │  │  ├─ tasks/  shopping/  expenses/
│  │  │  ├─ dashboard/       # pessoal e espaço
│  │  │  ├─ luma/            # assistente e aprovações
│  │  │  └─ admin_panel/     # vistas só web
│  │  └─ shared/widgets/
│  ├─ l10n/app_pt_PT.arb
│  └─ test/
├─ backend/supabase/
│  ├─ migrations/            # schema SQL + políticas RLS
│  ├─ functions/             # luma-distribute, expense-split, shopping-sync
│  ├─ seed/                  # templates de planta
│  └─ tests/                 # testes de RLS (pgTAP)
├─ docs/decisions/           # ADRs
└─ .github/workflows/        # CI: lint, testes, migrações