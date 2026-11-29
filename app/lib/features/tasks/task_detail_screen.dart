import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/tasks_repository.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/task.dart';
import '../../domain/models/task_supply.dart';

/// Materiais de uma tarefa: acrescentar e marcar «em falta» (vai para compras).
class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({super.key, required this.task});
  final Task task;

  bool get _canEdit =>
      task.status == TaskStatus.todo || task.status == TaskStatus.inProgress;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _CreateSupplyDialog(task: task),
    );
    if (created == true) {
      ref.invalidate(suppliesForTaskProvider(task.id));
      ref.invalidate(shoppingForSpaceProvider(task.spaceId));
      ref.invalidate(myDashboardProvider(task.spaceId));
      ref.invalidate(spaceDashboardProvider(task.spaceId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(task.title)),
      floatingActionButton: _canEdit
          ? FloatingActionButton.extended(
              key: const Key('supply-create'),
              onPressed: () => _add(context, ref),
              icon: const Icon(Icons.add),
              label: Text(t.tasksSupplyAdd),
            )
          : null,
      body: _SupplyList(task: task, canEdit: _canEdit),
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
    if (!_busy.add(supply.id)) return;
    setState(() {});
    final t = AppLocalizations.of(context);
    try {
      await ref
          .read(tasksRepositoryProvider)
          .setSupplyMissing(supply.id, isMissing: value);
      ref.invalidate(suppliesForTaskProvider(widget.task.id));
      ref.invalidate(shoppingForSpaceProvider(widget.task.spaceId));
      ref.invalidate(myDashboardProvider(widget.task.spaceId));
      ref.invalidate(spaceDashboardProvider(widget.task.spaceId));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.tasksSupplyUpdateError)));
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
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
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
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = t.tasksSupplyAddError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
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
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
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
    );
  }
}
