import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../domain/models/task.dart';
import 'task_placement.dart';
import '../../core/router/app_router.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/tasks_repository.dart';
import '../../domain/models/enums.dart';
import 'task_detail_screen.dart';

/// Lista do espaço atual: criar com título e passar de `todo` a `done`.
class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    String spaceId,
  ) async {
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateTaskDialog(spaceId: spaceId),
    );
    if (created == true) ref.invalidate(tasksForSpaceProvider(spaceId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    void toSpaces() => GoRouter.maybeOf(context)?.go(AppRoutes.spaces);
    if (spaceId == null) {
      return Scaffold(
        appBar: AppBar(title: Text(t.navTasks)),
        body: _Message(
          text: t.dashNoSpace,
          action: t.dashChooseSpace,
          onAction: toSpaces,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(t.navTasks)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('tasks-create'),
        onPressed: () => _create(context, ref, spaceId),
        icon: const Icon(Icons.add),
        label: Text(t.tasksCreate),
      ),
      body: _TaskList(spaceId: spaceId),
    );
  }
}

class _TaskList extends ConsumerStatefulWidget {
  const _TaskList({required this.spaceId});
  final String spaceId;

  @override
  ConsumerState<_TaskList> createState() => _TaskListState();
}

class _TaskListState extends ConsumerState<_TaskList> {
  final _busy = <String>{};

  Future<void> _complete(Task task) async {
    if (!_busy.add(task.id)) return;
    setState(() {});
    final t = AppLocalizations.of(context);
    try {
      await ref.read(tasksRepositoryProvider).markDone(task.id);
      ref.invalidate(tasksForSpaceProvider(widget.spaceId));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.tasksCompleteError)));
      }
    } finally {
      if (mounted) setState(() => _busy.remove(task.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = tasksForSpaceProvider(widget.spaceId);
    final value = ref.watch(p);
    return value.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _Message(
        text: t.tasksLoadError,
        action: t.retry,
        onAction: () => ref.invalidate(p),
      ),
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
    );
  }

  void _open(Task task) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => TaskDetailScreen(task: task)),
    );
  }

  Widget _tile(Task task, {required _TileKind kind}) {
    if (kind == _TileKind.cancelled) {
      return ListTile(
        key: Key('task-tile-${task.id}'),
        title: Text(task.title),
        subtitle: _subtitle(task),
        onTap: () => _open(task),
      );
    }
    final busy = _busy.contains(task.id);
    final isDone = kind == _TileKind.done;
    return ListTile(
      key: Key('task-tile-${task.id}'),
      leading: Checkbox(
        key: Key('task-check-${task.id}'),
        value: isDone,
        onChanged: isDone || busy ? null : (_) => _complete(task),
      ),
      title: Text(task.title),
      subtitle: _subtitle(task),
      onTap: () => _open(task),
    );
  }

  Widget? _subtitle(Task task) {
    final t = AppLocalizations.of(context);
    final zones = ref.watch(zonesForSpaceProvider(widget.spaceId)).value ?? [];
    String? name;
    if (task.zoneId != null) {
      for (final z in zones) {
        if (z.id == task.zoneId) {
          name = z.name;
          break;
        }
      }
    }
    final line = taskDetailsLine(t, task, zoneName: name);
    if (line.isEmpty) return null;
    return Text(line, key: Key('task-meta-${task.id}'));
  }
}

enum _TileKind { open, done, cancelled }

class _Section extends StatelessWidget {
  const _Section(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _Message extends StatelessWidget {
  const _Message({
    required this.text,
    required this.action,
    required this.onAction,
  });
  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: onAction, child: Text(action)),
        ],
      ),
    ),
  );
}

class _CreateTaskDialog extends ConsumerStatefulWidget {
  const _CreateTaskDialog({required this.spaceId});
  final String spaceId;

  @override
  ConsumerState<_CreateTaskDialog> createState() => _CreateTaskDialogState();
}

class _CreateTaskDialogState extends ConsumerState<_CreateTaskDialog> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _zoneId;
  DateTime? _dueAt;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final t = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(tasksRepositoryProvider)
          .create(
            spaceId: widget.spaceId,
            title: _title.text,
            zoneId: _zoneId,
            dueAt: _dueAt == null ? null : taskDueOn(_dueAt!),
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = t.tasksCreateError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(t.tasksCreateTitle),
        content: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  key: const Key('task-title'),
                  controller: _title,
                  autofocus: true,
                  decoration: InputDecoration(labelText: t.tasksTitle),
                  validator: (v) =>
                      isTaskTitleValid(v ?? '') ? null : t.tasksTitleInvalid,
                ),
                const SizedBox(height: 8),
                TaskPlacementFields(
                  zones:
                      ref.watch(zonesForSpaceProvider(widget.spaceId)).value ??
                      const [],
                  zoneId: _zoneId,
                  dueAt: _dueAt,
                  onZoneId: (v) => setState(() => _zoneId = v),
                  onDueAt: (v) => setState(() => _dueAt = v),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('task-create-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(t.create),
          ),
        ],
      ),
    );
  }
}
