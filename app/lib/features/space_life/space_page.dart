import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../shared/widgets/lumina_back_button.dart';
import '../../shared/widgets/lumina_page_list.dart';

/// Moldura dos ecrãs do espaço: título, voltar, atualizar e o que mostrar
/// quando ainda não se escolheu nenhum espaço.
class SpacePage extends ConsumerWidget {
  const SpacePage({
    super.key,
    required this.title,
    required this.builder,
    this.onRefresh,
  });

  final String title;
  final Widget Function(BuildContext context, WidgetRef ref, String spaceId)
  builder;
  final void Function(WidgetRef ref, String spaceId)? onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final spaceId = ref.watch(currentSpaceProvider);
    return Scaffold(
      appBar: AppBar(
        leading: const LuminaBackButton(),
        title: LuminaFitText(title, oneLine: true, maxLines: 2),
        actions: [
          if (spaceId != null && onRefresh != null)
            LuminaRefreshButton(
              key: const Key('space-page-refresh'),
              tooltip: t.actionRefresh,
              onPressed: () => onRefresh!(ref, spaceId),
            ),
        ],
      ),
      body: spaceId == null
          ? LuminaPageList(
              children: [
                LuminaEmptyState(
                  showLogo: true,
                  title: t.dashNoSpace,
                  actionLabel: t.dashChooseSpace,
                  onAction: () =>
                      GoRouter.maybeOf(context)?.go(AppRoutes.spaces),
                ),
              ],
            )
          : builder(context, ref, spaceId),
    );
  }
}

/// Mostra [value], a roda enquanto carrega, e o que falhou. Uma parte que o
/// servidor ainda não tem não é um erro: diz-se que ainda não está disponível.
class SpaceAsync<T> extends StatelessWidget {
  const SpaceAsync({
    super.key,
    required this.value,
    required this.errorMessage,
    required this.onRetry,
    required this.builder,
  });

  final AsyncValue<T> value;
  final String errorMessage;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => value.when(
    skipLoadingOnReload: true,
    loading: () => const LuminaLoading(),
    error: (e, _) => LuminaPageList(
      children: [
        if (isFeatureMissing(e))
          const FeatureMissing()
        else
          LuminaLoadError(message: errorMessage, error: e, onRetry: onRetry),
      ],
    ),
    data: builder,
  );
}

/// O mesmo que [SpaceAsync] para uma parte de um ecrã que já se desloca.
class SpaceSectionAsync<T> extends StatelessWidget {
  const SpaceSectionAsync({
    super.key,
    required this.value,
    required this.errorMessage,
    required this.onRetry,
    required this.builder,
  });

  final AsyncValue<T> value;
  final String errorMessage;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => value.when(
    skipLoadingOnReload: true,
    loading: () => const LuminaLoading(),
    error: (e, _) => isFeatureMissing(e)
        ? const FeatureMissing()
        : LuminaLoadError(message: errorMessage, error: e, onRetry: onRetry),
    data: builder,
  );
}

/// O servidor ainda não tem esta parte.
class FeatureMissing extends StatelessWidget {
  const FeatureMissing({super.key = const Key('feature-missing')});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return LuminaEmptyState(
      icon: Icons.upcoming_outlined,
      title: t.featureMissingTitle,
      subtitle: t.featureMissingBody,
    );
  }
}

/// Só para admins. Espera por saber quem é a pessoa antes de decidir. A base de
/// dados recusa na mesma quem não o for.
class AdminOnly extends ConsumerWidget {
  const AdminOnly({super.key, required this.spaceId, required this.child});

  final String spaceId;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return SpaceAsync(
      value: ref.watch(spaceMembersForSpaceProvider(spaceId)),
      errorMessage: t.membersLoadError,
      onRetry: () => ref.invalidate(spaceMembersForSpaceProvider(spaceId)),
      builder: (_) => ref.watch(isSpaceAdminProvider(spaceId))
          ? child
          : LuminaPageList(
              children: [
                LuminaEmptyState(
                  key: const Key('admin-only'),
                  icon: Icons.lock_outline_rounded,
                  title: t.adminOnly,
                ),
              ],
            ),
    );
  }
}

/// Faz um pedido curto e diz como correu numa barra ao fundo. Devolve se correu
/// bem.
Future<bool> runSpaceAction(
  BuildContext context, {
  required Future<void> Function() action,
  required VoidCallback refresh,
  required String fallback,
  String? done,
}) async {
  final t = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  String? message = done;
  var ok = true;
  try {
    await action();
  } catch (e) {
    ok = false;
    message = friendlyErrorMessage(t, e, fallback: fallback);
  }
  // Também depois de um erro: o que se vê pode já não ser o que lá está.
  refresh();
  if (message != null && messenger.mounted) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
  return ok;
}
