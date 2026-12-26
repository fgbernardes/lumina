import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../core/theme/theme_mode_provider.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/providers.dart';
import '../../shared/widgets/lumina_back_button.dart';

/// Ecrã «A minha conta»: email (leitura), nome editável (1..60),
/// terminar sessão e eliminar a conta (R-25).
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _initialized = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await container
          .read(accountRepositoryProvider)
          .updateDisplayName(_name.text.trim());
      container.invalidate(myDisplayNameProvider);
      final spaceId = container.read(currentSpaceProvider);
      if (spaceId != null) {
        container.invalidate(spaceMembersForSpaceProvider(spaceId));
        container.invalidate(spaceDashboardProvider(spaceId));
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.accountSaved)));
      }
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              _error = friendlyErrorMessage(t, e, fallback: t.accountSaveError),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    final t = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await signOutAndClear(ref);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(t, e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAccount() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    // O aviso final aparece já no ecrã de entrada, para onde o router leva
    // quem fica sem sessão.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final deleted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _DeleteAccountDialog(),
      );
      if (deleted != true || !mounted) return;
      await signOutAndClear(ref);
      messenger.showSnackBar(SnackBar(content: Text(t.accountDeleted)));
    } catch (_) {
      // Os erros a eliminar ficam no diálogo: aqui só falhou o fim da sessão.
      messenger.showSnackBar(
        SnackBar(content: Text(t.accountDeletedSignOutError)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final email = ref.watch(authRepositoryProvider).userEmail ?? '';
    final profile = ref.watch(myDisplayNameProvider);
    return Scaffold(
      appBar: AppBar(
        leading: const LuminaBackButton(),
        title: Text(t.navAccount),
      ),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(LuminaSpacing.lg),
          child: LuminaEmptyState(
            title: friendlyErrorMessage(t, e, fallback: t.accountLoadError),
            actionLabel: t.retry,
            onAction: () => ref.invalidate(myDisplayNameProvider),
          ),
        ),
        data: (displayName) {
          if (!_initialized) {
            _name.text = displayName;
            _initialized = true;
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              LuminaCard(
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (email.isNotEmpty) ...[
                        Text(
                          t.accountEmail,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        const SizedBox(height: 4),
                        SelectionArea(
                          child: Text(
                            email,
                            key: const Key('account-email'),
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        key: const Key('account-name'),
                        controller: _name,
                        maxLength: kMaxDisplayNameLength,
                        decoration: InputDecoration(
                          labelText: t.accountName,
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                        ),
                        validator: (v) {
                          final len = (v ?? '').trim().length;
                          if (len < 1 || len > kMaxDisplayNameLength) {
                            return t.accountNameLength;
                          }
                          return null;
                        },
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      FilledButton(
                        key: const Key('account-save'),
                        onPressed: _busy ? null : _save,
                        child: Text(t.accountSave),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const Key('account-privacy'),
                onPressed: _busy
                    ? null
                    : () => GoRouter.maybeOf(context)?.push(AppRoutes.privacy),
                icon: const Icon(Icons.policy_outlined),
                label: Text(t.accountPrivacy),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('account-sign-out'),
                onPressed: _busy ? null : _signOut,
                icon: const Icon(Icons.logout),
                label: Text(t.accountSignOut),
              ),
              const SizedBox(height: 16),
              const _AppearanceCard(),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                key: const Key('account-delete'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                  side: BorderSide(color: Theme.of(context).colorScheme.error),
                ),
                onPressed: _busy ? null : _deleteAccount,
                icon: const Icon(Icons.delete_forever_outlined),
                label: Text(t.accountDelete),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Confirmação de eliminar a conta. Fecha com `true` só depois de a base de
/// dados a eliminar; os erros ficam à vista aqui, para se poder tentar de novo.
class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _delete() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(accountRepositoryProvider).deleteAccount();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = accountDeleteErrorMessage(t, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        icon: Icon(Icons.warning_amber_rounded, color: scheme.error),
        title: Text(t.accountDeleteTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t.accountDeleteIrreversible,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(t.accountDeleteRemoved),
            const SizedBox(height: 12),
            Text(t.accountDeleteKept),
            const SizedBox(height: 12),
            Text(t.accountDeleteSpaces),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  key: const Key('account-delete-error'),
                  style: TextStyle(color: scheme.error),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            key: const Key('account-delete-cancel'),
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('account-delete-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: _busy ? null : _delete,
            child: _busy
                ? SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: t.accountDeleteBusy,
                    ),
                  )
                : Text(t.accountDeleteConfirm),
          ),
        ],
      ),
    );
  }
}

/// Cartão «Aparência»: claro, escuro ou predefinição do sistema.
class _AppearanceCard extends ConsumerWidget {
  const _AppearanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final mode = ref.watch(themeModeProvider);
    final notifier = ref.read(themeModeProvider.notifier);
    final options = [
      (
        mode: ThemeMode.light,
        key: const Key('account-theme-light'),
        label: t.themeLight,
        icon: Icons.light_mode_outlined,
        activeIcon: Icons.light_mode,
      ),
      (
        mode: ThemeMode.dark,
        key: const Key('account-theme-dark'),
        label: t.themeDark,
        icon: Icons.dark_mode_outlined,
        activeIcon: Icons.dark_mode,
      ),
      (
        mode: ThemeMode.system,
        key: const Key('account-theme-system'),
        label: t.themeSystem,
        icon: Icons.brightness_auto_outlined,
        activeIcon: Icons.brightness_auto,
      ),
    ];
    return LuminaCard(
      key: const Key('account-appearance'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              t.themeAppearance,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 8),
          for (final option in options)
            _AppearanceOption(
              optionKey: option.key,
              label: option.label,
              icon: mode == option.mode ? option.activeIcon : option.icon,
              selected: mode == option.mode,
              onTap: () => notifier.setMode(option.mode),
            ),
        ],
      ),
    );
  }
}

class _AppearanceOption extends StatelessWidget {
  const _AppearanceOption({
    required this.optionKey,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final Key optionKey;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: selected ? scheme.primaryContainer : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LuminaRadius.sm),
            side: selected
                ? BorderSide(color: scheme.primary, width: 2)
                : BorderSide(
                    color: isDark
                        ? LuminaTokens.escuroBordaSuave
                        : LuminaTokens.bordaSuave,
                  ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: optionKey,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: LuminaTokens.touchMin,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(icon, color: fg),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: fg,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                    // Visto além da cor, para o estado ativo não depender só da cor.
                    if (selected) Icon(Icons.check_rounded, color: fg),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
