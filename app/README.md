# Lumina app (Flutter)

Alvos: Android, iOS e Web. Estrutura conforme `docs/estrutura.md`.

## Primeira vez

As pastas de plataforma (`android/`, `ios/`, `web/`) já estão versionadas (geradas com `flutter create --platforms android,ios,web --org pt.lumina --project-name lumina .`). Basta:

```sh
cd app
flutter pub get   # também corre o gen-l10n (generate: true)
```

## Correr

As chaves nunca vão para o repositório. Copia `.env.example` para `.env` (ignorado pelo git), preenche a chave e corre:

```sh
flutter run --dart-define-from-file=.env
# ou
flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

Sem estas variáveis a app arranca na mesma, sem sessão (só o ecrã Entrar).

## Verificar

```sh
flutter gen-l10n && flutter analyze && flutter test
flutter build web
flutter build apk --debug   # precisa de JDK 17+ e Android SDK (compileSdk 36)
```

O iOS só compila num Mac com Xcode.

## i18n

Só pt-PT. O texto está em `l10n/app_pt_PT.arb`. O `l10n/app_pt.arb` está vazio de propósito: o gen-l10n exige um locale base `pt` como fallback de `pt_PT`.
