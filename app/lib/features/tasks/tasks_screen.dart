import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../domain/models/task.dart';
import 'task_placement.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_shell.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/tasks_repository.dart';
import '../../core/errors/friendly_error.dart';
import '../../data/repositories/space_members_repository.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/space_member.dart';
import 'task_detail_screen.dart';

/// Filtros rápidos abertos a partir do painel pessoal (R-28).
enum TasksFilter { open, dueSoon, overdue }

TasksFilter? tasksFilterFromQuery(String? raw) => switch (raw) {
  'open' => TasksFilter.open,
  'due_soon' => TasksFilter.dueSoon,
  'overdue' => TasksFilter.overdue,
  _ => null,
};

/// `mine=1` vem dos atalhos do painel pessoal (J2, R-28).
bool mineFromQuery(String? raw) => raw == '1' || raw == 'true';

bool matchesTasksFilter(Task task, TasksFilter filter, DateTime now) {
  if (!task.isOpen) return false;
  return switch (filter) {
    TasksFilter.open => true,
    TasksFilter.overdue => isTaskOverdue(task, now),
    TasksFilter.dueSoon =>
      task.dueAt != null &&
          !isTaskOverdue(task, now) &&
          !task.dueAt!.isAfter(now.add(const Duration(hours: 48))),
  };
}

/// Lista do espaço atual: criar com título e passar de todo a done.
class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key, this.initialFilter, this.initialMine = false});

  final TasksFilter? initialFilter;

  /// Só as tarefas atribuídas ao utilizador atual (atalhos do painel pessoal).
  final bool initialMine;

  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    String spaceId,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateTaskDialog(spaceId: spaceId),
    );
    if (created == true) {
      container.invalidate(tasksForSpaceProvider(spaceId));
      container.invalidate(myDashboardProvider(spaceId));
      container.invalidate(spaceDashboardProvider(spaceId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    void toSpaces() => GoRouter.maybeOf(context)?.go(AppRoutes.spaces);
    if (spaceId == null) {
      return LuminaScaffold(
        title: t.navTasks,
        currentRoute: AppRoutes.tasks,
        showSpaceChip: false,
        body: Padding(
          padding: const EdgeInsets.all(LuminaSpacing.lg),
          child: LuminaEmptyState(
            showLogo: true,
            title: t.dashNoSpace,
            actionLabel: t.dashChooseSpace,
            onAction: toSpaces,
          ),
        ),
      );
    }
    return LuminaScaffold(
      title: t.navTasks,
      currentRoute: AppRoutes.tasks,
      actions: [
        LuminaRefreshButton(
          key: const Key('tasks-refresh'),
          tooltip: t.actionRefresh,
          onPressed: () => ref.invalidate(tasksForSpaceProvider(spaceId)),
        ),
      ],
      body: _TaskList(
        spaceId: spaceId,
        initialFilter: initialFilter,
        initialMine: initialMine,
        onCreate: () => _create(context, ref, spaceId),
      ),
    );
  }
}

class _TaskList extends ConsumerStatefulWidget {
  const _TaskList({
    required this.spaceId,
    required this.onCreate,
    this.initialFilter,
    this.initialMine = false,
  });
  final String spaceId;
  final VoidCallback onCreate;
  final TasksFilter? initialFilter;
  final bool initialMine;

  @override
  ConsumerState<_TaskList> createState() => _TaskListState();
}

class _TaskListState extends ConsumerState<_TaskList> {
  final _busy = <String>{};
  TasksFilter? _filter;
  bool _mine = false;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    _mine = widget.initialMine;
  }

  @override
  void didUpdateWidget(covariant _TaskList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter ||
        oldWidget.initialMine != widget.initialMine) {
      _filter = widget.initialFilter;
      _mine = widget.initialMine;
    }
  }

  void _clearFilter() => setState(() {
    _filter = null;
    _mine = false;
  });

  /// Com `mine`, o chip diz que são só as minhas (J2).
  String _activeFilterLabel(AppLocalizations t) {
    final f = _filter;
    if (!_mine) return _filterLabel(t, f!);
    return switch (f) {
      null => t.tasksFilterMine,
      TasksFilter.open => t.tasksFilterMineOpen,
      TasksFilter.dueSoon => t.tasksFilterMineDueSoon,
      TasksFilter.overdue => t.tasksFilterMineOverdue,
    };
  }

  String _filterLabel(AppLocalizations t, TasksFilter f) => switch (f) {
    TasksFilter.open => t.tasksFilterOpen,
    TasksFilter.dueSoon => t.tasksFilterDueSoon,
    TasksFilter.overdue => t.tasksFilterOverdue,
  };

  Future<void> _complete(Task task) async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (!_busy.add(task.id)) return;
    setState(() {});
    final t = AppLocalizations.of(context);
    try {
      await container.read(tasksRepositoryProvider).markDone(task.id);
      container.invalidate(tasksForSpaceProvider(widget.spaceId));
      container.invalidate(myDashboardProvider(widget.spaceId));
      container.invalidate(spaceDashboardProvider(widget.spaceId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.tasksCompleteError),
            ),
          ),
        );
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
      loading: () => const LuminaSkeletonList(),
      error: (_, _) => _Message(
        text: t.tasksLoadError,
        action: t.retry,
        onAction: () => ref.invalidate(p),
      ),
      data: (tasks) {
        if (tasks.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(LuminaSpacing.lg),
            child: LuminaEmptyState(
              showMascot: true,
              title: t.tasksEmpty,
              actionKey: const Key('tasks-create'),
              actionIcon: Icons.add,
              actionLabel: t.tasksCreate,
              onAction: widget.onCreate,
              secondaryActionLabel: t.actionRefresh,
              onSecondaryAction: () => ref.invalidate(p),
              key: const Key('tasks-empty'),
            ),
          );
        }
        final now = ref.watch(clockProvider)();
        final activeFilter = _filter;
        final mine = _mine;
        final myId = ref.watch(authRepositoryProvider).userId;
        final filterActive = activeFilter != null || mine;
        final visible = !filterActive
            ? tasks
            : [
                for (final task in tasks)
                  if ((activeFilter == null ||
                          matchesTasksFilter(task, activeFilter, now)) &&
                      (!mine || (myId != null && task.assigneeId == myId)))
                    task,
              ];
        final todo = [
          for (final task in visible)
            if (task.status == TaskStatus.todo ||
                task.status == TaskStatus.inProgress)
              task,
        ];
        final done = [
          for (final task in visible)
            if (task.status == TaskStatus.done) task,
        ];
        final cancelled = [
          for (final task in visible)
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              if (filterActive)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      InputChip(
                        key: const Key('tasks-active-filter'),
                        label: Text(_activeFilterLabel(t)),
                        deleteButtonTooltipMessage: t.filterClear,
                        onDeleted: _clearFilter,
                      ),
                      TextButton(
                        key: const Key('tasks-clear-filter'),
                        onPressed: _clearFilter,
                        child: Text(t.filterClear),
                      ),
                    ],
                  ),
                ),
              if (filterActive && visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    t.tasksFilterEmpty,
                    key: const Key('tasks-filter-empty'),
                    textAlign: TextAlign.center,
                  ),
                ),
              LuminaCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LuminaProgressBar(
                      completed: done.length,
                      total: todo.length + done.length,
                      label: t.tasksProgress(
                        done.length,
                        todo.length + done.length,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const Key('tasks-create'),
                        onPressed: widget.onCreate,
                        icon: const Icon(Icons.add),
                        label: Text(t.tasksCreate),
                      ),
                    ),
                  ],
                ),
              ),
              LuminaLumaBanner(
                message: t.tasksLumaTip,
                onTap: () =>
                    GoRouter.maybeOf(context)?.push(AppRoutes.shopping),
              ),
              LuminaSectionHeader(
                title: t.tasksSectionTodo,
                key: const Key('tasks-section-todo'),
                showAccent: true,
              ),
              for (final task in todo) _tile(task, kind: _TileKind.open),
              LuminaSectionHeader(
                title: t.tasksSectionDone,
                key: const Key('tasks-section-done'),
              ),
              for (final task in done) _tile(task, kind: _TileKind.done),
              if (cancelled.isNotEmpty) ...[
                LuminaSectionHeader(
                  title: t.tasksSectionCancelled,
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
    final t = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sub = _subtitle(task);
    if (kind == _TileKind.cancelled) {
      return LuminaCard(
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          key: Key('task-tile-${task.id}'),
          dense: true,
          title: Text(task.title),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ?sub,
              const SizedBox(height: 6),
              LuminaStatusBadge(
                label: t.tasksStatusCancelled,
                icon: Icons.block,
                tone: LuminaBadgeTone.neutral,
              ),
            ],
          ),
          onTap: () => _open(task),
        ),
      );
    }
    final busy = _busy.contains(task.id);
    final isDone = kind == _TileKind.done;
    final inProgress = task.status == TaskStatus.inProgress;
    final myId = ref.watch(authRepositoryProvider).userId;
    final members =
        ref.watch(spaceMembersForSpaceProvider(widget.spaceId)).value ??
        const <SpaceMember>[];
    final isAdmin = members.any(
      (m) => m.userId == myId && m.role == SpaceRole.admin,
    );
    final canComplete = canCompleteTask(
      task: task,
      userId: myId,
      isAdmin: isAdmin,
    );
    return LuminaCard(
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.symmetric(vertical: 4),
      borderColor: isDone
          ? (isDark ? LuminaTokens.turquesa : LuminaTokens.verdeProfundo)
          : null,
      child: ListTile(
        key: Key('task-tile-${task.id}'),
        dense: true,
        leading: Checkbox(
          key: Key('task-check-${task.id}'),
          value: isDone,
          onChanged: isDone || busy || !canComplete
              ? null
              : (_) => _complete(task),
        ),
        title: Text(
          task.title,
          style: isDone
              ? TextStyle(
                  decoration: TextDecoration.lineThrough,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                )
              : null,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ?sub,
            const SizedBox(height: 6),
            LuminaStatusBadge(
              label: isDone
                  ? t.tasksStatusDone
                  : (inProgress ? t.tasksStatusInProgress : t.tasksStatusTodo),
              icon: isDone
                  ? Icons.check_circle_outline
                  : (inProgress
                        ? Icons.timelapse
                        : Icons.radio_button_unchecked),
              tone: isDone
                  ? LuminaBadgeTone.success
                  : (inProgress
                        ? LuminaBadgeTone.info
                        : LuminaBadgeTone.warning),
            ),
          ],
        ),
        onTap: () => _open(task),
      ),
    );
  }

  Widget? _subtitle(Task task) {
    final t = AppLocalizations.of(context);
    final zones = ref.watch(zonesForSpaceProvider(widget.spaceId)).value ?? [];
    final members =
        ref.watch(spaceMembersForSpaceProvider(widget.spaceId)).value ??
        const <SpaceMember>[];
    String? name;
    if (task.zoneId != null) {
      for (final z in zones) {
        if (z.id == task.zoneId) {
          name = z.name;
          break;
        }
      }
    }
    String? assigneeName;
    if (task.assigneeId != null) {
      for (final m in members) {
        if (m.userId == task.assigneeId) {
          assigneeName = memberDisplayName(m, t.dashUnknownMember);
          break;
        }
      }
    }
    final line = taskDetailsLine(
      t,
      task,
      zoneName: name,
      assigneeName: assigneeName,
      now: ref.watch(clockProvider)(),
    );
    if (line.isEmpty) return null;
    return Text(line, key: Key('task-meta-${task.id}'));
  }
}

enum _TileKind { open, done, cancelled }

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
  final _points = TextEditingController(text: '10');
  bool _busy = false;
  String? _error;
  String? _zoneId;
  DateTime? _dueAt;
  String? _assigneeId;

  @override
  void dispose() {
    _title.dispose();
    _points.dispose();
    super.dispose();
  }

  Future<void> _submit(bool isAdmin) async {
    final t = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    final parsedPoints = isAdmin ? parseTaskPoints(_points.text) : null;
    if (isAdmin && parsedPoints == null) {
      setState(() => _error = t.tasksPointsInvalid);
      return;
    }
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
            assigneeId: isAdmin ? _assigneeId : null,
            points: parsedPoints,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(t, e, fallback: t.tasksCreateError);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final myId = ref.watch(authRepositoryProvider).userId;
    final members =
        ref.watch(spaceMembersForSpaceProvider(widget.spaceId)).value ??
        const <SpaceMember>[];
    final isAdmin = members.any(
      (m) => m.userId == myId && m.role == SpaceRole.admin,
    );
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
                if (isAdmin && members.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    key: const Key('task-assignee'),
                    // ignore: deprecated_member_use
                    value: _assigneeId,
                    decoration: InputDecoration(labelText: t.tasksAssignee),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(t.tasksNoAssignee),
                      ),
                      for (final m in members)
                        DropdownMenuItem<String?>(
                          value: m.userId,
                          child: Text(
                            memberDisplayName(m, t.dashUnknownMember),
                          ),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _assigneeId = v),
                  ),
                ],
                if (isAdmin) ...[
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const Key('task-points-input'),
                    controller: _points,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: t.tasksPointsLabel),
                    validator: (v) => parseTaskPoints(v ?? '') != null
                        ? null
                        : t.tasksPointsInvalid,
                  ),
                ],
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
            onPressed: _busy ? null : () => _submit(isAdmin),
            child: Text(t.create),
          ),
        ],
      ),
    );
  }
}
