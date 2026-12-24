import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/providers.dart';

/// Ecrã «A minha conta»: email (leitura), nome editável (1..60) e terminar sessão (R-25).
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
    final t = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(accountRepositoryProvider)
          .updateDisplayName(_name.text.trim());
      ref.invalidate(myDisplayNameProvider);
      final spaceId = ref.read(currentSpaceProvider);
      if (spaceId != null) {
        ref.invalidate(spaceMembersForSpaceProvider(spaceId));
        ref.invalidate(spaceDashboardProvider(spaceId));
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
    setState(() => _busy = true);
    try {
      await signOutAndClear(ref);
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
      appBar: AppBar(title: Text(t.navAccount)),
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
                        SelectableText(
                          email,
                          key: const Key('account-email'),
                          style: Theme.of(context).textTheme.bodyLarge,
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
            ],
          );
        },
      ),
    );
  }
}
