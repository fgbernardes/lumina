import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/network/deadline.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_palette.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../../shared/widgets/lumina_item_menu.dart';
import '../../shared/widgets/lumina_page_list.dart';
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

class SpacesScreen extends ConsumerStatefulWidget {
  const SpacesScreen({super.key});

  @override
  ConsumerState<SpacesScreen> createState() => _SpacesScreenState();
}

class _SpacesScreenState extends ConsumerState<SpacesScreen> {
  bool _signingOut = false;

  void _select(String id) {
    ref.read(currentSpaceProvider.notifier).select(id);
    GoRouter.maybeOf(context)?.go(AppRoutes.dashboard);
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    final t = AppLocalizations.of(context);
    try {
      await signOutAndClear(ref);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(t, e))));
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _refresh() async {
    try {
      ref.invalidate(mySpacesProvider);
      // Este provider volta a tentar sozinho, e a espera ficava sem fim.
      await ref.read(mySpacesProvider.future).timeout(networkDeadline);
    } catch (e) {
      if (!mounted) return;
      final t = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(t, e, fallback: t.spacesLoadError),
          ),
        ),
      );
    }
  }

  Future<void> _accept() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final id = await openDialog<String>(
      context,
      barrierDismissible: false,
      builder: (_) => const _AcceptInviteDialog(),
    );
    if (id == null) return;
    container.invalidate(mySpacesProvider);
    container.read(currentSpaceProvider.notifier).select(id);
    if (!mounted) return;
    GoRouter.maybeOf(context)?.go(AppRoutes.dashboard);
  }

  Future<void> _create() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final id = await openDialog<String>(
      context,
      barrierDismissible: false,
      builder: (_) => const CreateSpaceDialog(),
    );
    if (id == null) return;
    container.invalidate(mySpacesProvider);
    container.read(currentSpaceProvider.notifier).select(id);
    if (!mounted) return;
    GoRouter.maybeOf(context)?.go(AppRoutes.dashboard);
  }

  Future<void> _rename(SpaceSummary space) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await openDialog<bool>(
      context,
      barrierDismissible: false,
      builder: (_) => _RenameSpaceDialog(space: space),
    );
    if (ok != true) return;
    container.invalidate(mySpacesProvider);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.spaceRenamed)));
    }
  }

  Future<void> _delete(SpaceSummary space, String? current) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    final ok = await openDialog<bool>(
      context,
      barrierDismissible: false,
      builder: (_) => _DeleteSpaceDialog(space: space),
    );
    if (ok != true) return;
    if (current == space.id) {
      await container.read(currentSpaceProvider.notifier).select(null);
    }
    container.invalidate(mySpacesProvider);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.spaceDeleted)));
    }
  }

  Widget _redeem(AppLocalizations t) => TextButton.icon(
    key: const Key('space-redeem'),
    onPressed: () => GoRouter.maybeOf(context)?.push(AppRoutes.redeemCode),
    icon: const Icon(Icons.workspace_premium_outlined),
    label: Text(t.redeemTitle),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final spaces = ref.watch(mySpacesProvider);
    final current = ref.watch(currentSpaceProvider);
    return Scaffold(
      appBar: AppBar(
        title: LuminaFitText(t.navSpaces, oneLine: true),
        actions: [
          IconButton(
            key: const Key('space-sign-out'),
            tooltip: t.signOut,
            icon: const Icon(Icons.logout),
            onPressed: _signingOut ? null : _signOut,
          ),
        ],
      ),
      // Só com espaços na lista: o ecrã vazio já traz este botão e o flutuante
      // tapava-lhe os outros.
      floatingActionButton: spaces.value?.isNotEmpty ?? false
          ? FloatingActionButton.extended(
              key: const Key('space-create'),
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: Text(t.spaceCreate),
            )
          : null,
      body: spaces.when(
        loading: () => const LuminaLoading(),
        error: (e, _) => LuminaLoadError(
          message: t.spacesLoadError,
          error: e,
          onRetry: () => ref.invalidate(mySpacesProvider),
        ),
        data: (list) => list.isEmpty
            ? LuminaPageList(
                top: LuminaSpacing.lg,
                children: [
                  LuminaEmptyState(
                    showLogo: true,
                    title: t.spacesEmpty,
                    actionLabel: t.spaceCreate,
                    actionKey: const Key('space-create'),
                    onAction: _create,
                    secondaryActionLabel: t.spacesAcceptInvite,
                    secondaryActionKey: const Key('space-accept-invite'),
                    onSecondaryAction: _accept,
                  ),
                  Center(child: _redeem(t)),
                ],
              )
            : RefreshIndicator(
                onRefresh: _refresh,
                child: LuminaPageList(
                  physics: const AlwaysScrollableScrollPhysics(),
                  top: LuminaSpacing.sm,
                  // Folga para o botão flutuante não tapar o último espaço.
                  bottom: 96,
                  children: [
                    Wrap(
                      spacing: LuminaSpacing.sm,
                      runSpacing: LuminaSpacing.sm,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('space-accept-invite'),
                          onPressed: _accept,
                          icon: const Icon(Icons.mail_outline),
                          label: Text(t.spacesAcceptInvite),
                        ),
                        _redeem(t),
                      ],
                    ),
                    const SizedBox(height: LuminaSpacing.sm),
                    LuminaCardGrid(
                      children: [
                        for (final s in list)
                          _SpaceTile(
                            space: s,
                            selected: s.id == current,
                            onTap: () => _select(s.id),
                            onRename: s.isOwner ? () => _rename(s) : null,
                            onDelete: s.isOwner
                                ? () => _delete(s, current)
                                : null,
                          ),
                      ],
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
    final role = space.role == SpaceRole.admin ? t.roleAdmin : t.roleMember;
    final activeColor = theme.colorScheme.primary;
    final hasMenu = onRename != null || onDelete != null;
    return LuminaCard(
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.symmetric(vertical: LuminaSpacing.xs),
      borderColor: selected ? activeColor : null,
      child: ListTile(
        contentPadding: luminaTilePadding(hasMenu: hasMenu),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: selected
                ? context.palette.tint
                : context.palette.surfaceSoft,
            borderRadius: BorderRadius.circular(LuminaRadius.sm),
          ),
          child: Icon(
            spaceKindIcon(space.kind),
            color: selected ? activeColor : theme.colorScheme.onSurface,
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
        trailing: selected || hasMenu
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected)
                    Icon(
                      Icons.check_circle,
                      color: activeColor,
                      semanticLabel: t.spaceSelected,
                    ),
                  if (hasMenu)
                    LuminaItemMenu(
                      key: Key('space-actions-${space.id}'),
                      itemName: space.name,
                      actions: [
                        if (onRename != null)
                          LuminaMenuAction(
                            key: Key('space-rename-${space.id}'),
                            icon: Icons.edit_outlined,
                            label: t.spaceRename,
                            onSelected: onRename!,
                          ),
                        if (onDelete != null)
                          LuminaMenuAction(
                            key: Key('space-delete-${space.id}'),
                            icon: Icons.delete_outline,
                            label: t.spaceDelete,
                            destructive: true,
                            onSelected: onDelete!,
                          ),
                      ],
                    ),
                ],
              )
            : null,
        onTap: onTap,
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
    if (_busy) return;
    final t = AppLocalizations.of(context);
    if (!validateForm(_form)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await ref
          .read(mySpacesRepositoryProvider)
          .create(name: _name.text, kind: _kind);
      if (mounted) closeDialog(context, id);
    } catch (e) {
      if (mounted) {
        // Se afinal ficou guardado, já aparece quando se fechar o aviso.
        if (mayHaveBeenSaved(e)) {
          ref.invalidate(mySpacesProvider);
        }
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(
            t,
            e,
            fallback: t.spaceCreateError,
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
      title: t.spaceCreateTitle,
      icon: Icons.add_home_outlined,
      formKey: _form,
      busy: _busy,
      error: _error,
      submitKey: const Key('space-create-submit'),
      submitLabel: t.create,
      onSubmit: _submit,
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
        luminaDropdown<SpaceKind>(
          context,
          key: const Key('space-kind'),
          label: t.spaceKind,
          value: _kind,
          options: [
            for (final k in SpaceKind.values) (k, spaceKindLabel(t, k)),
          ],
          onChanged: _busy ? null : (k) => setState(() => _kind = k!),
        ),
      ],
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
    if (_busy) return;
    final t = AppLocalizations.of(context);
    setState(() => _error = null);
    if (!validateForm(_form)) return;
    setState(() => _busy = true);
    try {
      final id = await ref
          .read(spaceInvitesRepositoryProvider)
          .accept(normalizeInviteToken(_token.text));
      if (mounted) closeDialog(context, id);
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
    return LuminaFormDialog(
      title: t.spacesAcceptInviteTitle,
      icon: Icons.mail_outline,
      formKey: _form,
      busy: _busy,
      error: _error,
      errorKey: const Key('space-accept-error'),
      submitKey: const Key('space-accept-submit'),
      submitLabel: t.spacesAcceptInviteTitle,
      onSubmit: _submit,
      children: [
        TextFormField(
          key: const Key('space-accept-token'),
          controller: _token,
          autofocus: true,
          decoration: InputDecoration(labelText: t.spacesAcceptInviteToken),
          validator: (v) =>
              isInviteTokenValid(v ?? '') ? null : t.spacesAcceptInviteInvalid,
        ),
      ],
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
    if (_busy) return;
    final t = AppLocalizations.of(context);
    if (!validateForm(_form)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(mySpacesRepositoryProvider)
          .rename(spaceId: widget.space.id, name: _name.text.trim());
      if (mounted) closeDialog(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(t, e, fallback: t.spaceRenameError);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaFormDialog(
      title: t.spaceRenameTitle,
      icon: Icons.edit_outlined,
      formKey: _form,
      busy: _busy,
      error: _error,
      submitKey: const Key('space-rename-save'),
      submitLabel: t.spaceRename,
      onSubmit: _save,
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
      ],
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
    if (_busy) return;
    final t = AppLocalizations.of(context);
    if (!validateForm(_form)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(mySpacesRepositoryProvider)
          .delete(spaceId: widget.space.id);
      if (mounted) closeDialog(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(t, e, fallback: t.spaceDeleteError);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaFormDialog(
      title: t.spaceDeleteTitle,
      icon: Icons.warning_amber_rounded,
      formKey: _form,
      busy: _busy,
      error: _error,
      submitKey: const Key('space-delete-confirm'),
      submitLabel: t.spaceDelete,
      destructive: true,
      onSubmit: _delete,
      children: [
        Text(t.spaceDeleteBody(widget.space.name)),
        TextFormField(
          key: const Key('space-delete-confirm-field'),
          controller: _confirm,
          decoration: InputDecoration(labelText: t.spaceDeleteConfirmField),
          validator: (v) => (v ?? '').trim() == widget.space.name
              ? null
              : t.spaceDeleteConfirmMismatch,
        ),
      ],
    );
  }
}
