import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/space_invites_repository.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/space.dart';

String spaceKindLabel(AppLocalizations t, SpaceKind k) => switch (k) {
  SpaceKind.house => t.kindHouse,
  SpaceKind.garage => t.kindGarage,
  SpaceKind.warehouse => t.kindWarehouse,
  SpaceKind.storage => t.kindStorage,
  SpaceKind.sharedOffice => t.kindSharedOffice,
  SpaceKind.other => t.kindOther,
};

class SpacesScreen extends ConsumerWidget {
  const SpacesScreen({super.key});

  void _select(BuildContext context, WidgetRef ref, String id) {
    ref.read(currentSpaceProvider.notifier).select(id);
    GoRouter.maybeOf(context)?.go(AppRoutes.dashboard);
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context);
    try {
      await signOutAndClear(ref);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(t, e))));
    }
  }

  Future<void> _accept(BuildContext context, WidgetRef ref) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final id = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AcceptInviteDialog(),
    );
    if (id == null) return;
    container.invalidate(mySpacesProvider);
    container.read(currentSpaceProvider.notifier).select(id);
    if (!context.mounted) return;
    GoRouter.maybeOf(context)?.go(AppRoutes.dashboard);
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final id = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const CreateSpaceDialog(),
    );
    if (id == null) return;
    container.invalidate(mySpacesProvider);
    container.read(currentSpaceProvider.notifier).select(id);
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    SpaceSummary space,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RenameSpaceDialog(space: space),
    );
    if (ok != true) return;
    container.invalidate(mySpacesProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.spaceRenamed)));
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    SpaceSummary space,
    String? current,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteSpaceDialog(space: space),
    );
    if (ok != true) return;
    if (current == space.id) {
      await container.read(currentSpaceProvider.notifier).select(null);
    }
    container.invalidate(mySpacesProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.spaceDeleted)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final spaces = ref.watch(mySpacesProvider);
    final current = ref.watch(currentSpaceProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.navSpaces),
        actions: [
          IconButton(
            key: const Key('space-accept-invite'),
            tooltip: t.spacesAcceptInvite,
            icon: const Icon(Icons.mail_outline),
            onPressed: () => _accept(context, ref),
          ),
          IconButton(
            tooltip: t.signOut,
            icon: const Icon(Icons.logout),
            onPressed: () => _signOut(context, ref),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('space-create'),
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add),
        label: Text(t.spaceCreate),
      ),
      body: spaces.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.spacesLoadError),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => ref.invalidate(mySpacesProvider),
                child: Text(t.retry),
              ),
            ],
          ),
        ),
        data: (list) => list.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(LuminaSpacing.lg),
                child: LuminaEmptyState(
                  showLogo: true,
                  title: t.spacesEmpty,
                  actionLabel: t.spaceCreate,
                  onAction: () => _create(context, ref),
                  secondaryActionLabel: t.spacesAcceptInvite,
                  onSecondaryAction: () => _accept(context, ref),
                ),
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(mySpacesProvider.future),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(0, 8, 0, 112),
                  children: [
                    for (final s in list)
                      _SpaceTile(
                        space: s,
                        selected: s.id == current,
                        onTap: () => _select(context, ref, s.id),
                        onRename: s.isOwner
                            ? () => _rename(context, ref, s)
                            : null,
                        onDelete: s.isOwner
                            ? () => _delete(context, ref, s, current)
                            : null,
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _SpaceTile extends StatelessWidget {
  const _SpaceTile({
    required this.space,
    required this.selected,
    required this.onTap,
    this.onRename,
    this.onDelete,
  });
  final SpaceSummary space;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final role = space.role == SpaceRole.admin ? t.roleAdmin : t.roleMember;
    final activeColor = isDark
        ? LuminaTokens.turquesa
        : LuminaTokens.verdeProfundo;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: LuminaCard(
        padding: EdgeInsets.zero,
        borderColor: selected ? activeColor : null,
        child: ListTile(
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: selected
                  ? (isDark
                        ? LuminaTokens.escuroMentaSuave
                        : LuminaTokens.mentaSuave)
                  : (isDark
                        ? LuminaTokens.escuroSuperficieSuave
                        : LuminaTokens.superficieSuave),
              borderRadius: BorderRadius.circular(LuminaRadius.sm),
            ),
            child: Icon(
              spaceKindIcon(space.kind),
              color: selected
                  ? activeColor
                  : (isDark ? LuminaTokens.marfim : LuminaTokens.azulPetroleo),
            ),
          ),
          title: Text(
            space.name,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text('${spaceKindLabel(t, space.kind)} · $role'),
          selected: selected,
          trailing: (selected || onRename != null || onDelete != null)
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selected)
                      Icon(
                        Icons.check_circle,
                        color: activeColor,
                        semanticLabel: t.spaceSelected,
                      ),
                    if (onRename != null || onDelete != null)
                      PopupMenuButton<String>(
                        key: Key('space-actions-${space.id}'),
                        tooltip: t.spaceManageActions,
                        onSelected: (v) {
                          if (v == 'rename') onRename?.call();
                          if (v == 'delete') onDelete?.call();
                        },
                        itemBuilder: (_) => [
                          if (onRename != null)
                            PopupMenuItem(
                              key: Key('space-rename-${space.id}'),
                              value: 'rename',
                              child: Text(t.spaceRename),
                            ),
                          if (onDelete != null)
                            PopupMenuItem(
                              key: Key('space-delete-${space.id}'),
                              value: 'delete',
                              child: Text(t.spaceDelete),
                            ),
                        ],
                      ),
                  ],
                )
              : null,
          onTap: onTap,
        ),
      ),
    );
  }
}

/// Devolve o id do espaço criado (ou null se cancelar).
class CreateSpaceDialog extends ConsumerStatefulWidget {
  const CreateSpaceDialog({super.key});

  @override
  ConsumerState<CreateSpaceDialog> createState() => _CreateSpaceDialogState();
}

class _CreateSpaceDialogState extends ConsumerState<CreateSpaceDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  SpaceKind _kind = SpaceKind.house;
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
      final id = await ref
          .read(mySpacesRepositoryProvider)
          .create(name: _name.text, kind: _kind);
      if (mounted) Navigator.of(context).pop(id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(t, e, fallback: t.spaceCreateError);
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
        title: Text(t.spaceCreateTitle),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('space-name'),
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(labelText: t.spaceName),
                validator: (v) {
                  final n = (v ?? '').trim().length;
                  return (n < 1 || n > 80) ? t.spaceNameInvalid : null;
                },
              ),
              DropdownButtonFormField<SpaceKind>(
                initialValue: _kind,
                decoration: InputDecoration(labelText: t.spaceKind),
                items: [
                  for (final k in SpaceKind.values)
                    DropdownMenuItem(
                      value: k,
                      child: Text(spaceKindLabel(t, k)),
                    ),
                ],
                onChanged: _busy ? null : (k) => setState(() => _kind = k!),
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
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('space-create-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(t.create),
          ),
        ],
      ),
    );
  }
}

class _AcceptInviteDialog extends ConsumerStatefulWidget {
  const _AcceptInviteDialog();

  @override
  ConsumerState<_AcceptInviteDialog> createState() =>
      _AcceptInviteDialogState();
}

class _AcceptInviteDialogState extends ConsumerState<_AcceptInviteDialog> {
  final _form = GlobalKey<FormState>();
  final _token = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final t = AppLocalizations.of(context);
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final id = await ref
          .read(spaceInvitesRepositoryProvider)
          .accept(normalizeInviteToken(_token.text));
      if (mounted) Navigator.of(context).pop(id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = inviteErrorMessage(t, e);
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
        title: Text(t.spacesAcceptInviteTitle),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('space-accept-token'),
                controller: _token,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: t.spacesAcceptInviteToken,
                ),
                validator: (v) => isInviteTokenValid(v ?? '')
                    ? null
                    : t.spacesAcceptInviteInvalid,
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    key: const Key('space-accept-error'),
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
            key: const Key('space-accept-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(t.spacesAcceptInviteTitle),
          ),
        ],
      ),
    );
  }
}

class _RenameSpaceDialog extends ConsumerStatefulWidget {
  const _RenameSpaceDialog({required this.space});
  final SpaceSummary space;

  @override
  ConsumerState<_RenameSpaceDialog> createState() => _RenameSpaceDialogState();
}

class _RenameSpaceDialogState extends ConsumerState<_RenameSpaceDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.space.name,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(mySpacesRepositoryProvider)
          .rename(spaceId: widget.space.id, name: _name.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              _error = friendlyErrorMessage(t, e, fallback: t.spaceRenameError),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(t.spaceRenameTitle),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('space-rename-field'),
                controller: _name,
                maxLength: 80,
                decoration: InputDecoration(labelText: t.spaceName),
                validator: (v) {
                  final len = (v ?? '').trim().length;
                  if (len < 1 || len > 80) return t.spaceNameLength;
                  return null;
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('space-rename-save'),
            onPressed: _busy ? null : _save,
            child: Text(t.spaceRename),
          ),
        ],
      ),
    );
  }
}

class _DeleteSpaceDialog extends ConsumerStatefulWidget {
  const _DeleteSpaceDialog({required this.space});
  final SpaceSummary space;

  @override
  ConsumerState<_DeleteSpaceDialog> createState() => _DeleteSpaceDialogState();
}

class _DeleteSpaceDialogState extends ConsumerState<_DeleteSpaceDialog> {
  final _form = GlobalKey<FormState>();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final t = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(mySpacesRepositoryProvider)
          .delete(spaceId: widget.space.id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              _error = friendlyErrorMessage(t, e, fallback: t.spaceDeleteError),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(t.spaceDeleteTitle),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.spaceDeleteBody(widget.space.name)),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('space-delete-confirm-field'),
                controller: _confirm,
                decoration: InputDecoration(
                  labelText: t.spaceDeleteConfirmField,
                ),
                validator: (v) => (v ?? '').trim() == widget.space.name
                    ? null
                    : t.spaceDeleteConfirmMismatch,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('space-delete-confirm'),
            onPressed: _busy ? null : _delete,
            child: Text(t.spaceDelete),
          ),
        ],
      ),
    );
  }
}
