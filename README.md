# Lumina

App para gerir espaços partilhados (casas, garagens, armazéns, escritórios partilhados), com a assistente Luma.

- **Stack:** Flutter (Android e Web; pasta iOS existe mas iOS está fora da 1.0) + Supabase (Postgres, RLS e RPC; sem Realtime na 1.0, ADR-036)
- **Versão 1.0:** entrada/registo/recuperação de palavra-passe, espaços e membros (admin/membro), planta simbólica com divisões e vista em lista acessível, tarefas ligadas a compras, despesas com divisão e acertos, dashboards pessoal e do espaço, distribuição de tarefas pela Luma, pontos, i18n (pt-PT), acessibilidade, segurança base e privacidade. As rotas `/onboarding` e `/admin-panel` foram retiradas da 1.0 (ADR-032 e ADR-033).

## Documentação principal
- Estado do projeto: [docs/STATUS.md](docs/STATUS.md)
- Fila de desenvolvimento: [docs/ROADMAP.md](docs/ROADMAP.md)
- Compilação e lançamento (APK e Web): [docs/RELEASE.md](docs/RELEASE.md)
- Checklist de QA manual (RF-01 a RF-32): [docs/QA.md](docs/QA.md)

## Arranque rápido (local)
```bash
cd app
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
```

Para compilar APK ou Web com as variáveis `--dart-define`, consulta [docs/RELEASE.md](docs/RELEASE.md).

## Regra de merges e deploys
- Só com autorização explícita do Filipe. Nenhum agente nem a rotina faz merge em `main`, deploy automático ou alterações no Supabase dev sem aprovação.
