import 'package:flutter/material.dart';

import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';

/// Cartão de uma lista: imagem, título e menu em cima, e por baixo os
/// pormenores com a largura toda. Ao lado da imagem e do menu, num telemóvel
/// estreito, os pormenores ficavam espremidos numa coluna de poucas palavras.
class LuminaItemCard extends StatelessWidget {
  const LuminaItemCard({
    super.key,
    required this.leading,
    required this.title,
    required this.children,
    this.trailing,
    this.menu,
    this.onTap,
  });

  final Widget leading;
  final String title;

  /// Pormenores, uns por baixo dos outros.
  final List<Widget> children;

  /// Valor curto à direita do título.
  final Widget? trailing;
  final Widget? menu;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => LuminaCard(
    padding: EdgeInsetsDirectional.fromSTEB(
      LuminaSpacing.md,
      menu == null ? 14 : 10,
      menu == null ? LuminaSpacing.md : LuminaSpacing.xs,
      14,
    ),
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: LuminaSpacing.sm,
      children: [
        Row(
          spacing: 12,
          children: [
            leading,
            Expanded(
              child: LuminaFitText(
                title,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            ?trailing,
            ?menu,
          ],
        ),
        for (final child in children)
          Padding(
            padding: EdgeInsetsDirectional.only(
              end: menu == null ? 0 : LuminaSpacing.sm + LuminaSpacing.xs,
            ),
            child: child,
          ),
      ],
    ),
  );
}
