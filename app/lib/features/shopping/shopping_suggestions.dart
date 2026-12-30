import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../domain/models/shopping_suggestion.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../expenses/expenses_screen.dart';
import '../space_life/space_page.dart';

/// O que a Luma sugere comprar. Sem sugestões não ocupa espaço nenhum, e nada
/// entra na lista sem alguém carregar no botão.
class ShoppingSuggestions extends ConsumerWidget {
  const ShoppingSuggestions({super.key, required this.spaceId});

  final String spaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = shoppingSuggestionsForSpaceProvider(spaceId);
    return ref
        .watch(p)
        .when(
          skipLoadingOnReload: true,
          loading: () => const SizedBox.shrink(),
          error: (e, _) => isFeatureMissing(e)
              ? Padding(
                  key: const Key('suggest-missing'),
                  padding: const EdgeInsets.all(LuminaSpacing.sm),
                  child: Text(
                    t.suggestMissing,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              : LuminaInlineError(
                  key: const Key('suggest-error'),
                  message: t.suggestLoadError,
                  error: e,
                  onRetry: () => ref.invalidate(p),
                ),
          data: (suggestions) => suggestions.isEmpty
              ? const SizedBox.shrink()
              : Column(
                  key: const Key('suggest-section'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LuminaSectionHeader(
                      title: t.suggestTitle,
                      subtitle: t.suggestSubtitle,
                    ),
                    LuminaCardGrid(
                      children: [
                        for (final suggestion in suggestions)
                          _SuggestionCard(
                            key: Key('suggest-${suggestion.name}'),
                            spaceId: spaceId,
                            suggestion: suggestion,
                          ),
                      ],
                    ),
                  ],
                ),
        );
  }
}

class _SuggestionCard extends ConsumerStatefulWidget {
  const _SuggestionCard({
    super.key,
    required this.spaceId,
    required this.suggestion,
  });

  final String spaceId;
  final ShoppingSuggestion suggestion;

  @override
  ConsumerState<_SuggestionCard> createState() => _SuggestionCardState();
}

class _SuggestionCardState extends ConsumerState<_SuggestionCard> {
  bool _busy = false;

  ShoppingSuggestion get _s => widget.suggestion;

  /// Corre um pedido de cada vez, com o botão parado até haver resposta.
  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    await work();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _add() {
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    return runSpaceAction(
      context,
      action: () => container
          .read(shoppingRepositoryProvider)
          .create(
            spaceId: widget.spaceId,
            name: _s.name,
            quantity: _s.quantity,
            unit: _s.unit,
          ),
      // As sugestões refazem-se com a lista.
      refresh: () => container
        ..invalidate(shoppingForSpaceProvider(widget.spaceId))
        ..invalidate(myDashboardProvider(widget.spaceId))
        ..invalidate(spaceDashboardProvider(widget.spaceId)),
      fallback: t.suggestAddError,
      done: t.suggestAdded(_s.name),
    );
  }

  Future<void> _expense() async {
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final created = await showCreateExpenseDialog(
      context,
      ref,
      spaceId: widget.spaceId,
      initialTitle: _s.name,
      shoppingItemId: _s.shoppingItemId,
    );
    if (created != true) return;
    container.invalidate(shoppingSuggestionsForSpaceProvider(widget.spaceId));
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(t.expenseCreatedFromOrigin)),
      );
    }
  }

  Future<void> _mute() async {
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final repository = container.read(shoppingSuggestionsRepositoryProvider);
    final spaceId = widget.spaceId;
    final name = _s.name;
    void refresh() =>
        container.invalidate(shoppingSuggestionsForSpaceProvider(spaceId));

    void say(String text, {SnackBarAction? action}) {
      if (!messenger.mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          // Com um botão, o Flutter deixava-a aberta até alguém a fechar.
          SnackBar(
            content: LuminaFitText(text),
            action: action,
            persist: false,
          ),
        );
    }

    try {
      await repository.mute(spaceId, name);
    } catch (e) {
      say(friendlyErrorMessage(t, e, fallback: t.suggestMuteError));
      return;
    }
    refresh();
    say(
      t.suggestMuted(name),
      action: SnackBarAction(
        label: t.suggestUndo,
        onPressed: () async {
          try {
            await repository.unmute(spaceId, name);
            refresh();
          } catch (e) {
            say(friendlyErrorMessage(t, e, fallback: t.suggestMuteError));
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final isExpense = _s.kind == SuggestionKind.expense;
    final day = formatDay(_s.lastBoughtOn);
    final quantity = shoppingQuantityLabel(_s.quantity, _s.unit);
    final action = isExpense ? t.expenseCreateFromItem : t.suggestAdd;
    return LuminaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: LuminaSpacing.sm,
        children: [
          Text(
            [_s.name, if (!isExpense) ?quantity].join(' · '),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Text(switch (_s.kind) {
            SuggestionKind.task => t.suggestTask,
            SuggestionKind.usual => t.suggestUsual(_s.everyDays, day),
            SuggestionKind.expense => t.suggestExpense(day),
          }),
          Wrap(
            spacing: LuminaSpacing.sm,
            runSpacing: LuminaSpacing.sm,
            children: [
              OutlinedButton.icon(
                key: Key('suggest-do-${_s.name}'),
                onPressed: _busy
                    ? null
                    : () => _run(isExpense ? _expense : _add),
                icon: Icon(isExpense ? Icons.euro : Icons.add),
                label: Text(
                  action,
                  semanticsLabel: t.suggestActionFor(action, _s.name),
                ),
              ),
              TextButton(
                key: Key('suggest-mute-${_s.name}'),
                onPressed: _busy ? null : () => _run(_mute),
                child: Text(
                  t.suggestMute,
                  semanticsLabel: t.suggestActionFor(t.suggestMute, _s.name),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
