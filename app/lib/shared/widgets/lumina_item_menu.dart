import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';

/// Uma opção de [LuminaItemMenu].
class LuminaMenuAction {
  const LuminaMenuAction({
    required this.label,
    required this.icon,
    required this.onSelected,
    this.key,
    this.destructive = false,
  });

  final Key? key;
  final String label;
  final IconData icon;
  final VoidCallback onSelected;

  /// Apaga ou tira alguma coisa: o ícone aparece a vermelho.
  final bool destructive;
}

/// Menu de três pontos de um cartão. É aqui que ficam as ações que mudam ou
/// apagam dados, longe do dedo que desloca a lista.
class LuminaItemMenu extends StatelessWidget {
  const LuminaItemMenu({
    super.key,
    required this.itemName,
    required this.actions,
    this.enabled = true,
  });

  /// Nome do cartão, para o leitor de ecrã dizer de quem é o menu.
  final String itemName;
  final List<LuminaMenuAction> actions;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return PopupMenuButton<void>(
      tooltip: AppLocalizations.of(context).itemOptions(itemName),
      enabled: enabled,
      itemBuilder: (_) => [
        for (final action in actions)
          PopupMenuItem<void>(
            key: action.key,
            onTap: action.onSelected,
            child: Row(
              spacing: 12,
              children: [
                Icon(action.icon, color: action.destructive ? error : null),
                Flexible(child: Text(action.label)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Margens de um cartão da lista. Com menu, encosta-o à direita e sobra mais
/// largura para o texto.
EdgeInsetsGeometry luminaTilePadding({required bool hasMenu}) =>
    EdgeInsetsDirectional.only(
      start: LuminaSpacing.md,
      end: hasMenu ? LuminaSpacing.xs : LuminaSpacing.md,
    );
