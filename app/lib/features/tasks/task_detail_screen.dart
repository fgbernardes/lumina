import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/space_members_repository.dart';
import '../../data/repositories/tasks_repository.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/space_member.dart';
import '../../domain/models/task.dart';
import '../../domain/models/task_supply.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../expenses/expenses_screen.dart';
import 'task_placement.dart';
import 'task_status_badge.dart';

/// Materiais de uma tarefa: acrescentar e marcar «em falta» (vai para compras).
class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({super.key, required this.task});
  final Task task;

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
        title: LuminaFitText(t.tasksDetailTitle, oneLine: true),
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
      body: LuminaPageList(
        top: LuminaSpacing.sm,
        children: [
          LuminaTwoColumns(
            left: [
              LuminaCard(
                padding: const EdgeInsets.all(LuminaSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TaskHeader(task: shown),
                    const SizedBox(height: LuminaSpacing.xs),
                    if (canEdit) _OpenActions(task: shown),
                    if (shown.status == TaskStatus.done)
                      _DoneActions(task: shown, userId: myId, isAdmin: isAdmin),
                    if (shown.status == TaskStatus.cancelled)
                      _CancelledActions(
                        task: shown,
                        userId: myId,
                        isAdmin: isAdmin,
                      ),
                  ],
                ),
              ),
              _TaskCard(
                title: t.tasksDetailsTitle,
                child: _TaskDetails(
                  task: shown,
                  canEdit: canEdit,
                  isAdmin: isAdmin,
                ),
              ),
            ],
            right: [
              _TaskCpeSection(task: shown),
              LuminaCard(
                child: _SupplyList(task: shown, canEdit: canEdit),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// O que é a tarefa, onde e em que ponto está.
class _TaskHeader extends ConsumerWidget {
  const _TaskHeader({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final zone = ref
        .watch(zonesForSpaceProvider(task.spaceId))
        .value
        ?.where((z) => z.id == task.zoneId)
        .firstOrNull;
    final title = Semantics(
      header: true,
      child: Text(
        task.title,
        key: const Key('task-detail-title'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        if (zone == null)
          title
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              LuminaZoneFurniture(kind: zone.kind, showBackdrop: true),
              Expanded(child: title),
            ],
          ),
        Wrap(
          spacing: LuminaSpacing.sm,
          runSpacing: LuminaSpacing.sm,
          children: [
            TaskStatusBadge(task.status),
            LuminaPointsBadge(
              badgeKey: const Key('task-points'),
              label: t.tasksPoints(task.points),
            ),
          ],
        ),
      ],
    );
  }
}

/// Bloco do detalhe: título e conteúdo num cartão.
class _TaskCard extends StatelessWidget {
  const _TaskCard({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => LuminaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        child,
      ],
    ),
  );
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

  /// O que os campos mostram: muda logo com a escolha e volta ao que está
  /// guardado se a gravação falhar.
  late Task _shown = widget.task;

  @override
  void initState() {
    super.initState();
    _pointsCtrl = TextEditingController(text: '${widget.task.points}');
  }

  @override
  void didUpdateWidget(covariant _TaskDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.task, widget.task)) _shown = widget.task;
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
    setState(() {
      _busy = true;
      _shown = _shown.copyWith(
        zoneId: zoneId,
        clearZone: updateZone && zoneId == null,
        dueAt: dueAt == null ? null : taskDueOn(dueAt),
        clearDue: updateDue && dueAt == null,
        assigneeId: assigneeId,
        clearAssignee: updateAssignee && assigneeId == null,
      );
    });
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
        setState(() => _shown = widget.task);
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
    final currentAssignee = _shown.assigneeId;
    final assignee = members
        .where((m) => m.userId == currentAssignee)
        .firstOrNull;
    final fullEdit = widget.isAdmin && widget.canEdit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: LuminaSpacing.md,
      children: [
        TaskPlacementFields(
          zones: zones,
          zoneId: _shown.zoneId,
          dueAt: _shown.dueAt,
          readOnly: !widget.canEdit,
          busy: _busy,
          onZoneId: (v) => _save(zoneId: v, updateZone: true),
          onDueAt: (v) => _save(dueAt: v, updateDue: true),
        ),
        if (fullEdit && members.isNotEmpty)
          luminaDropdown<String?>(
            context,
            key: const Key('task-assignee'),
            label: t.tasksAssignee,
            value: assignee?.userId,
            options: [
              (null, t.tasksNoAssignee),
              for (final m in members)
                (m.userId, memberDisplayName(m, t.dashUnknownMember)),
            ],
            onChanged: _busy
                ? null
                : (v) => _save(assigneeId: v, updateAssignee: true),
          )
        else if (currentAssignee != null)
          ListTile(
            key: const Key('task-assignee-readonly'),
            contentPadding: EdgeInsets.zero,
            title: Text(t.tasksAssignee),
            subtitle: Text(
              assignee == null
                  ? t.dashUnknownMember
                  : memberDisplayName(assignee, t.dashUnknownMember),
            ),
          ),
        if (fullEdit)
          LayoutBuilder(
            builder: (context, constraints) {
              final field = TextField(
                key: const Key('task-points-input'),
                controller: _pointsCtrl,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: t.tasksPointsLabel,
                  errorText: _pointsError,
                ),
              );
              final save = FilledButton.tonal(
                key: const Key('task-points-save'),
                onPressed: _busy ? null : _savePoints,
                child: Text(t.tasksPointsSave),
              );
              // Lado a lado só quando a etiqueta do campo se lê inteira.
              final roomy =
                  constraints.maxWidth >=
                  MediaQuery.textScalerOf(context).scale(24) * 16;
              if (!roomy) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: LuminaSpacing.sm,
                  children: [field, save],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: LuminaSpacing.sm,
                children: [
                  Expanded(child: field),
                  Padding(padding: const EdgeInsets.only(top: 4), child: save),
                ],
              );
            },
          ),
      ],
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

  Future<void> _add() async {
    final task = widget.task;
    final container = ProviderScope.containerOf(context, listen: false);
    final created = await openDialog<bool>(
      context,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LuminaSplitRow(
          start: Semantics(
            header: true,
            child: Text(
              t.tasksSupplies,
              key: const Key('task-supplies-header'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          // Junto da lista e não a flutuar: um botão por cima do conteúdo
          // tapava «Cancelar tarefa» nos telemóveis estreitos.
          end: widget.canEdit
              ? FilledButton.tonalIcon(
                  key: const Key('supply-create'),
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: Text(t.tasksSupplyAdd),
                )
              : const SizedBox.shrink(),
        ),
        ...value.when(
          loading: () => const [LuminaLoading()],
          error: (e, _) => [
            LuminaInlineError(
              message: t.tasksSupplyLoadError,
              error: e,
              onRetry: () => ref.invalidate(p),
            ),
          ],
          data: (supplies) => [
            if (supplies.isEmpty)
              Padding(
                padding: const EdgeInsets.all(LuminaSpacing.md),
                child: Text(
                  t.tasksNoSupplies,
                  key: const Key('task-supplies-empty'),
                  textAlign: TextAlign.center,
                ),
              ),
            for (final supply in supplies)
              SwitchListTile(
                key: Key('supply-tile-${supply.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(supply.name),
                subtitle: Text(t.tasksSupplyMissing),
                value: supply.isMissing,
                onChanged: !widget.canEdit || _busy.contains(supply.id)
                    ? null
                    : (v) => _toggle(supply, v),
              ),
          ],
        ),
      ],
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
    if (_busy) return;
    final t = AppLocalizations.of(context);
    if (!validateForm(_form)) return;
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
      if (mounted) closeDialog(context, true);
    } catch (e) {
      if (mounted) {
        // Se afinal ficou guardado, já aparece quando se fechar o aviso.
        if (mayHaveBeenSaved(e)) {
          ref.invalidate(suppliesForTaskProvider(widget.task.id));
        }
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(
            t,
            e,
            fallback: t.tasksSupplyAddError,
            creating: true,
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaFormDialog(
      title: t.tasksSupplyAddTitle,
      icon: Icons.inventory_2_outlined,
      formKey: _form,
      busy: _busy,
      error: _error,
      submitKey: const Key('supply-create-submit'),
      submitLabel: t.create,
      onSubmit: _submit,
      children: [
        TextFormField(
          key: const Key('supply-name'),
          controller: _name,
          autofocus: true,
          decoration: InputDecoration(labelText: t.tasksSupplyName),
          validator: (v) =>
              isSupplyNameValid(v ?? '') ? null : t.tasksSupplyNameInvalid,
        ),
        SwitchListTile(
          key: const Key('supply-missing-new'),
          contentPadding: EdgeInsets.zero,
          title: Text(t.tasksSupplyMissing),
          value: _missing,
          onChanged: _busy ? null : (v) => setState(() => _missing = v),
        ),
      ],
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
      padding: const EdgeInsets.only(top: LuminaSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            task.isVerified ? t.tasksVerified : t.tasksPendingVerify,
            key: Key(task.isVerified ? 'task-verified' : 'task-pending'),
          ),
          if (!task.isVerified)
            Text(t.tasksVerifyHint, key: const Key('task-verify-hint')),
          if (verify)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: LuminaSpacing.sm),
              child: FilledButton(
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
            Padding(
              padding: const EdgeInsets.symmetric(vertical: LuminaSpacing.sm),
              child: OutlinedButton(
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
    final ok = await confirmAction(
      context,
      title: t.tasksCancelConfirmTitle,
      body: t.tasksCancelConfirmBody,
      confirmKey: const Key('task-cancel-confirm'),
      confirmLabel: t.tasksCancelConfirm,
    );
    if (!ok || !mounted || _busy) return;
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
      padding: const EdgeInsets.only(top: LuminaSpacing.sm),
      child: Wrap(
        spacing: LuminaSpacing.sm,
        runSpacing: LuminaSpacing.sm,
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
      padding: const EdgeInsets.only(top: LuminaSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.tasksCancelledNotice, key: const Key('task-cancelled-notice')),
          if (reopen)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: LuminaSpacing.sm),
              child: OutlinedButton(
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

    final rows = [
      (task.conceivedBy, 'conceived', t.tasksCpeConceived, conceivedText),
      (task.plannedBy, 'planned', t.tasksCpePlanned, plannedText),
      (task.executedBy, 'executed', t.tasksCpeExecuted, executedText),
    ];
    return _TaskCard(
      key: const Key('task-cpe-section'),
      title: t.tasksCpeTitle,
      child: Column(
        spacing: 12,
        children: [
          for (final (userId, key, label, text) in rows)
            Row(
              spacing: 12,
              children: [
                ExcludeSemantics(
                  child: userId != null
                      ? LuminaMemberAvatar(name: text, userId: userId, size: 36)
                      : fromLuma && key != 'executed'
                      ? const LuminaMascot(size: 36)
                      : const LuminaIconTile(
                          Icons.person_outline,
                          tone: LuminaBadgeTone.neutral,
                          size: 36,
                        ),
                ),
                Expanded(
                  child: Text('$label: $text', key: Key('task-cpe-$key')),
                ),
              ],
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
    final t = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: t.tasksDeleteConfirmTitle,
      body: widget.task.isVerified && widget.task.points > 0
          ? '${t.tasksDeleteConfirmBody}\n\n${t.tasksDeleteConfirmPointsStay}'
          : t.tasksDeleteConfirmBody,
      confirmKey: const Key('task-delete-confirm'),
      confirmLabel: t.tasksDeleteConfirm,
      destructive: true,
    );
    if (!ok || !mounted || _busy) return;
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
