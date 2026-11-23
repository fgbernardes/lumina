# Lista de tarefas (lista + criar + marcar feita) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ajustar o PR #4 (`feat/tasks-list`) para bater certo com a spec fechada: lista do espaço com Por fazer / Feitas / Canceladas, criar só com título via FAB, e `todo` → `done` por `update` directo.

**Architecture:** Continuar com `select` / `insert` / `update` em `public.tasks` sob RLS (sem RPCs nem migrações novas). O trigger `validate_task` carimba `created_by` / `conceived_by` no insert e `completed_at` / `executed_by` ao passar a `done`. Riverpod `tasksForSpaceProvider` por espaço; depois de mutar, `invalidate`. A diferença face ao PR #4: `sortTasks` deixa de esconder canceladas; o ecrã ganha a secção "Canceladas" (só leitura) e mostra sempre os cabeçalhos Por fazer e Feitas quando a lista não está vazia.

**Tech Stack:** Flutter 3.x / Dart, flutter_riverpod, go_router, supabase_flutter, flutter_localizations (gen-l10n, `app_pt_PT.arb`), testes `flutter_test`.

## Global Constraints

- Sem migrações novas e sem alterações a `backend/supabase/tests/*` (job Supabase do CI inalterado).
- Sem RPCs `create_task` / `complete_task`: só tabela `tasks`.
- Texto novo só em PT-PT via `app/l10n/app_pt_PT.arb` (sem strings cruas na UI).
- Fora de âmbito na UI: verificação, pontos, reabrir, cancelar (acção), CPE, zona, prazo, materiais, realtime, detalhe.
- Checkbox das feitas: `onChanged: null` (só leitura).
- Criar: FAB (`FloatingActionButton.extended`, key `tasks-create`).
- Tom informal europeu; sem em dashes no texto para o utilizador.
- Base de trabalho: branch `feat/tasks-list` do PR https://github.com/fgbernardes/lumina/pull/4 (não greenfield a partir de `main`).

---

## Estado do PR #4 (ponto de partida)

O PR #4 já entrega quase tudo da spec original:

| Peça | Estado no PR #4 |
|---|---|
| Modelo `Task` | Feito (`app/lib/domain/models/task.dart`) |
| `TasksRepository` abstract + `SupabaseTasksRepository` | Feito (select/insert/update + RPCs antigas) |
| Helpers `taskFromRow`, `sortTasks`, `createTaskPayload`, `markDonePayload`, `isTaskTitleValid` | Feitos |
| `tasksForSpaceProvider` | Feito |
| Ecrã com FAB, diálogo, checkbox, estados async | Feito |
| Atalho no painel para `/tasks` | Feito (extra útil; manter) |
| ARB (sem Canceladas) | Feito |
| Testes repo + ecrã + FakeTasks | Feitos |
| **Canceladas escondidas em `sortTasks`** | **Desalinhado com a decisão 3** |
| Secção "Canceladas" + ARB | Em falta |
| Cabeçalhos Por fazer / Feitas sempre visíveis quando a lista ≠ vazia | Em falta (hoje só aparecem se o grupo tem itens) |

**Modo deste plano:** ajustar o PR #4 na branch `feat/tasks-list`, não reescrever do zero.

### Arranque (antes da Task 1)

- [ ] **Step 0: Garantir checkout na branch do PR**

```bash
cd /caminho/para/lumina
git fetch origin
git checkout feat/tasks-list
git pull --ff-only origin feat/tasks-list
git status -sb
flutter test
```

Expected: branch `feat/tasks-list`, working tree limpa (ou só docs locais), `flutter test` a verde no estado actual do PR.

---

## File map (depois deste plano)

| Ficheiro | Responsabilidade |
|---|---|
| `app/lib/domain/models/task.dart` | Modelo (já existe; sem mudanças previstas) |
| `app/lib/data/repositories/tasks_repository.dart` | Acesso à tabela + helpers; **mudar `sortTasks`** |
| `app/lib/data/repositories/providers.dart` | Já tem `tasksForSpaceProvider` (sem mudanças) |
| `app/lib/features/tasks/tasks_screen.dart` | Lista com 3 secções + FAB + diálogo |
| `app/lib/features/dashboard/dashboard_screen.dart` | Atalho para `/tasks` (já no PR; manter) |
| `app/l10n/app_pt_PT.arb` | + `tasksSectionCancelled` |
| `app/test/tasks_repository_test.dart` | Ordenação com canceladas no fim |
| `app/test/tasks_screen_test.dart` | Secção Canceladas + cabeçalhos |
| `app/test/fakes.dart` | `FakeTasks` (já existe; sem mudanças de API) |
| `docs/STATUS.md` | Nota da secção Canceladas |
| `docs/superpowers/specs/2026-11-06-tasks-list-design.md` | Secção 12 já fechada no checkout local; sincronizar com o repo se necessário |

---

### Task 1: `sortTasks` passa a manter canceladas

**Files:**
- Modify: `app/lib/data/repositories/tasks_repository.dart` (função `sortTasks` e o comentário acima)
- Test: `app/test/tasks_repository_test.dart`

**Interfaces:**
- Consumes: `Task`, `TaskStatus` (`domain/models/task.dart`, `enums.dart`)
- Produces: `List<Task> sortTasks(List<Task> tasks)`: ordem: todo (created_at asc) → in_progress (created_at asc) → done (completed_at desc, fallback created_at) → cancelled (created_at desc). Já não filtra canceladas.

- [ ] **Step 1: Escrever o teste que falha**

Substituir o teste actual `sortTasks: todo, in_progress, feitas; sem canceladas` em `app/test/tasks_repository_test.dart` por:

```dart
  test('sortTasks: todo, in_progress, feitas, canceladas no fim', () {
    final older = DateTime.utc(2026, 11, 1);
    final newer = DateTime.utc(2026, 11, 3);
    final sorted = sortTasks([
      _task('c2', TaskStatus.cancelled, older),
      _task('c1', TaskStatus.cancelled, newer),
      _task('d2', TaskStatus.done, older, completed: newer),
      _task('p', TaskStatus.inProgress, older),
      _task('d1', TaskStatus.done, newer, completed: older),
      _task('t2', TaskStatus.todo, newer),
      _task('t1', TaskStatus.todo, older),
    ]);
    expect(sorted.map((t) => t.id), ['t1', 't2', 'p', 'd2', 'd1', 'c1', 'c2']);
  });
```

(O helper `_task` no ficheiro já existe; reutilizar.)

- [ ] **Step 2: Correr o teste e confirmar que falha**

Run: `cd app && flutter test test/tasks_repository_test.dart --name "sortTasks"`

Expected: FAIL: a ordem actual omite `c1`/`c2` (ou não os coloca no fim com created_at desc).

- [ ] **Step 3: Implementação mínima**

Em `app/lib/data/repositories/tasks_repository.dart`, substituir `sortTasks` e o comentário por:

```dart
/// Por fazer (todo, depois in_progress, `created_at` asc), feitas
/// (`completed_at` desc, senão `created_at`), e canceladas no fim
/// (`created_at` desc). A UI é que decide que secções mostrar.
List<Task> sortTasks(List<Task> tasks) {
  final sorted = [...tasks];
  sorted.sort((a, b) {
    final rank = _rank(a.status).compareTo(_rank(b.status));
    if (rank != 0) return rank;
    if (a.status == TaskStatus.done) {
      final ad = a.completedAt ?? a.createdAt;
      final bd = b.completedAt ?? b.createdAt;
      return bd.compareTo(ad);
    }
    if (a.status == TaskStatus.cancelled) {
      return b.createdAt.compareTo(a.createdAt);
    }
    return a.createdAt.compareTo(b.createdAt);
  });
  return sorted;
}
```

Manter `_rank` como está (`todo` 0, `inProgress` 1, `done` 2, `cancelled` 3).

- [ ] **Step 4: Correr o teste e confirmar que passa**

Run: `cd app && flutter test test/tasks_repository_test.dart`

Expected: PASS (todos os testes do ficheiro).

- [ ] **Step 5: Commit**

```bash
git add app/lib/data/repositories/tasks_repository.dart app/test/tasks_repository_test.dart
git commit -m "$(cat <<'EOF'
fix(tasks): keep cancelled tasks in sortTasks

Canceladas passam a ir no fim da lista ordenada; a UI mostra a secção.
EOF
)"
```

---

### Task 2: Chave ARB `tasksSectionCancelled`

**Files:**
- Modify: `app/l10n/app_pt_PT.arb`
- Regenerated (não editar à mão): `app/lib/core/i18n/gen/*` via gen-l10n

**Interfaces:**
- Consumes: gen-l10n a partir de `l10n.yaml`
- Produces: `AppLocalizations.tasksSectionCancelled` → `"Canceladas"`

- [ ] **Step 1: Acrescentar a chave no ARB**

No fim de `app/l10n/app_pt_PT.arb`, depois de `"tasksSectionDone": "Feitas"`, acrescentar a vírgula e a chave:

```json
  "tasksSectionDone": "Feitas",
  "tasksSectionCancelled": "Canceladas"
}
```

- [ ] **Step 2: Regenerar l10n e verificar**

Run:

```bash
cd app && flutter gen-l10n && rg "tasksSectionCancelled" lib/core/i18n/gen/
```

Expected: aparece o getter `String get tasksSectionCancelled => 'Canceladas';` (ou equivalente) nos ficheiros gerados.

- [ ] **Step 3: Commit**

```bash
git add app/l10n/app_pt_PT.arb
# Se o gen estiver versionado no repo, acrescentar também lib/core/i18n/gen/
# (no Lumina o gen costuma NÃO estar versionado; confirma com git status)
git status -sb
git add -u app/l10n/
git commit -m "$(cat <<'EOF'
feat(tasks): add tasksSectionCancelled ARB string
EOF
)"
```

Se `git status` mostrar ficheiros novos em `lib/core/i18n/gen/` e o `.gitignore` os ignorar, não os forces.

---

### Task 3: Ecrã com secção Canceladas e cabeçalhos fixos

**Files:**
- Modify: `app/lib/features/tasks/tasks_screen.dart` (corpo de `_TaskListState.build`, método `_tile`)
- Test: `app/test/tasks_screen_test.dart`

**Interfaces:**
- Consumes: `tasksForSpaceProvider`, `TasksRepository.markDone` / `create`, `Task`, `TaskStatus`, `t.tasksSectionCancelled`
- Produces: UI com keys `tasks-section-todo`, `tasks-section-done`, `tasks-section-cancelled`, `task-tile-<id>`, `task-check-<id>` (só em Por fazer / Feitas)

Regras de secções (decisão fechada):

1. `tasks.isEmpty` → `tasksEmpty` (sem cabeçalhos, sem Canceladas).
2. Caso contrário: mostrar sempre cabeçalhos Por fazer e Feitas; mostrar Canceladas só se `cancelled.isNotEmpty`.
3. Canceladas: `ListTile` só com título (sem checkbox). Sem acção.
4. Feitas: checkbox marcada com `onChanged: null`.
5. Por fazer (`todo` e `in_progress`): checkbox desmarcada; toque chama `markDone`.

- [ ] **Step 1: Escrever os testes de widget que falham**

Acrescentar a `app/test/tasks_screen_test.dart`:

```dart
  testWidgets('mostra Canceladas e cabeçalhos vazios de Por fazer/Feitas', (
    tester,
  ) async {
    await _pump(
      tester,
      FakeTasks([_task('c1', 'Tarefa morta', TaskStatus.cancelled)]),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tasks-empty')), findsNothing);
    expect(find.byKey(const Key('tasks-section-todo')), findsOneWidget);
    expect(find.byKey(const Key('tasks-section-done')), findsOneWidget);
    expect(find.byKey(const Key('tasks-section-cancelled')), findsOneWidget);
    expect(find.text('Canceladas'), findsOneWidget);
    expect(find.text('Tarefa morta'), findsOneWidget);
    expect(find.byKey(const Key('task-check-c1')), findsNothing);
  });

  testWidgets('in_progress aparece em Por fazer', (tester) async {
    await _pump(
      tester,
      FakeTasks([_task('p1', 'A meio', TaskStatus.inProgress)]),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tasks-section-todo')), findsOneWidget);
    expect(find.text('A meio'), findsOneWidget);
    expect(find.byKey(const Key('task-check-p1')), findsOneWidget);
  });
```

- [ ] **Step 2: Correr e confirmar falha**

Run: `cd app && flutter test test/tasks_screen_test.dart --name "Canceladas"`

Expected: FAIL: key `tasks-section-cancelled` em falta (e/ou cabeçalhos vazios em falta).

- [ ] **Step 3: Actualizar o ecrã**

No `data:` de `_TaskListState.build` em `app/lib/features/tasks/tasks_screen.dart`, substituir a partição e o `ListView` por:

```dart
      data: (tasks) {
        if (tasks.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                t.tasksEmpty,
                key: const Key('tasks-empty'),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        final todo = [
          for (final task in tasks)
            if (task.status == TaskStatus.todo ||
                task.status == TaskStatus.inProgress)
              task,
        ];
        final done = [
          for (final task in tasks)
            if (task.status == TaskStatus.done) task,
        ];
        final cancelled = [
          for (final task in tasks)
            if (task.status == TaskStatus.cancelled) task,
        ];
        return RefreshIndicator(
          onRefresh: () => ref
              .refresh(p.future)
              .then<void>(
                (_) {},
                onError: (Object _, StackTrace _) {
                  // o erro aparece no próprio ecrã
                },
              ),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
            children: [
              _Section(
                t.tasksSectionTodo,
                key: const Key('tasks-section-todo'),
              ),
              for (final task in todo) _tile(task, kind: _TileKind.open),
              _Section(
                t.tasksSectionDone,
                key: const Key('tasks-section-done'),
              ),
              for (final task in done) _tile(task, kind: _TileKind.done),
              if (cancelled.isNotEmpty) ...[
                _Section(
                  t.tasksSectionCancelled,
                  key: const Key('tasks-section-cancelled'),
                ),
                for (final task in cancelled)
                  _tile(task, kind: _TileKind.cancelled),
              ],
            ],
          ),
        );
      },
```

Acrescentar o enum e actualizar `_tile` no mesmo ficheiro (junto da classe `_TaskListState`):

```dart
enum _TileKind { open, done, cancelled }

  Widget _tile(Task task, {required _TileKind kind}) {
    final busy = _busy.contains(task.id);
    if (kind == _TileKind.cancelled) {
      return ListTile(
        key: Key('task-tile-${task.id}'),
        title: Text(task.title),
      );
    }
    final isDone = kind == _TileKind.done;
    return ListTile(
      key: Key('task-tile-${task.id}'),
      leading: Checkbox(
        key: Key('task-check-${task.id}'),
        value: isDone,
        onChanged: isDone || busy ? null : (_) => _complete(task),
      ),
      title: Text(task.title),
    );
  }
```

Remover a assinatura antiga `_tile(Task task, {required bool done})` se ainda existir.

- [ ] **Step 4: Correr os testes do ecrã**

Run: `cd app && flutter test test/tasks_screen_test.dart`

Expected: PASS (inclui os testes antigos de criar/concluir/erro/vazio/sem espaço).

- [ ] **Step 5: Commit**

```bash
git add app/lib/features/tasks/tasks_screen.dart app/test/tasks_screen_test.dart
git commit -m "$(cat <<'EOF'
feat(tasks): show Canceladas section and fixed list headers

Por fazer e Feitas aparecem sempre que há tarefas; Canceladas só com itens.
EOF
)"
```

---

### Task 4: Docs STATUS + verificação final

**Files:**
- Modify: `docs/STATUS.md` (secção `feat/tasks-list`)
- Optionally sync: `docs/superpowers/specs/2026-11-06-tasks-list-design.md` (secção 12 fechada; se o PR tiver a versão curta, substituir pela do checkout local ou pelo menos alinhar as decisões)

**Interfaces:** nenhum código de produção.

- [ ] **Step 1: Actualizar o bloco STATUS**

Substituir o bloco `## Branch feat/tasks-list` em `docs/STATUS.md` por:

```markdown
## Branch `feat/tasks-list` (lista de tarefas)
- `/tasks` deixa de ser placeholder. Com espaço escolhido: lista em "Por fazer" (`todo` e `in_progress`), "Feitas" (`done`) e "Canceladas" (`cancelled`, só leitura, só se houver itens). Com pelo menos uma tarefa, os cabeçalhos Por fazer e Feitas aparecem sempre (mesmo vazios). Lista vazia usa `tasksEmpty`.
- Não há RPC de criar nem de concluir nas migrações 0001–0010. A app faz `select` / `insert` / `update` em `tasks`, sob RLS. O trigger `validate_task` preenche `created_by`, `conceived_by` e, ao passar a `done`, `completed_at` e `executed_by`. Sem migração nova.
- Criar pede só o título (1–120, validado na app antes da rede) via FAB. Concluir é a checkbox em Por fazer; feitas ficam só de leitura (não reabre). A UI não cancela. Sem zona, prazo, pontos, materiais, verificação nem realtime.
- O painel ganha um atalho para `/tasks` (ícone, `push`), senão a rota ficava sem entrada a partir do ecrã que a app abre.
- Texto novo em `l10n/app_pt_PT.arb` (inclui `tasksSectionCancelled`). Estados de carregamento, erro ("Tentar outra vez"), vazio e puxar para atualizar. Sem retry automático do Riverpod.
```

- [ ] **Step 2: Alinhar a spec no repo (se ainda for a versão curta do PR)**

Se `docs/superpowers/specs/2026-11-06-tasks-list-design.md` no branch ainda for o resumo de 21 linhas do PR, copiar a spec completa do checkout local (já com secção 12 fechada) para esse caminho. Não editar o Google Doc.

- [ ] **Step 3: Suite completa + analyze + format**

Run:

```bash
cd app
dart format .
flutter analyze
flutter test
```

Expected: format sem alterações pendentes (ou só as que acabaste de formatar), analyze sem issues, todos os testes a verde.

- [ ] **Step 4: Commit**

```bash
git add docs/STATUS.md docs/superpowers/specs/2026-11-06-tasks-list-design.md
git commit -m "$(cat <<'EOF'
docs(tasks): record Canceladas decision and closed spec §12
EOF
)"
```

- [ ] **Step 5: Actualizar a descrição do PR #4 (manual / `gh`)**

Resumo a colar na descrição do PR (não merges):

```markdown
## Summary
- `/tasks`: lista do espaço em "Por fazer", "Feitas" e "Canceladas" (só leitura).
- Criar só com título (FAB). Marcar `todo`/`in_progress` → `done` por update directo.
- Sem migração. Sem RPC de criar/concluir. Feitas não reabrem; a UI não cancela.
- Cabeçalhos Por fazer e Feitas sempre visíveis quando há tarefas; Canceladas só com itens.
- Atalho no painel para `/tasks`.

## Test plan
- [ ] CI Flutter + Supabase
- [ ] Criar tarefa e vê-la em Por fazer
- [ ] Marcar checkbox → Feitas
- [ ] Tarefa cancelled (seed/manual na BD) aparece em Canceladas sem checkbox
```

Não faças merge neste plano.

---

## Self-review (autor do plano)

### Spec coverage

| Requisito da spec / decisões | Task |
|---|---|
| Lista por `select` + RLS | Já no PR #4; mantido |
| Criar por `insert` (título 1–120) | Já no PR #4; mantido |
| Concluir por `update` status=done | Já no PR #4; mantido |
| Provider por espaço, invalidate, sem retry | Já no PR #4; mantido |
| FAB criar | Já no PR #4; mantido |
| Feitas só leitura | Já no PR #4; mantido |
| `in_progress` em Por fazer | Já no PR #4; reforçado no teste Task 3 |
| Secção Canceladas + ARB | Tasks 1–3 |
| Cabeçalhos Por fazer/Feitas sempre (lista ≠ vazia) | Task 3 |
| `tasksEmpty` quando zero tarefas | Já no PR #4; mantido |
| Erros PT-PT / retry / pull-to-refresh | Já no PR #4; mantido |
| Sem migrações / pgTAP intacto | Global Constraints |
| Testes repo + widget | Tasks 1 e 3 |
| STATUS actualizado | Task 4 |

### Placeholder scan

Sem TBD / "implement later" / "similar to Task N".

### Type consistency

- `sortTasks(List<Task>) → List<Task>` (já não filtra)
- `_TileKind { open, done, cancelled }`
- Keys: `tasks-section-cancelled`, `tasksSectionCancelled`
- `FakeTasks` continua a chamar `sortTasks`; canceladas passam a aparecer na lista do fake automaticamente após Task 1

### Nota sobre o checkout local

O store em `/cursor/stores/.../lumina` pode não ser um git repo completo. A execução deve trabalhar na cópia com `origin` (clone ou worktree) na branch `feat/tasks-list` do PR #4.
