# Spec: Tarefas (lista + criar + marcar como feita)

**Data:** 2026-11-06 (Europe/Lisbon)  
**Estado:** design para revisão  
**Branch prevista:** `feat/tasks-list`  
**Âmbito fechado com o Filipe:** só lista, criar (só título) e mudar estado `todo` → `done`. Fora deste incremento: verificação, pontos, reabrir, CPE, zona, prazo, materiais, realtime, `in_progress`, cancelar.

## 1. Resumo

Substituir o placeholder de `/tasks` por uma lista real do espaço atual. Ler as tarefas com `select` sob RLS. Criar e concluir com `insert`/`update` diretos na tabela `tasks` (ver secção 3: **não há RPCs de criar nem de concluir** nas migrações 0001-0010). O trigger `validate_task` já carimba `completed_at` e `executed_by` quando o estado passa a `done`. Sem migrações novas. A suite pgTAP continua igual no CI.

## 2. Contexto no repo

- Ecrã atual: `app/lib/features/tasks/tasks_screen.dart` (só `PlaceholderScreen`).
- Rota: `AppRoutes.tasks` = `/tasks` em `app/lib/core/router/app_router.dart`.
- Repositório stub: `TasksRepository` só chama `verify_task` e `set_my_ranking` (fora deste incremento; mantêm-se).
- Enum já existe: `TaskStatus { todo, inProgress, done, cancelled }` em `domain/models/enums.dart`, com `toDbEnum` / `fromDbEnum`.
- Padrão a copiar: espaços (`MySpacesRepository` + `select`/`rpc`) e painel (`FutureProvider.autoDispose.family` sem retry automático, erros em PT-PT via ARB, "Tentar outra vez", puxar para atualizar).
- Espaço atual: `currentSpaceProvider`. Sem espaço → mensagem + atalho para `/spaces`, igual ao painel.

## 3. Lacuna de backend (importante)

A conversa previa "criar e concluir pelas RPCs que já existem". **Revisão das migrações 0001-0010:**

| Função | Migração | Relevância neste incremento |
|---|---|---|
| `verify_task(p_task)` | 0004 | Fora de âmbito (confirmação + pontos) |
| `set_my_ranking(p_space, p_show)` | 0004 | Fora de âmbito |
| `adjust_points(...)` | 0004 | Fora de âmbito |
| `my_dashboard` / `space_dashboard` | 0007 / 0010 | Já usados no painel; não listam a tabela completa |
| `create_space` | 0008 | Espaços, não tarefas |
| `luma_propose` / `approve` / `reject` | 0006 | Fora de âmbito |
| `create_expense` / `my_balance` | 0005 | Fora de âmbito |
| `accept_invite` / `apply_floorplan_template` | 0001 / 0002 | Fora de âmbito |

**Não existe `create_task`, `complete_task`, `mark_task_done` nem equivalente.**

Caminho escolhido (alinhado com a opção 1 e com "sem migrações novas"):

1. **Listar:** `select` em `public.tasks` filtrado por `space_id`, sob RLS.
2. **Criar:** `insert` em `public.tasks` com `{ space_id, title }` (estado default `todo`; `created_by` / `conceived_by` preenchidos pelo trigger `validate_task`).
3. **Concluir:** `update` em `public.tasks` a pôr `status = 'done'` (o trigger preenche `completed_at` e `executed_by`).

Isto é o mesmo espírito da opção 1 (regras no Postgres via RLS + triggers), só que as mutações também vão pela tabela, porque não há RPC. Se no futuro quisermos RPC (validação extra, retorno tipado), faz-se noutro incremento com migração.

### Comportamento útil que o backend já garante

- Título: `check (char_length(title) between 1 and 120)`.
- INSERT: qualquer membro (`tasks_insert` com `is_member`).
- UPDATE: admin, ou `assignee_id = auth.uid()`, ou `created_by = auth.uid()`. Quem cria a tarefa consegue marcá-la como feita.
- SELECT: vês as tuas (`assignee_id` ou `created_by`); as dos outros só com `can_see(space_id, 'others_tasks')` (admins sempre).
- Passar a `done` não dá pontos. Pontos só em `verify_task` (próximo incremento).
- Reabrir / cancelar / CPE / zona / prazo / materiais: fora deste passo; a UI não os expõe.

## 4. Modelo e dados

### 4.1 Modelo `Task` (`domain/models/task.dart`)

Campos mínimos para este incremento:

- `id` (`String`)
- `spaceId` (`String`)
- `title` (`String`)
- `status` (`TaskStatus`)
- `createdAt` (`DateTime`)

`fromRow(Map<String, dynamic>)` a partir das colunas snake_case (`space_id`, `created_at`, `status` via `fromDbEnum`). Não mapear CPE, zona, prazo, pontos, verificação, etc. neste passo.

### 4.2 Ordenação

No repositório, depois do `select`:

1. Grupo "Por fazer": `todo` e `in_progress` (caso existam de seed/Luma), `todo` antes de `in_progress`, depois `created_at` ascendente (mais antigas primeiro).
2. Grupo "Feitas": só `done`, por `created_at` descendente (ou `completed_at` se vier na row; neste incremento basta `created_at` desc se não pedirmos `completed_at`).

**Decisão:** pedir no `select` as colunas `id, space_id, title, status, created_at, completed_at`. Ordenar "Feitas" por `completed_at` desc (fallback `created_at`).

**Canceladas (`cancelled`):** ocultas neste incremento (não entram em nenhum grupo). Documentado; não é delete.

### 4.3 `TasksRepository` (evolução)

Manter `verifyTask` / `setMyRanking` (RPC). Acrescentar API de tabela, espelhando `MySpacesRepository`:

```dart
abstract class TasksRepository {
  Future<List<Task>> listForSpace(String spaceId);
  Future<Task> create({required String spaceId, required String title});
  Future<void> markDone(String taskId);
  // existentes:
  Future<void> verifyTask(String taskId);
  Future<void> setMyRanking(String spaceId, {required bool show});
}
```

Implementação `SupabaseTasksRepository`:

- Depende de `SupabaseClient` (como espaços) **e** de `RpcClient` (para as RPCs antigas), ou só de `SupabaseClient` e usa `_client.rpc` nas RPCs. Preferência: `SupabaseClient` único, para não inventar mais uma abstração; os testes de RPC que já existem passam a usar um fake do repositório completo ou mantêm um helper de params. **Decisão concreta na implementação:** extrair funções puras testáveis (`taskFromRow`, `sortTasks`, `createTaskPayload`, `markDonePayload`) e fake do repositório nos testes de widget; testes de repositório cobrem as funções puras +, se útil, um `FakeTasksClient` mínimo com `select`/`insert`/`update`. Não mockar o `SupabaseClient` real.

Payloads:

- Listar: `from('tasks').select('id, space_id, title, status, created_at, completed_at').eq('space_id', spaceId)` e ordenar em Dart (a ordenação por enum custom não é trivial no PostgREST sem view).
- Criar: `insert({'space_id': spaceId, 'title': title.trim()}).select(...).single()`; devolver `Task`.
- Concluir: `update({'status': 'done'}).eq('id', taskId)` (sem mudar outras colunas; o trigger trata do resto).

Validação local antes do insert: título trim com comprimento 1..120; se falhar, a UI mostra erro de validação sem ir à rede.

## 5. Estado na app (Riverpod)

Em `providers.dart`:

```dart
final tasksRepositoryProvider = Provider<TasksRepository>(...);

/// Lista do espaço. Sem retry automático (o ecrã tem "Tentar outra vez"
/// e puxar para atualizar).
final tasksForSpaceProvider =
    FutureProvider.autoDispose.family<List<Task>, String>(
  (ref, spaceId) => ref.watch(tasksRepositoryProvider).listForSpace(spaceId),
  retry: (_, _) => null,
);
```

Depois de criar ou concluir com sucesso: `ref.invalidate(tasksForSpaceProvider(spaceId))` (ou `refresh`). Não manter cache local otimista neste incremento (simples > esperto).

Erros de rede / Postgrest: a UI mostra chaves ARB curtas (`tasksLoadError`, `tasksCreateError`, `tasksCompleteError`), no estilo "Não deu para …". Não mostrar a mensagem crua do Postgres ao utilizador. Exceções de check (título) caem no validador do formulário.

## 6. Ecrã

Substituir `TasksScreen` por um `ConsumerWidget` (ou `ConsumerStatefulWidget` se o diálogo de criar for interno).

### 6.1 Estrutura

- `AppBar` com `t.navTasks`.
- Sem espaço atual: corpo com mensagem + botão "Escolher espaço" → `/spaces` (reutilizar o padrão do painel).
- Com espaço:
  - `RefreshIndicator` + lista.
  - Dois cabeçalhos de secção: **Por fazer** e **Feitas**.
  - Cada item: título + `Checkbox` (marcado só no grupo Feitas; no grupo Por fazer, tocar na caixa chama `markDone`).
  - FAB ou botão na AppBar "Nova tarefa" → diálogo só com título (espelhar `CreateSpaceDialog`).
  - Lista vazia (zero tarefas visíveis): mensagem `tasksEmpty` ("Ainda não há tarefas. Cria a primeira.").
  - Erro de carga: texto + "Tentar outra vez".
  - Loading: `CircularProgressIndicator` centrado.

### 6.2 Interação concluir

- Checkbox no grupo "Por fazer": ao marcar, chama `markDone`, fica disabled/busy nesse item até invalidar a lista.
- No grupo "Feitas": checkbox marcado e **não interativo** neste incremento (sem reabrir).
- Falha ao concluir: SnackBar ou texto de erro curto no ecrã (`tasksCompleteError`); a caixa volta ao estado anterior.

### 6.3 Interação criar

- Diálogo: campo título (autofocus), Cancelar, Criar.
- Validador: 1..120 depois do trim (`tasksTitleInvalid`).
- Sucesso: fecha o diálogo e invalida a lista.
- Erro: mensagem no diálogo (`tasksCreateError`), mantém o texto.

### 6.4 Fora do ecrã neste passo

Sem filtros, sem detalhe da tarefa, sem assignee, sem zona, sem prazo, sem materiais, sem botão de verificar, sem pontos visíveis, sem realtime.

## 7. i18n (ARB PT-PT)

Acrescentar a `app/l10n/app_pt_PT.arb` (e deixar o gen-l10n regenerar):

- `tasksEmpty`: "Ainda não há tarefas. Cria a primeira."
- `tasksLoadError`: "Não deu para carregar as tarefas."
- `tasksCreate`: "Nova tarefa"
- `tasksCreateTitle`: "Nova tarefa"
- `tasksTitle`: "Título"
- `tasksTitleInvalid`: "O título tem de ter entre 1 e 120 caracteres."
- `tasksCreateError`: "Não deu para criar a tarefa."
- `tasksCompleteError`: "Não deu para marcar a tarefa como feita."
- `tasksSectionTodo`: "Por fazer"
- `tasksSectionDone`: "Feitas"
- `tasksNoSpace`: pode reutilizar `dashNoSpace` / `dashChooseSpace` (preferível reutilizar a chave existente).

Tom: informal europeu, frases curtas, alinhado com auth/espaços/painel.

## 8. Testes

### 8.1 Unidade / repositório

- `taskFromRow` mapeia status snake_case e datas.
- `sortTasks` põe todo antes de in_progress, feitas por `completed_at` desc, ignora cancelled na partição usada pelo ecrã (ou o ecrã filtra; documentar num sítio só).
- `createTaskPayload` faz trim do título e não manda status.
- Manter os testes atuais de `verify_task` / `set_my_ranking` a passar (ajustar se a assinatura do repositório mudar).

### 8.2 Widget (`tasks_screen_test.dart`)

Com `FakeTasks` em `test/fakes.dart` + `currentSpaceProvider` preenchido:

1. Lista vazia → vê `tasksEmpty`.
2. Lista com 1 todo e 1 done → secções "Por fazer" / "Feitas" com os títulos certos.
3. Criar: abrir diálogo, submeter título válido → chama `create` e a lista mostra a nova (via invalidate do fake).
4. Concluir: tocar na checkbox → chama `markDone` com o id certo.
5. Erro de carga → vê `tasksLoadError` + "Tentar outra vez".
6. Sem espaço → mensagem para escolher espaço.

Keys sugeridas: `tasks-empty`, `tasks-section-todo`, `tasks-section-done`, `task-tile-<id>`, `task-check-<id>`, `tasks-create`, `task-title`, `task-create-submit`.

### 8.3 Backend / CI

Não mexer em `backend/supabase/tests/*`. O job Supabase do CI continua a correr as 0001-0010 como está.

## 9. Ficheiros previstos

- `docs/superpowers/specs/2026-11-06-tasks-list-design.md` (este ficheiro)
- `app/lib/domain/models/task.dart` (novo)
- `app/lib/data/repositories/tasks_repository.dart` (expandir)
- `app/lib/data/repositories/providers.dart` (provider da lista)
- `app/lib/features/tasks/tasks_screen.dart` (substituir placeholder)
- `app/l10n/app_pt_PT.arb` (chaves novas)
- `app/test/fakes.dart` (`FakeTasks`)
- `app/test/tasks_repository_test.dart` (novo; ou secção em `repositories_test.dart`)
- `app/test/tasks_screen_test.dart` (novo)

Sem alterações em migrações, seeds ou testes pgTAP.

## 10. Critérios de aceite

1. Com sessão e espaço escolhido, `/tasks` mostra as tarefas visíveis por RLS, em "Por fazer" e "Feitas".
2. Criar com título válido acrescenta uma tarefa `todo` e ela aparece em "Por fazer" depois do refresh.
3. Marcar como feita move a tarefa para "Feitas"; `completed_at` / `executed_by` ficam preenchidos na BD pelo trigger.
4. Título vazio ou >120 caracteres: erro de validação local, sem pedido à rede.
5. Erros de rede mostram mensagem curta em PT-PT; a lista não rebenta.
6. `flutter analyze` limpo; testes novos + existentes a verde; job Supabase do CI inalterado e a verde.
7. Nada de verificação, pontos, reabrir, CPE, zona, prazo, materiais ou realtime na UI.

## 11. Fora de âmbito (próximos incrementos)

- Verificar tarefa (`verify_task`) e mostrar pontos.
- Reabrir (`done` → `todo`), cancelar, passar a `in_progress`.
- Assignee, zona, prazo, descrição, materiais / lista de compras.
- Realtime (lista a atualizar quando outro membro conclui).
- Detalhe da tarefa / edição de título.
- RPC dedicada `create_task` / `complete_task` (só se a opção 1 por tabela se revelar insuficiente).

## 12. Decisões fechadas (2026-11-06)

Respostas do Filipe (assinaladas no Google Doc):

1. **Mutações:** `insert`/`update` diretos neste incremento. Sem RPCs novas e sem migrações.
2. **`in_progress`:** entra em "Por fazer" (a seguir a `todo`).
3. **`cancelled`:** secção **"Canceladas"** (só leitura). A UI não cancela nem reabre. Chave ARB `tasksSectionCancelled`: "Canceladas".
4. **Checkbox das feitas:** só leitura (sem reabrir).
5. **Criar:** FAB.

### Regras de secções no ecrã

- Lista completamente vazia (zero tarefas visíveis por RLS): mensagem `tasksEmpty`. Sem cabeçalhos.
- Com pelo menos uma tarefa: mostrar sempre os cabeçalhos **Por fazer** e **Feitas** (mesmo que o grupo esteja vazio).
- Cabeçalho **Canceladas** só aparece quando há pelo menos uma tarefa `cancelled`.
- Itens cancelados: lista só de leitura (sem checkbox interativa; a UI não muda o estado).
