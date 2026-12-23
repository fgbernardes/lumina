import 'package:flutter/material.dart';

import 'lumina_tokens.dart';

enum LuminaLogoVariant { symbol, horizontal, full }

/// Logótipo oficial da Lumina (Logótipo 03 do ChatGPT).
class LuminaLogo extends StatelessWidget {
  const LuminaLogo({
    super.key,
    this.variant = LuminaLogoVariant.horizontal,
    this.height = 36,
    this.semanticLabel = 'Lumina',
  });

  final LuminaLogoVariant variant;
  final double height;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final asset = switch (variant) {
      LuminaLogoVariant.symbol => 'assets/brand/lumina_symbol.png',
      LuminaLogoVariant.horizontal => 'assets/brand/lumina_horizontal.png',
      LuminaLogoVariant.full =>
        isDark
            ? 'assets/brand/lumina_logo_night.png'
            : 'assets/brand/lumina_logo.png',
    };
    return Image.asset(
      asset,
      height: height,
      fit: BoxFit.contain,
      semanticLabel: semanticLabel,
      errorBuilder: (_, _, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_awesome,
            size: height * 0.75,
            color: LuminaTokens.turquesa,
          ),
          if (variant != LuminaLogoVariant.symbol) ...[
            const SizedBox(width: 6),
            Text(
              'Lumina',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ],
        ],
      ),
    );
  }
}

/// Cartão base da Lumina: cantos arredondados suaves, superfície limpa e borda subtil.
class LuminaCard extends StatelessWidget {
  const LuminaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(LuminaSpacing.md),
    this.margin = const EdgeInsets.symmetric(vertical: 6),
    this.backgroundColor,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg =
        backgroundColor ??
        (isDark ? LuminaTokens.escuroSuperficie : LuminaTokens.superficie);
    final border =
        borderColor ??
        (isDark ? LuminaTokens.escuroBorda : LuminaTokens.bordaSuave);

    final content = Padding(padding: padding, child: child);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(LuminaRadius.lg),
        border: Border.all(color: border, width: 1),
        boxShadow: LuminaShadows.card(theme.brightness),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(LuminaRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? content
            : InkWell(
                borderRadius: BorderRadius.circular(LuminaRadius.lg),
                onTap: onTap,
                child: content,
              ),
      ),
    );
  }
}

enum LuminaBadgeTone { success, warning, error, info, neutral }

/// Etiqueta semântica acessível: apresenta sempre ícone e texto (nunca só cor).
class LuminaStatusBadge extends StatelessWidget {
  const LuminaStatusBadge({
    super.key,
    required this.label,
    required this.icon,
    this.tone = LuminaBadgeTone.neutral,
  });

  final String label;
  final IconData icon;
  final LuminaBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (bg, fg) = switch (tone) {
      LuminaBadgeTone.success =>
        isDark
            ? (LuminaTokens.escuroSucessoFundo, LuminaTokens.escuroSucessoTexto)
            : (LuminaTokens.sucessoFundo, LuminaTokens.sucessoTexto),
      LuminaBadgeTone.warning =>
        isDark
            ? (LuminaTokens.escuroAvisoFundo, LuminaTokens.escuroAvisoTexto)
            : (LuminaTokens.avisoFundo, LuminaTokens.avisoTexto),
      LuminaBadgeTone.error =>
        isDark
            ? (LuminaTokens.escuroErroFundo, LuminaTokens.escuroErroTexto)
            : (LuminaTokens.erroFundo, LuminaTokens.erroTexto),
      LuminaBadgeTone.info =>
        isDark
            ? (LuminaTokens.escuroInfoFundo, LuminaTokens.escuroInfoTexto)
            : (LuminaTokens.infoFundo, LuminaTokens.infoTexto),
      LuminaBadgeTone.neutral =>
        isDark
            ? (LuminaTokens.escuroSuperficieSuave, LuminaTokens.escuroTextoPrimario)
            : (LuminaTokens.neutroFundo, LuminaTokens.neutroTexto),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(LuminaRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Cabeçalho de secção com sublinhado turquesa opcional, fiel às pranchas.
class LuminaSectionHeader extends StatelessWidget {
  const LuminaSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.showAccent = false,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showAccent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                if (showAccent) ...[
                  const SizedBox(height: 4),
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: LuminaTokens.turquesa,
                      borderRadius: BorderRadius.circular(LuminaRadius.pill),
                    ),
                  ),
                ],
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Cartão de indicador numérico (KPI) claro e legível.
class LuminaStatTile extends StatelessWidget {
  const LuminaStatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.tileKey,
    this.tone = LuminaBadgeTone.info,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Key? tileKey;
  final LuminaBadgeTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final (iconBg, iconFg) = switch (tone) {
      LuminaBadgeTone.success =>
        isDark
            ? (LuminaTokens.escuroSucessoFundo, LuminaTokens.escuroSucessoTexto)
            : (LuminaTokens.sucessoFundo, LuminaTokens.sucessoTexto),
      LuminaBadgeTone.warning =>
        isDark
            ? (LuminaTokens.escuroAvisoFundo, LuminaTokens.escuroAvisoTexto)
            : (LuminaTokens.avisoFundo, LuminaTokens.avisoTexto),
      LuminaBadgeTone.error =>
        isDark
            ? (LuminaTokens.escuroErroFundo, LuminaTokens.escuroErroTexto)
            : (LuminaTokens.erroFundo, LuminaTokens.erroTexto),
      LuminaBadgeTone.info =>
        isDark
            ? (LuminaTokens.escuroInfoFundo, LuminaTokens.escuroInfoTexto)
            : (LuminaTokens.infoFundo, LuminaTokens.infoTexto),
      LuminaBadgeTone.neutral =>
        isDark
            ? (LuminaTokens.escuroSuperficieSuave, LuminaTokens.escuroTextoPrimario)
            : (LuminaTokens.neutroFundo, LuminaTokens.neutroTexto),
    };

    return LuminaCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        key: tileKey,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(LuminaRadius.sm),
            ),
            child: Icon(icon, color: iconFg, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra de progresso turquesa acompanhada sempre por contagem textual.
class LuminaProgressBar extends StatelessWidget {
  const LuminaProgressBar({
    super.key,
    required this.completed,
    required this.total,
    required this.label,
  });

  final int completed;
  final int total;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ratio = total <= 0 ? 0.0 : (completed / total).clamp(0.0, 1.0);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(LuminaRadius.pill),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 10,
          ),
        ),
      ],
    );
  }
}

/// Estado vazio acolhedor da Lumina.
class LuminaEmptyState extends StatelessWidget {
  const LuminaEmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.showLogo = false,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool showLogo;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: LuminaCard(
          padding: const EdgeInsets.all(LuminaSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showLogo)
                const LuminaLogo(
                  variant: LuminaLogoVariant.symbol,
                  height: 56,
                )
              else
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isDark
                        ? LuminaTokens.escuroMentaSuave
                        : LuminaTokens.mentaSuave,
                    borderRadius: BorderRadius.circular(LuminaRadius.md),
                  ),
                  child: Icon(
                    icon ?? Icons.auto_awesome_outlined,
                    size: 30,
                    color: isDark
                        ? LuminaTokens.escuroSucessoTexto
                        : LuminaTokens.verdeProfundo,
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                title,
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 8),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ],
              if (secondaryActionLabel != null &&
                  onSecondaryAction != null) ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: onSecondaryAction,
                  child: Text(secondaryActionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Faixa Luma em menta suave, inspirada diretamente nos 5 ecrãs do ChatGPT.
class LuminaLumaBanner extends StatelessWidget {
  const LuminaLumaBanner({
    super.key,
    required this.message,
    this.onTap,
  });

  final String message;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return LuminaCard(
      onTap: onTap,
      backgroundColor: isDark
          ? LuminaTokens.escuroMentaSuave
          : LuminaTokens.mentaSuave,
      borderColor: isDark
          ? LuminaTokens.escuroBorda
          : const Color(0xFFB7EDE2),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: LuminaTokens.mel,
              borderRadius: BorderRadius.circular(LuminaRadius.sm),
            ),
            child: const Icon(
              Icons.auto_awesome,
              color: LuminaTokens.noite,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Luma',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null)
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );
  }
}
