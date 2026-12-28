import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/list_limits.dart';
import 'lumina_dialogs.dart';

/// Fim de uma lista longa: diz que só estão à vista as linhas mais recentes e
/// deixa ver as anteriores. Não ocupa espaço quando a lista cabe toda.
class LuminaListTail extends ConsumerWidget {
  const LuminaListTail({
    super.key,
    required this.list,
    required this.value,
    required this.hasMore,
    required this.onRetry,
    this.shown,
  });

  final (LongList, String) list;

  /// O estado da leitura da lista, para mostrar a espera e a falha aqui, onde
  /// está o botão em que se tocou.
  final AsyncValue<Object?> value;
  final bool hasMore;
  final VoidCallback onRetry;

  /// Linhas à vista. Sem valor quando há um filtro, que mostra menos.
  final int? shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final extended = ref.watch(listLimitProvider(list)) > list.$1.pageSize;
    if (!hasMore && !extended) return const SizedBox.shrink();
    final t = AppLocalizations.of(context);
    final name = list.$1.name;
    if (extended && value.hasError && !value.isLoading) {
      return LuminaInlineError(
        key: Key('list-more-error-$name'),
        message: t.errorShowingPrevious,
        error: value.error,
        onRetry: onRetry,
      );
    }
    final busy = value.isLoading;
    final status = busy
        ? t.loadingLabel
        : !hasMore
        ? t.listShowingAll
        : shown == null
        ? null
        : t.listShowingRecent(shown!);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: LuminaSpacing.sm),
      child: Column(
        spacing: LuminaSpacing.sm,
        children: [
          if (status != null)
            Semantics(
              liveRegion: true,
              child: Text(
                status,
                key: Key('list-status-$name'),
                textAlign: TextAlign.center,
              ),
            ),
          if (hasMore || busy)
            OutlinedButton(
              key: Key('list-more-$name'),
              onPressed: busy
                  ? null
                  : ref.read(listLimitProvider(list).notifier).showMore,
              child: LuminaBusyLabel(busy: busy, child: Text(t.listShowMore)),
            ),
        ],
      ),
    );
  }
}

/// A lista já estava carregada e a atualização falhou: o que se tinha fica à
/// vista, com o aviso em cima.
class LuminaStaleNotice extends StatelessWidget {
  const LuminaStaleNotice({
    super.key,
    required this.value,
    required this.onRetry,
  });

  final AsyncValue<Object?> value;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => value.hasError
      ? LuminaInlineError(
          key: const Key('list-stale'),
          message: AppLocalizations.of(context).errorShowingPrevious,
          error: value.error,
          onRetry: onRetry,
        )
      : const SizedBox.shrink();
}
