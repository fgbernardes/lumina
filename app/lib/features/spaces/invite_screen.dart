import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/space_invites_repository.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import '../../shared/widgets/lumina_page_list.dart';

/// Aceita um convite a partir do deep link `/invite/<código>`.
/// Sem sessão, pede para entrar e regressa aqui a seguir.
class InviteScreen extends ConsumerStatefulWidget {
  const InviteScreen({super.key, required this.token});
  final String token;

  @override
  ConsumerState<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends ConsumerState<InviteScreen> {
  bool _busy = false;
  String? _error;

  String get _token => widget.token.trim();

  Future<void> _accept() async {
    if (_busy) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    if (!isInviteTokenValid(_token)) {
      setState(() => _error = t.spacesAcceptInviteInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await container
          .read(spaceInvitesRepositoryProvider)
          .accept(_token);
      container.invalidate(mySpacesProvider);
      await container.read(currentSpaceProvider.notifier).select(id);
      if (!mounted) return;
      GoRouter.of(context).go(AppRoutes.dashboard);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = inviteErrorMessage(t, e);
        });
      }
    }
  }

  void _goAuth() {
    final from = '${AppRoutes.invite}/${Uri.encodeComponent(_token)}';
    GoRouter.of(context)
        .go('${AppRoutes.auth}?from=${Uri.encodeComponent(from)}');
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final loggedIn = ref.watch(currentUserIdProvider) != null;
    final spaceName = loggedIn && isInviteTokenValid(_token)
        ? ref.watch(inviteSpaceNameProvider(_token)).value
        : null;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: LuminaFitText(t.inviteTitle, oneLine: true)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: LuminaPageList(
            top: LuminaSpacing.lg,
            children: [
              LuminaCard(
                padding: const EdgeInsets.all(LuminaSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: LuminaSpacing.md,
                  children: [
                    const Center(child: LumaWelcomeIllustration(height: 104)),
                    // Sem o nome (convite que já não serve ou servidor por
                    // atualizar) fica só o texto neutro.
                    if (spaceName != null && spaceName.isNotEmpty)
                      Semantics(
                        header: true,
                        child: Text(
                          t.inviteSpace(spaceName),
                          key: const Key('invite-space-name'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                    Text(
                      loggedIn ? t.inviteReady : t.inviteNeedAuth,
                      key: const Key('invite-message'),
                      textAlign: TextAlign.center,
                    ),
                    if (_error != null)
                      LuminaErrorText(
                        _error!,
                        key: const Key('invite-error'),
                        textAlign: TextAlign.center,
                      ),
                    if (loggedIn)
                      FilledButton(
                        key: const Key('invite-accept'),
                        onPressed: _busy ? null : _accept,
                        child: LuminaBusyLabel(
                          busy: _busy,
                          child: Text(t.inviteAccept),
                        ),
                      )
                    else
                      FilledButton(
                        key: const Key('invite-login'),
                        onPressed: _goAuth,
                        child: Text(t.inviteEnter),
                      ),
                    if (loggedIn && _error != null)
                      OutlinedButton(
                        key: const Key('invite-go-spaces'),
                        onPressed: () =>
                            GoRouter.maybeOf(context)?.go(AppRoutes.spaces),
                        child: Text(t.inviteGoSpaces),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
