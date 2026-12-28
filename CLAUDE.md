# Regras fixas do projeto Lumina

Estas regras aplicam-se a todo o trabalho no repositório (documentos, código, ARB, SQL, testes, commits e PRs).

## Língua e escrita

- Português europeu informal (pt-PT). Trata o utilizador por tu.
- Zero travessões: nem o travessão longo nem o curto, em lado nenhum.
- Usa vírgulas, parênteses, dois pontos ou pontos finais.

## Plataformas

- Apenas Android e Web.
- iOS está fora do âmbito.

## Prioridades de trabalho

- Correções vêm sempre antes de novas funcionalidades.
- Testes (pgTAP e Flutter) têm de passar a 100% antes de qualquer push.
- Não avances com alterações se os testes falharem.

## Migrações SQL e segurança

- Migrações SQL são sempre novas (ficheiro `00NN`). Nunca edites migrações já aplicadas.
- Testes pgTAP de uma correção falham antes da correção e passam depois.
- Funções `SECURITY DEFINER` usam sempre `search_path` fixo.
- Nunca dês `EXECUTE` a `public` ou `anon`. Funções de trigger ficam também sem `EXECUTE` para `authenticated`.
- Nunca toques nos projetos Supabase «Cultura Grátis Lisboa» nem «CGL Ensaio SQL».

## Ações proibidas sem OK explícito

Nunca, sem OK explícito do Filipe no chat:

- Fundir para `main`
- Publicar
- Fazer deploy
- Apagar ramos
- Tocar em bases de dados de produção

## Chaves, custos e autenticação

- Nunca uses a `service_role` na app.
- Chaves só via `--dart-define`.
- Orçamento zero: nada pago, nem APIs de IA.

## Design e acessibilidade

- Design inspirado em The Sims.
- Nunca copies nomes, logótipos ou recursos do jogo.
- Tema de origem: Azul Lumina (ADR-064). Paleta aprovada: `#F7F5EF`, `#102858`, `#092B91`, `#416EFA`, `#FFD089`, `#B9A5E8`, `#FF806E`. A lista completa está em `app/lib/core/theme/azul_lumina_tokens.dart`.
- Segunda opção: Verde-água. Paleta aprovada, a manter intacta: `#00BFA6`, `#00796B`, `#263D42`, `#F7F5EF`, `#FFB86B`, `#B9A5E8`.
- No modo claro, nunca ponhas texto por cima de `#416EFA`.
- Cumpre WCAG 2.2 AA.

## Colaboração entre ferramentas

- Nunca ponhas duas ferramentas a editar os mesmos ficheiros ou o mesmo ramo ao mesmo tempo.
- Verifica o estado do ramo e dos ficheiros antes de editar.

## Resumo operacional

- Correções primeiro.
- Testes a 100% antes de push.
- Migrações novas apenas.
- Sem deploy, merge ou produção sem OK.
- Sem `service_role`.
- Zero travessões e pt-PT informal.
- Paleta e WCAG 2.2 AA.
