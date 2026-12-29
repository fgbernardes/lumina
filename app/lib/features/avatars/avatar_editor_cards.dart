import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../shared/widgets/premium_badge.dart';

/// Cartão de uma escolha: nome sempre visível, visto e estado selecionado.
class AvatarChoiceCard extends StatelessWidget {
  const AvatarChoiceCard({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.color,
    this.icon = Icons.circle_outlined,
    this.premium = false,
    this.enabled = true,
    this.disabledReason,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;
  final Color? color;
  final IconData icon;
  final bool premium;
  final bool enabled;
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final focus = dark ? const Color(0xFFD6C1FF) : const Color(0xFF253C8B);
    final spoken = !enabled && disabledReason != null
        ? '$label. $disabledReason'
        : label;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        label: premium
            ? '$spoken. ${PremiumBadge.labelFor(AppLocalizations.of(context))}'
            : spoken,
        child: OutlinedButton(
          onPressed: enabled ? onPressed : null,
          style:
              OutlinedButton.styleFrom(
                minimumSize: const Size(
                  LuminaTokens.touchMin,
                  LuminaTokens.touchMin,
                ),
                padding: const EdgeInsets.all(8),
                tapTargetSize: MaterialTapTargetSize.padded,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(LuminaRadius.lg),
                ),
              ).copyWith(
                side: WidgetStateProperty.resolveWith((states) {
                  final focused = states.contains(WidgetState.focused);
                  if (focused) {
                    return BorderSide(color: focus, width: 3);
                  }
                  if (selected) {
                    return BorderSide(color: scheme.primary, width: 3);
                  }
                  return BorderSide(color: scheme.outline, width: 1.5);
                }),
              ),
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (premium)
                  Wrap(
                    children: [
                      const PremiumBadge.compact(),
                      if (!enabled)
                        Icon(Icons.lock_outline, color: scheme.onSurface),
                    ],
                  ),
                if (color != null)
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.outline, width: 2),
                    ),
                  )
                else
                  Icon(icon, size: 28, color: scheme.onSurface),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (selected) ...[
                  const SizedBox(height: 4),
                  Icon(Icons.check_rounded, size: 22, color: scheme.primary),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AvatarChoiceGrid extends StatelessWidget {
  const AvatarChoiceGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final width = constraints.maxWidth;
        final columns = width < 200 * scale
            ? 1
            : width < 420 * scale
            ? 2
            : 3;
        final tile = (width - (columns - 1) * 8) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final child in children) SizedBox(width: tile, child: child),
          ],
        );
      },
    );
  }
}

class AvatarEditorSection extends StatelessWidget {
  const AvatarEditorSection({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          AvatarChoiceGrid(children: children),
        ],
      ),
    );
  }
}
