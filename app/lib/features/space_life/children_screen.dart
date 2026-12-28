import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/children_repository.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/child_profile.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_item_menu.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../avatars/avatars_screen.dart' show AvatarFrame;
import 'name_dialog.dart';
import 'space_page.dart';

/// Perfis de crianças sem conta. Quem os cria e trata deles são os admins.
class ChildrenScreen extends StatelessWidget {
  const ChildrenScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SpacePage(
      title: t.childrenTitle,
      onRefresh: (ref, spaceId) =>
          ref.invalidate(childrenForSpaceProvider(spaceId)),
      builder: (context, ref, spaceId) => AdminOnly(
        spaceId: spaceId,
        child: _ChildrenList(spaceId: spaceId),
      ),
    );
  }
}

class _ChildrenList extends ConsumerWidget {
  const _ChildrenList({required this.spaceId});

  final String spaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    void refresh() => container.invalidate(childrenForSpaceProvider(spaceId));
    void add() => openDialog<bool>(
      context,
      builder: (_) => NameDialog(
        title: t.childAdd,
        icon: Icons.child_care_outlined,
        label: t.childName,
        helper: t.childNameHint,
        maxLength: kMaxProfileNameLength,
        invalid: t.avatarsAnimalNameLength,
        onSave: (name) =>
            container.read(childrenRepositoryProvider).add(spaceId, name),
        refresh: refresh,
      ),
    );
    return SpaceAsync(
      value: ref.watch(childrenForSpaceProvider(spaceId)),
      errorMessage: t.childrenLoadError,
      onRetry: refresh,
      builder: (children) => LuminaPageList(
        children: [
          if (children.isEmpty)
            LuminaEmptyState(
              key: const Key('children-empty'),
              icon: Icons.child_care_outlined,
              title: t.childrenEmpty,
              subtitle: t.childrenHint,
              actionLabel: t.childAdd,
              actionKey: const Key('child-add'),
              onAction: add,
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(t.childrenHint),
            ),
            LuminaCardGrid(
              children: [
                for (final child in children)
                  _ChildCard(
                    key: Key('child-${child.id}'),
                    child: child,
                    refresh: refresh,
                  ),
              ],
            ),
            const SizedBox(height: LuminaSpacing.md),
            if (children.length >= kMaxChildProfiles)
              Text(t.childrenFull)
            else
              LuminaCardAction(
                child: OutlinedButton.icon(
                  key: const Key('child-add'),
                  onPressed: add,
                  icon: const Icon(Icons.add),
                  label: Text(t.childAdd),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ChildCard extends ConsumerStatefulWidget {
  const _ChildCard({super.key, required this.child, required this.refresh});

  final ChildProfile child;
  final VoidCallback refresh;

  @override
  ConsumerState<_ChildCard> createState() => _ChildCardState();
}

class _ChildCardState extends ConsumerState<_ChildCard> {
  bool _busy = false;

  ChildProfile get _child => widget.child;

  Future<void> _run(
    Future<void> Function(ChildrenRepository repository) action, {
    String? done,
  }) async {
    if (_busy) return;
    final repository = ref.read(childrenRepositoryProvider);
    setState(() => _busy = true);
    await runSpaceAction(
      context,
      action: () => action(repository),
      refresh: widget.refresh,
      fallback: AppLocalizations.of(context).avatarsSaveError,
      done: done,
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _rename() {
    final t = AppLocalizations.of(context);
    final repository = ref.read(childrenRepositoryProvider);
    return openDialog<bool>(
      context,
      builder: (_) => NameDialog(
        title: t.avatarsRenameAnimal,
        icon: Icons.child_care_outlined,
        label: t.childName,
        helper: t.childNameHint,
        initial: _child.name,
        maxLength: kMaxProfileNameLength,
        invalid: t.avatarsAnimalNameLength,
        onSave: (name) => repository.rename(_child.id, name),
        refresh: widget.refresh,
      ),
    );
  }

  Future<void> _addTask() {
    final t = AppLocalizations.of(context);
    final repository = ref.read(childrenRepositoryProvider);
    return openDialog<bool>(
      context,
      builder: (_) => NameDialog(
        title: t.childTaskAddFor(_child.name),
        icon: Icons.task_alt_rounded,
        label: t.childTaskTitle,
        maxLength: kMaxChildTaskLength,
        invalid: t.childTaskTitleLength,
        onSave: (title) => repository.addTask(_child.id, title),
        refresh: widget.refresh,
      ),
    );
  }

  Future<void> _delete() async {
    final t = AppLocalizations.of(context);
    final confirmed = await confirmAction(
      context,
      title: t.childDeleteTitle(_child.name),
      body: t.childDeleteBody,
      confirmLabel: t.childDelete,
      confirmKey: const Key('child-delete-confirm'),
      cancelKey: const Key('child-delete-cancel'),
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _run((r) => r.remove(_child.id), done: t.childDeleted);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final id = _child.id;
    return LuminaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: LuminaSpacing.sm,
        children: [
          Row(
            spacing: 12,
            children: [
              AvatarFrame(recipe: _child.look, size: 72),
              Expanded(
                child: LuminaFitText(
                  _child.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              LuminaItemMenu(
                key: Key('child-menu-$id'),
                itemName: _child.name,
                enabled: !_busy,
                actions: [
                  LuminaMenuAction(
                    key: Key('child-edit-$id'),
                    label: t.avatarsEditAnimal,
                    icon: Icons.brush_outlined,
                    onSelected: () =>
                        context.push(AppRoutes.spaceChildAvatar(id)),
                  ),
                  LuminaMenuAction(
                    key: Key('child-rename-$id'),
                    label: t.avatarsRenameAnimal,
                    icon: Icons.edit_outlined,
                    onSelected: _rename,
                  ),
                  LuminaMenuAction(
                    key: Key('child-delete-$id'),
                    label: t.childDelete,
                    icon: Icons.delete_outline,
                    destructive: true,
                    onSelected: _delete,
                  ),
                ],
              ),
            ],
          ),
          if (_child.tasks.isEmpty) Text(t.childTasksEmpty),
          for (final task in _child.tasks) _task(t, task),
          LuminaCardAction(
            child: OutlinedButton.icon(
              key: Key('child-task-add-$id'),
              onPressed: _busy ? null : _addTask,
              icon: const Icon(Icons.add_task_rounded),
              label: Text(
                t.childTaskAdd,
                semanticsLabel: t.childTaskAddFor(_child.name),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _task(AppLocalizations t, ChildTask task) {
    final id = task.id;
    void to(ChildTaskStatus status) => _run((r) => r.setTaskStatus(id, status));
    final (icon, tone) = switch (task.status) {
      ChildTaskStatus.todo => (
        Icons.radio_button_unchecked_rounded,
        LuminaBadgeTone.neutral,
      ),
      ChildTaskStatus.done => (
        Icons.hourglass_bottom_rounded,
        LuminaBadgeTone.warning,
      ),
      ChildTaskStatus.confirmed => (
        Icons.check_circle_outline_rounded,
        LuminaBadgeTone.success,
      ),
    };
    return Column(
      key: Key('child-task-$id'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(task.title),
                  LuminaStatusBadge(
                    label: t.childTaskStatus(task.status.name),
                    icon: icon,
                    tone: tone,
                    compact: true,
                  ),
                ],
              ),
            ),
            LuminaItemMenu(
              key: Key('child-task-menu-$id'),
              itemName: task.title,
              enabled: !_busy,
              actions: [
                if (task.status != ChildTaskStatus.todo)
                  LuminaMenuAction(
                    key: Key('child-task-reopen-$id'),
                    label: t.childTaskReopen,
                    icon: Icons.undo_rounded,
                    onSelected: () => to(ChildTaskStatus.todo),
                  ),
                LuminaMenuAction(
                  key: Key('child-task-delete-$id'),
                  label: t.childTaskDelete,
                  icon: Icons.delete_outline,
                  destructive: true,
                  onSelected: () =>
                      _run((r) => r.removeTask(id), done: t.childTaskDeleted),
                ),
              ],
            ),
          ],
        ),
        // Da criança para o adulto: primeiro fica feita, só depois confirmada.
        if (task.status != ChildTaskStatus.confirmed)
          TextButton(
            key: Key('child-task-next-$id'),
            onPressed: _busy
                ? null
                : () => to(
                    task.status == ChildTaskStatus.todo
                        ? ChildTaskStatus.done
                        : ChildTaskStatus.confirmed,
                  ),
            child: Text(
              task.status == ChildTaskStatus.todo
                  ? t.childTaskDone
                  : t.childTaskConfirm,
            ),
          ),
      ],
    );
  }
}
