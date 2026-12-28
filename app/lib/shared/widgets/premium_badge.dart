import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_palette.dart';
import '../../core/theme/lumina_tokens.dart';

/// Símbolo de artigo premium: ícone, contorno e etiqueta «Artigo premium» para
/// o leitor de ecrã.
///
/// Mostra-se sempre que o artigo é premium, também quando é gratuito numa
/// Edição Especial: assim percebe-se o que é pago fora dela (ADR-066). Não diz
/// preços nem se a pessoa o pode usar.
class PremiumBadge extends StatelessWidget {
  /// Com o texto à vista, para uma ficha ou uma lista.
  const PremiumBadge({super.key, this.editionName}) : compact = false;

  /// Só o ícone, para o canto de uma miniatura do catálogo. O texto aparece ao
  /// passar o rato, ao manter premido e no leitor de ecrã.
  const PremiumBadge.compact({super.key, this.editionName}) : compact = true;

  /// Nome da Edição Especial que oferece o artigo, como «Lumina AVA».
  final String? editionName;
  final bool compact;

  /// O que o leitor de ecrã diz. Serve também para juntar à etiqueta de um
  /// cartão que esconde o que tem dentro.
  static String labelFor(AppLocalizations t, {String? editionName}) =>
      editionName == null
      ? t.premiumBadgeLabel
      : t.premiumBadgeIncluded(editionName);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final palette = context.palette;
    final label = labelFor(t, editionName: editionName);
    final icon = Icon(
      Icons.workspace_premium_rounded,
      size: compact ? 16 : 18,
      color: palette.onAmber,
    );
    final box = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [palette.amberShine, palette.amber],
      ),
      border: Border.all(color: palette.onAmber, width: 1.2),
      borderRadius: BorderRadius.circular(LuminaRadius.sm),
    );
    if (compact) {
      return Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Semantics(
          label: label,
          image: true,
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: box,
            child: icon,
          ),
        ),
      );
    }
    return Semantics(
      label: label,
      container: true,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: box,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            icon,
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: palette.onAmber,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
