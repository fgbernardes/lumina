import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/space_members_repository.dart';
import '../../data/repositories/tasks_repository.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/space_member.dart';
import '../../domain/models/task.dart';
import '../../domain/models/task_supply.dart';
import '../expenses/expenses_screen.dart';
import 'task_placement.dart';

/// Materiais de uma tarefa: acrescentar e marcar «em falta» (vai para compras).
class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({super.key, required this.task});
  final Task task;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateSupplyDialog(task: task),
    );
    if (created == true) {
      container.invalidate(suppliesForTaskProvider(task.id));
      container.invalidate(shoppingForSpaceProvider(task.spaceId));
      container.invalidate(myDashboardProvider(task.spaceId));
      container.invalidate(spaceDashboardProvider(task.spaceId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final list = ref.watch(tasksForSpaceProvider(task.spaceId)).value;
    final current = [if (list != null) ...list.where((x) => x.id == task.id)];
    final shown = current.isNotEmpty ? current.first : task;
    final myId = ref.watch(authRepositoryProvider).userId;
    final members = ref.watch(spaceMembersForSpaceProvider(task.spaceId));
    final isAdmin = (members.value ?? const <SpaceMember>[]).any(
      (m) => m.userId == myId && m.role == SpaceRole.admin,
    );
    final canEdit = canEditTask(task: shown, userId: myId, isAdmin: isAdmin);
    final canDelete = canDeleteTask(
      task: shown,
      userId: myId,
      isAdmin: isAdmin,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(shown.title),
        actions: [
          if (shown.status != TaskStatus.cancelled)
            IconButton(
              key: const Key('task-create-expense'),
              tooltip: t.expenseCreateFromItem,
              icon: const Icon(Icons.euro),
              onPressed: () async {
                final created = await showCreateExpenseDialog(
                  context,
                  ref,
                  spaceId: shown.spaceId,
                  initialTitle: shown.title,
                  taskId: shown.id,
                );
                if (created == true && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(t.expenseCreatedFromOrigin)),
                  );
                }
              },
            ),
          if (canDelete) _DeleteTaskButton(task: shown),
        ],
      ),
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(
              key: const Key('supply-create'),
              onPressed: () => _add(context, ref),
              icon: const Icon(Icons.add),
              label: Text(t.tasksSupplyAdd),
            )
          : null,
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 112),
        children: [
          _TaskDetails(task: shown, canEdit: canEdit, isAdmin: isAdmin),
          _TaskCpeSection(task: shown),
          if (canEdit) _OpenActions(task: shown),
          if (shown.status == TaskStatus.done)
            _DoneActions(task: shown, userId: myId, isAdmin: isAdmin),
          if (shown.status == TaskStatus.cancelled)
            _CancelledActions(task: shown, userId: myId, isAdmin: isAdmin),
          _SupplyList(task: shown, canEdit: canEdit),
        ],
      ),
    );
  }
}

class _TaskDetails extends ConsumerStatefulWidget {
  const _TaskDetails({
    required this.task,
    required this.canEdit,
    required this.isAdmin,
  });
  final Task task;
  final bool canEdit;
  final bool isAdmin;

  @override
  ConsumerState<_TaskDetails> createState() => _TaskDetailsState();
}

class _TaskDetailsState extends ConsumerState<_TaskDetails> {
  bool _busy = false;
  late final TextEditingController _pointsCtrl;
  String? _pointsError;

  @override
  void initState() {
    super.initState();
    _pointsCtrl = TextEditingController(text: '${widget.task.points}');
  }

  @override
  void didUpdateWidget(covariant _TaskDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.task.points != widget.task.points) {
      _pointsCtrl.text = '${widget.task.points}';
    }
  }

  @override
  void dispose() {
    _pointsCtrl.dispose();
    super.dispose();
  }

  Future<void> _savePoints() async {
    final t = AppLocalizations.of(context);
    final parsed = parseTaskPoints(_pointsCtrl.text);
    if (parsed == null) {
      setState(() => _pointsError = t.tasksPointsInvalid);
      return;
    }
    setState(() => _pointsError = null);
    await _save(points: parsed, updatePoints: true);
  }

  Future<void> _save({
    String? zoneId,
    bool updateZone = false,
    DateTime? dueAt,
    bool updateDue = false,
    String? assigneeId,
    bool updateAssignee = false,
    int? points,
    bool updatePoints = false,
  }) async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (_busy) return;
    setState(() => _busy = true);
    final t = AppLocalizations.of(context);
    try {
      await container
          .read(tasksRepositoryProvider)
          .updateDetails(
            widget.task.id,
            zoneId: zoneId,
            dueAt: dueAt == null ? null : taskDueOn(dueAt),
            assigneeId: assigneeId,
            points: points,
            updateZone: updateZone,
            updateDue: updateDue,
            updateAssignee: updateAssignee,
            updatePoints: updatePoints,
          );
      container.invalidate(tasksForSpaceProvider(widget.task.spaceId));
      container.invalidate(myDashboardProvider(widget.task.spaceId));
      container.invalidate(spaceDashboardProvider(widget.task.spaceId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.tasksDetailsError),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final zones =
        ref.watch(zonesForSpaceProvider(widget.task.spaceId)).value ?? const [];
    final members =
        ref.watch(spaceMembersForSpaceProvider(widget.task.spaceId)).value ??
        const <SpaceMember>[];
    final currentAssignee = widget.task.assigneeId;
    final assigneeInList =
        currentAssignee != null &&
        members.any((m) => m.userId == currentAssignee);
    String assigneeLabel = t.tasksNoAssignee;
    if (currentAssignee != null) {
      final match = members
          .where((m) => m.userId == currentAssignee)
          .firstOrNull;
      assigneeLabel = match != null
          ? memberDisplayName(match, t.dashUnknownMember)
          : t.dashUnknownMember;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TaskPlacementFields(
            zones: zones,
            zoneId: widget.task.zoneId,
            dueAt: widget.task.dueAt,
            readOnly: !widget.canEdit || _busy,
            onZoneId: (v) => _save(zoneId: v, updateZone: true),
            onDueAt: (v) => _save(dueAt: v, updateDue: true),
          ),
          if (widget.isAdmin && widget.canEdit && members.isNotEmpty)
            DropdownButtonFormField<String?>(
              key: const Key('task-assignee'),
              // ignore: deprecated_member_use
              value: assigneeInList ? currentAssignee : null,
              decoration: InputDecoration(labelText: t.tasksAssignee),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(t.tasksNoAssignee),
                ),
                for (final m in members)
                  DropdownMenuItem<String?>(
                    value: m.userId,
                    child: Text(memberDisplayName(m, t.dashUnknownMember)),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (v) => _save(assigneeId: v, updateAssignee: true),
            )
          else if (currentAssignee != null)
            ListTile(
              key: const Key('task-assignee-readonly'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(t.tasksAssignee),
              subtitle: Text(assigneeLabel),
            ),
          if (widget.isAdmin && widget.canEdit) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('task-points-input'),
                    controller: _pointsCtrl,
                    enabled: !_busy,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: t.tasksPointsLabel,
                      errorText: _pointsError,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton.tonal(
                    key: const Key('task-points-save'),
                    onPressed: _busy ? null : _savePoints,
                    child: Text(t.tasksPointsSave),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SupplyList extends ConsumerStatefulWidget {
  const _SupplyList({required this.task, required this.canEdit});
  final Task task;
  final bool canEdit;

  @override
  ConsumerState<_SupplyList> createState() => _SupplyListState();
}

class _SupplyListState extends ConsumerState<_SupplyList> {
  final _busy = <String>{};

  Future<void> _toggle(TaskSupply supply, bool value) async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (!_busy.add(supply.id)) return;
    setState(() {});
    final t = AppLocalizations.of(context);
    try {
      await container
          .read(tasksRepositoryProvider)
          .setSupplyMissing(supply.id, isMissing: value);
      container.invalidate(suppliesForTaskProvider(widget.task.id));
      container.invalidate(shoppingForSpaceProvider(widget.task.spaceId));
      container.invalidate(myDashboardProvider(widget.task.spaceId));
      container.invalidate(spaceDashboardProvider(widget.task.spaceId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.tasksSupplyUpdateError),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(supply.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = suppliesForTaskProvider(widget.task.id);
    final value = ref.watch(p);
    return value.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.tasksSupplyLoadError, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.invalidate(p),
                child: Text(t.retry),
              ),
            ],
          ),
        ),
      ),
      data: (supplies) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
              child: Text(
                t.tasksSupplies,
                key: const Key('task-supplies-header'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (supplies.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  t.tasksNoSupplies,
                  key: const Key('task-supplies-empty'),
                  textAlign: TextAlign.center,
                ),
              ),
            for (final supply in supplies)
              SwitchListTile(
                key: Key('supply-tile-${supply.id}'),
                title: Text(supply.name),
                subtitle: Text(t.tasksSupplyMissing),
                value: supply.isMissing,
                onChanged: !widget.canEdit || _busy.contains(supply.id)
                    ? null
                    : (v) => _toggle(supply, v),
              ),
          ],
        );
      },
    );
  }
}

class _CreateSupplyDialog extends ConsumerStatefulWidget {
  const _CreateSupplyDialog({required this.task});
  final Task task;

  @override
  ConsumerState<_CreateSupplyDialog> createState() =>
      _CreateSupplyDialogState();
}

class _CreateSupplyDialogState extends ConsumerState<_CreateSupplyDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _missing = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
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
          .addSupply(
            taskId: widget.task.id,
            spaceId: widget.task.spaceId,
            name: _name.text,
            isMissing: _missing,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(t, e, fallback: t.tasksSupplyAddError);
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
        title: Text(t.tasksSupplyAddTitle),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('supply-name'),
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(labelText: t.tasksSupplyName),
                validator: (v) => isSupplyNameValid(v ?? '')
                    ? null
                    : t.tasksSupplyNameInvalid,
              ),
              SwitchListTile(
                key: const Key('supply-missing-new'),
                contentPadding: EdgeInsets.zero,
                title: Text(t.tasksSupplyMissing),
                value: _missing,
                onChanged: _busy ? null : (v) => setState(() => _missing = v),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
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
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('supply-create-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(t.create),
          ),
        ],
      ),
    );
  }
}

class _DoneActions extends ConsumerStatefulWidget {
  const _DoneActions({
    required this.task,
    required this.userId,
    required this.isAdmin,
  });

  final Task task;
  final String? userId;
  final bool isAdmin;

  @override
  ConsumerState<_DoneActions> createState() => _DoneActionsState();
}

class _DoneActionsState extends ConsumerState<_DoneActions> {
  var _busy = false;

  Future<void> _run(Future<void> Function() action, String error) async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (_busy) return;
    final t = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await action();
      container.invalidate(tasksForSpaceProvider(widget.task.spaceId));
      container.invalidate(myDashboardProvider(widget.task.spaceId));
      container.invalidate(spaceDashboardProvider(widget.task.spaceId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(t, e, fallback: error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final task = widget.task;
    final verify = canVerifyTask(
      task: task,
      userId: widget.userId,
      isAdmin: widget.isAdmin,
    );
    final reopen = canReopenTask(
      task: task,
      userId: widget.userId,
      isAdmin: widget.isAdmin,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.tasksPoints(task.points), key: const Key('task-points')),
          Text(
            task.isVerified ? t.tasksVerified : t.tasksPendingVerify,
            key: Key(task.isVerified ? 'task-verified' : 'task-pending'),
          ),
          if (!task.isVerified)
            Text(t.tasksVerifyHint, key: const Key('task-verify-hint')),
          if (verify)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('task-verify'),
                onPressed: _busy
                    ? null
                    : () => _run(
                        () => ref
                            .read(tasksRepositoryProvider)
                            .verifyTask(task.id),
                        t.tasksVerifyError,
                      ),
                child: Text(t.tasksVerify),
              ),
            ),
          if (reopen) ...[
            Text(t.tasksReopenHint, key: const Key('task-reopen-hint')),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('task-reopen'),
                onPressed: _busy
                    ? null
                    : () => _run(
                        () => ref.read(tasksRepositoryProvider).reopen(task.id),
                        t.tasksReopenError,
                      ),
                child: Text(t.tasksReopen),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OpenActions extends ConsumerStatefulWidget {
  const _OpenActions({required this.task});
  final Task task;

  @override
  ConsumerState<_OpenActions> createState() => _OpenActionsState();
}

class _OpenActionsState extends ConsumerState<_OpenActions> {
  bool _busy = false;

  Future<void> _confirmCancel() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.tasksCancelConfirmTitle),
        content: Text(t.tasksCancelConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('task-cancel-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.tasksCancelConfirm),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await container.read(tasksRepositoryProvider).cancelTask(widget.task.id);
      container.invalidate(tasksForSpaceProvider(widget.task.spaceId));
      container.invalidate(myDashboardProvider(widget.task.spaceId));
      container.invalidate(spaceDashboardProvider(widget.task.spaceId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.tasksCancelError),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setStatus(Future<void> Function() action) async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (_busy) return;
    setState(() => _busy = true);
    final t = AppLocalizations.of(context);
    try {
      await action();
      container.invalidate(tasksForSpaceProvider(widget.task.spaceId));
      container.invalidate(myDashboardProvider(widget.task.spaceId));
      container.invalidate(spaceDashboardProvider(widget.task.spaceId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.tasksStartError),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final inProgress = widget.task.status == TaskStatus.inProgress;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          if (!inProgress)
            FilledButton.tonalIcon(
              key: const Key('task-start'),
              onPressed: _busy
                  ? null
                  : () => _setStatus(
                      () => ref
                          .read(tasksRepositoryProvider)
                          .startTask(widget.task.id),
                    ),
              icon: const Icon(Icons.play_arrow),
              label: Text(t.tasksStart),
            )
          else
            OutlinedButton.icon(
              key: const Key('task-back-to-todo'),
              onPressed: _busy
                  ? null
                  : () => _setStatus(
                      () => ref
                          .read(tasksRepositoryProvider)
                          .reopen(widget.task.id),
                    ),
              icon: const Icon(Icons.undo),
              label: Text(t.tasksBackToTodo),
            ),
          TextButton.icon(
            key: const Key('task-cancel'),
            onPressed: _busy ? null : _confirmCancel,
            icon: const Icon(Icons.block),
            label: Text(t.tasksCancel),
          ),
        ],
      ),
    );
  }
}

class _CancelledActions extends ConsumerStatefulWidget {
  const _CancelledActions({
    required this.task,
    required this.userId,
    required this.isAdmin,
  });
  final Task task;
  final String? userId;
  final bool isAdmin;

  @override
  ConsumerState<_CancelledActions> createState() => _CancelledActionsState();
}

class _CancelledActionsState extends ConsumerState<_CancelledActions> {
  bool _busy = false;

  Future<void> _reopen() async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (_busy) return;
    setState(() => _busy = true);
    final t = AppLocalizations.of(context);
    try {
      await container.read(tasksRepositoryProvider).reopen(widget.task.id);
      container.invalidate(tasksForSpaceProvider(widget.task.spaceId));
      container.invalidate(myDashboardProvider(widget.task.spaceId));
      container.invalidate(spaceDashboardProvider(widget.task.spaceId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.tasksReopenError),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final reopen = canReopenTask(
      task: widget.task,
      userId: widget.userId,
      isAdmin: widget.isAdmin,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.tasksCancelledNotice, key: const Key('task-cancelled-notice')),
          if (reopen)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('task-reopen-cancelled'),
                onPressed: _busy ? null : _reopen,
                child: Text(t.tasksReopen),
              ),
            ),
        ],
      ),
    );
  }
}

/// Secção CPE (Conceção, Planeamento e Execução) no detalhe da tarefa (R-08).
class _TaskCpeSection extends ConsumerWidget {
  const _TaskCpeSection({required this.task});
  final Task task;

  String _resolveMember(
    String? userId,
    List<SpaceMember> members,
    String fallback,
  ) {
    if (userId == null) return fallback;
    final match = members.where((m) => m.userId == userId).firstOrNull;
    return match != null ? memberDisplayName(match, fallback) : fallback;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final members =
        ref.watch(spaceMembersForSpaceProvider(task.spaceId)).value ??
        const <SpaceMember>[];
    final fromLuma = task.ruleId != null;

    final conceivedText = task.conceivedBy != null
        ? _resolveMember(task.conceivedBy, members, t.dashUnknownMember)
        : (fromLuma ? t.navLuma : t.tasksCpeUnset);

    final String plannedText;
    if (fromLuma) {
      if (task.plannedBy != null) {
        final planner = _resolveMember(
          task.plannedBy,
          members,
          t.dashUnknownMember,
        );
        plannedText = '$planner (${t.navLuma})';
      } else {
        plannedText = t.navLuma;
      }
    } else if (task.plannedBy != null) {
      plannedText = _resolveMember(
        task.plannedBy,
        members,
        t.dashUnknownMember,
      );
    } else {
      plannedText = t.tasksCpeUnset;
    }

    final executedText = task.executedBy != null
        ? _resolveMember(task.executedBy, members, t.dashUnknownMember)
        : t.tasksCpePending;

    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        key: const Key('task-cpe-section'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.tasksCpeTitle, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            '${t.tasksCpeConceived}: $conceivedText',
            key: const Key('task-cpe-conceived'),
            style: theme.textTheme.bodyMedium,
          ),
          Text(
            '${t.tasksCpePlanned}: $plannedText',
            key: const Key('task-cpe-planned'),
            style: theme.textTheme.bodyMedium,
          ),
          Text(
            '${t.tasksCpeExecuted}: $executedText',
            key: const Key('task-cpe-executed'),
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _DeleteTaskButton extends ConsumerStatefulWidget {
  const _DeleteTaskButton({required this.task});
  final Task task;

  @override
  ConsumerState<_DeleteTaskButton> createState() => _DeleteTaskButtonState();
}

class _DeleteTaskButtonState extends ConsumerState<_DeleteTaskButton> {
  bool _busy = false;

  Future<void> _confirmDelete() async {
    final container = ProviderScope.containerOf(context, listen: false);
    if (_busy) return;
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.tasksDeleteConfirmTitle),
        content: Text(
          widget.task.isVerified && widget.task.points > 0
              ? '${t.tasksDeleteConfirmBody}\n\n${t.tasksDeleteConfirmPointsStay}'
              : t.tasksDeleteConfirmBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('task-delete-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.tasksDeleteConfirm),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await container.read(tasksRepositoryProvider).deleteTask(widget.task.id);
      container.invalidate(tasksForSpaceProvider(widget.task.spaceId));
      container.invalidate(suppliesForTaskProvider(widget.task.id));
      container.invalidate(shoppingForSpaceProvider(widget.task.spaceId));
      container.invalidate(myDashboardProvider(widget.task.spaceId));
      container.invalidate(spaceDashboardProvider(widget.task.spaceId));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(t, e, fallback: t.tasksDeleteError),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return IconButton(
      key: const Key('task-delete'),
      tooltip: t.tasksDelete,
      icon: const Icon(Icons.delete_outline),
      onPressed: _busy ? null : _confirmDelete,
    );
  }
}
