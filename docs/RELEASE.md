# Guia de Compilação e Lançamento (Lumina)

Guia prático para compilar a aplicação Lumina para Android (APK) e Web sem guardar segredos no repositório.

## 1. Pré-requisitos
- Flutter `3.47.9` (Dart `3.13.7`)
- Java 17 (Temurin ou OpenJDK 17) e Android SDK (para APK)
- Acesso a um projeto Supabase configurado com as migrações de `backend/supabase/migrations/`

## 2. Versionamento (`app/pubspec.yaml`)
A versão da aplicação é controlada no campo `version` de `app/pubspec.yaml`, no formato `MAJOR.MINOR.PATCH+BUILD`:
- Exemplo: `version: 1.0.0+1`
- O número após `+` (`versionCode` no Android) deve subir sempre que fores instalar um APK novo por cima de um anterior.

## 3. Variáveis de compilação (`--dart-define`)
Nunca coloques chaves reais em código, ficheiros `.env` comitados nem no GitHub. Passa sempre os valores na linha de comando:

- `SUPABASE_URL`: endereço HTTPS do projeto Supabase (ex.: `https://<ref>.supabase.co`)
- `SUPABASE_ANON_KEY`: chave pública `anon` do projeto Supabase
- `WEB_BASE_URL` (opcional, R-48): URL base HTTPS onde a versão Web está alojada (ex.: `https://lumina.indole.pt`). Quando definido, o ecrã de convite mostra e copia também a ligação `https://<host>/invite/<código>`. Sem esta variável, usa o esquema da app `pt.indole.lumina://invite/<código>`. Só aceita `https://` ou `http://localhost` / `http://127.0.0.1`.

## 4. Compilar para Android (APK)
Dentro da pasta `app/`:

```bash
flutter pub get
flutter gen-l10n

# APK de debug (testes rápidos)
flutter build apk --debug \
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<anon_key>

# APK de release otimizado para arm64 (R8 e shrinkResources ativos, R-45)
flutter build apk --release --target-platform android-arm64 \
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<anon_key> \
  --dart-define=WEB_BASE_URL=https://<teu-dominio>
```

O ficheiro final fica em `app/build/app/outputs/flutter-apk/app-release.apk`.

### Medição de referência (Onda 3, R-45, com R8 e `shrinkResources`)
- Alvo: `android-arm64` (compilado a 24/12/2026 com flags de build)
- Tamanho: `22 706 445` bytes (`21,65 MB`)
- SHA-256: `e8de0ac0cca52cadb3927085bfdbcd1e327516587d3fb8b4422cb279ad06ac48`

### Assinatura: debug vs keystore definitiva (ADR-027)
- Sem `app/android/key.properties`, o `buildType release` usa a chave de debug. Serve só para testes: um APK assim não deve ser distribuído.
- Com `app/android/key.properties`, usa a keystore definitiva. O ficheiro tem `storeFile` (caminho absoluto ou relativo a `app/android/`), `storePassword`, `keyAlias` e `keyPassword`. Se faltar algum, o build para com erro.
- A keystore é gerada **localmente** (fora do Git e fora do Google Drive). `key.properties`, `*.jks` e `*.keystore` estão no `app/android/.gitignore`. Perder a keystore ou a palavra-passe obriga toda a gente a desinstalar a app para receber versões novas.
- Para confirmar quem assinou um APK: `apksigner verify --print-certs app-release.apk`.

### APK definitivo pelo GitHub
- Decisão do Filipe de 26/12/2026: a chave fica no GitHub, com uma cópia dele. Substitui a parte do ADR-027 que a deixava só no computador.
- O workflow `APK Android assinado` (`.github/workflows/android-release.yml`) corre à mão em Actions, só a partir do `main`, e só arranca depois de o Filipe aprovar no ambiente `android-release`.
- Segredos desse ambiente, postos pelo Filipe: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD` e `SUPABASE_ANON_KEY` (a chave pública). O alias da keystore é `lumina`.
- O primeiro passo do workflow recusa qualquer chave do Supabase que não seja a `publishable`, ou a `anon` antiga deste projeto, sem mostrar o valor.
- O `versionCode` é o número da execução do workflow, por isso sobe sempre. O APK fica 30 dias nos artefactos da execução. O repositório é público: quem tiver conta no GitHub pode descarregá-lo.

### Mudança do identificador para `pt.indole.lumina` (26/12/2026)
1. No Supabase (Authentication > URL Configuration), acrescentar `pt.indole.lumina://login-callback` aos Redirect URLs, sem tirar o antigo.
2. Só depois distribuir o APK novo. Sem o passo 1, a entrada com o Google e os emails não voltam à app Android. A Web não é afetada.
3. O Android trata a app nova como outra app: desinstalar a antiga e entrar de novo.
4. Depois de testar a entrada no APK novo, tirar `com.culturagratis.lumina://login-callback`.

## 5. Compilar para Web (SPA)
Dentro da pasta `app/`:

```bash
flutter pub get
flutter gen-l10n
flutter build web --release --base-href / \
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<anon_key> \
  --dart-define=WEB_BASE_URL=https://<teu-dominio>
```

- **URLs limpos (R-46):** a app ativa `usePathUrlStrategy()` na Web, sem `#` nos endereços (ex.: `/auth`, `/invite/<código>`).
- **`--base-href`:** usa `/` na raiz do domínio ou `/subpasta/` se alojares num subcaminho.
- **Fallback SPA (ADR-025, alojamento gratuito):** a pasta `app/web/` já inclui `_redirects`, `_headers` e `404.html` (fallback para GitHub Pages), copiados automaticamente para `app/build/web/`. No `_redirects`, as linhas de `/privacidade` vêm antes de `/* /index.html 200`, que serve o Netlify e o Cloudflare Pages.
- **Alojamento atual (Cloudflare Workers):** a regra `/* /index.html 200` é ignorada; quem abre as ligações diretas, como `/invite/<código>`, é o modo SPA do Worker. Cada carregamento do ZIP pelo painel desliga esse modo, que tem de ser reposto a seguir.
- **`404.html` e subcaminhos:** o `404.html` volta sempre a `/`. Num subcaminho (`--base-href /subpasta/`) é preciso trocar esse endereço à mão antes de publicar.

## 6. Verificação local antes de lançar
```bash
cd app
flutter gen-l10n
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

## 7. O que fica fora da versão 1.0
- **iOS:** fora da 1.0 (sem build Xcode nem App Store).
- **Lojas (Google Play / App Store):** fora da 1.0; distribuição inicial por APK direto e Web.
- **Deploy automático em CI:** o workflow `.github/workflows/ci.yml` valida análise, testes, pgTAP e compilação Web + APK debug sem publicar artefactos nem fazer deploy automático.
- **Realtime (ADR-036):** fora da 1.0; atualização por puxar para atualizar e botões de recarregar.
- **Autenticação em produção (R-54) e projeto Supabase de produção (R-53):** configuração feita manualmente com o Filipe antes da versão 1.0.0 final.
