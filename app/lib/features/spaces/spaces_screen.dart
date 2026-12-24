import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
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

  Future<void> _accept(BuildContext context, WidgetRef ref) async {
    final id = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AcceptInviteDialog(),
    );
    if (id == null || !context.mounted) return;
    ref.invalidate(mySpacesProvider);
    ref.read(currentSpaceProvider.notifier).select(id);
    GoRouter.maybeOf(context)?.go(AppRoutes.dashboard);
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final id = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const CreateSpaceDialog(),
    );
    if (id == null || !context.mounted) return;
    ref.invalidate(mySpacesProvider);
    ref.read(currentSpaceProvider.notifier).select(id);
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
            onPressed: () => signOutAndClear(ref),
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
  });
  final SpaceSummary space;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final role = space.role == SpaceRole.admin ? t.roleAdmin : t.roleMember;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: LuminaCard(
        padding: EdgeInsets.zero,
        borderColor: selected ? LuminaTokens.turquesa : null,
        child: ListTile(
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: selected
                  ? LuminaTokens.mentaSuave
                  : LuminaTokens.superficieSuave,
              borderRadius: BorderRadius.circular(LuminaRadius.sm),
            ),
            child: Icon(
              Icons.home_work_outlined,
              color: selected ? LuminaTokens.verdeProfundo : LuminaTokens.noite,
            ),
          ),
          title: Text(space.name),
          subtitle: Text('${spaceKindLabel(t, space.kind)} · $role'),
          selected: selected,
          trailing: selected
              ? Icon(
                  Icons.check_circle,
                  color: LuminaTokens.verdeProfundo,
                  semanticLabel: t.spaceSelected,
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
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = t.spaceCreateError;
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
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = t.spacesAcceptInviteError;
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
