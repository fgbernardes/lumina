import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n/gen/app_localizations.dart';
import 'lumina_tokens.dart';

enum LuminaLogoVariant { symbol, horizontal, full }

/// Logotipo oficial da Lumina (Logotipo 03 do ChatGPT).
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
    final image = Image.asset(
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
            color: Theme.of(context).colorScheme.primary,
          ),
          if (variant != LuminaLogoVariant.symbol) ...[
            const SizedBox(width: 6),
            Text('Lumina', style: Theme.of(context).textTheme.titleLarge),
          ],
        ],
      ),
    );
    if (isDark && variant == LuminaLogoVariant.horizontal) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: image,
      );
    }
    return image;
  }
}

/// Expressoes futuras da mascote Luma (arquitetura modular preparada para o Lote 01).
enum LumaExpression { neutral }

/// Mascote oficial Luma Estrela (Kit Visual 1.0: assets/brand/luma_estrela.png).
class LuminaMascot extends StatelessWidget {
  const LuminaMascot({
    super.key,
    this.size = 44,
    this.expression = LumaExpression.neutral,
    this.semanticLabel = 'Luma',
  });

  final double size;
  final LumaExpression expression;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final asset = switch (expression) {
      LumaExpression.neutral => 'assets/brand/luma_estrela.png',
    };
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: semanticLabel,
      errorBuilder: (_, _, _) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: LuminaTokens.ambar,
          borderRadius: BorderRadius.circular(LuminaRadius.sm),
        ),
        child: Icon(
          Icons.auto_awesome,
          color: LuminaTokens.onAccent,
          size: size * 0.55,
        ),
      ),
    );
  }
}

/// Cartao base da Lumina: cantos arredondados suaves, superficie limpa e borda subtil.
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
        (isDark ? LuminaTokens.escuroCartao : LuminaTokens.superficie);
    final border =
        borderColor ??
        (isDark ? LuminaTokens.escuroBordaSuave : LuminaTokens.bordaSuave);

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
            : Semantics(
                button: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(LuminaRadius.lg),
                  onTap: onTap,
                  child: content,
                ),
              ),
      ),
    );
  }
}

enum LuminaBadgeTone { success, warning, error, info, neutral }

/// Etiqueta semantica acessivel: apresenta sempre icone e texto (nunca so cor).
class LuminaStatusBadge extends StatelessWidget {
  const LuminaStatusBadge({
    super.key,
    required this.label,
    required this.icon,
    this.tone = LuminaBadgeTone.neutral,
    this.compact = false,
  });

  final String label;
  final IconData icon;
  final LuminaBadgeTone tone;
  final bool compact;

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
            ? (
                LuminaTokens.escuroSuperficieSuave,
                LuminaTokens.escuroTextoPrimario,
              )
            : (LuminaTokens.neutroFundo, LuminaTokens.neutroTexto),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(LuminaRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 14 : 15, color: fg),
          SizedBox(width: compact ? 4 : 5),
          Flexible(
            child: _WholeLabel(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
                fontSize: compact ? 13 : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Filtro em vigor numa lista, com o botão para o tirar. Faz as vezes do
/// `Chip` do Flutter, que corta um nome comprido em vez de o passar à linha de
/// baixo.
class LuminaActiveFilter extends StatelessWidget {
  const LuminaActiveFilter({
    super.key,
    required this.label,
    required this.onClear,
    this.clearKey,
  });

  final String label;
  final VoidCallback onClear;
  final Key? clearKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: theme.chipTheme.backgroundColor,
              borderRadius: BorderRadius.circular(LuminaRadius.lg),
              border: Border.all(color: scheme.outline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Icon(
                  Icons.filter_alt_outlined,
                  size: 18,
                  color: scheme.primary,
                ),
                Flexible(child: Text(label, style: theme.chipTheme.labelStyle)),
              ],
            ),
          ),
          TextButton(
            key: clearKey,
            onPressed: onClear,
            child: Text(AppLocalizations.of(context).filterClear),
          ),
        ],
      ),
    );
  }
}

/// Largura de [text] numa linha, já com a letra do tamanho que a pessoa
/// escolheu no telemóvel.
double luminaTextWidth(
  BuildContext context,
  String text,
  TextStyle? style,
  TextScaler scaler,
) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final width = painter.width.ceilToDouble();
  painter.dispose();
  return width;
}

/// Texto que, com a letra do sistema aumentada, encolhe o que for preciso para
/// não se partir uma palavra nem um valor em euros. Com [oneLine] encolhe até
/// caber numa linha. Nunca fica mais pequeno do que o tamanho normal.
class LuminaFitText extends StatelessWidget {
  const LuminaFitText(this.text, {super.key, this.style, this.oneLine = false});

  final String text;
  final TextStyle? style;
  final bool oneLine;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final full = DefaultTextStyle.of(context).style.merge(style);
      final size = full.fontSize ?? 14;
      final pieces = oneLine ? [text] : text.split(' ');
      var scaler = MediaQuery.textScalerOf(context);
      var scale = scaler.scale(size) / size;
      while (scale > 1) {
        final widest = pieces
            .map((piece) => luminaTextWidth(context, piece, full, scaler))
            .reduce(math.max);
        if (widest <= box.maxWidth) break;
        // O espaço entre letras não encolhe com elas: daí a folga e a repetição.
        scale = math.max(1, scale * box.maxWidth / widest - 0.01);
        scaler = scaler.clamp(maxScaleFactor: scale);
      }
      return Text(
        text,
        style: style,
        maxLines: oneLine ? 1 : null,
        overflow: oneLine ? TextOverflow.ellipsis : null,
        textScaler: scaler,
      );
    },
  );
}

/// Texto de uma etiqueta, sempre por inteiro. Com espaços, passa à linha de
/// baixo; uma palavra só ou um valor em euros não se parte nem acaba em
/// reticências: encolhe o que for preciso.
class _WholeLabel extends StatelessWidget {
  const _WholeLabel(this.label, {this.style});

  final String label;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => label.contains(' ')
      ? Text(label, style: style)
      : FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1, style: style),
        );
}

/// Cabecalho de seccao com sublinhado turquesa opcional.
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
                Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
                if (showAccent) ...[
                  const SizedBox(height: 4),
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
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

/// Cartao de indicador numerico (KPI) com Nunito 700.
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
            ? (
                LuminaTokens.escuroSuperficieSuave,
                LuminaTokens.escuroTextoPrimario,
              )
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
            child: LuminaSplitRow(
              start: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              end: _BigValue(value),
            ),
          ),
        ],
      ),
    );
  }
}

/// Número grande numa só linha. Só encolhe se nem sozinho couber na largura.
class _BigValue extends StatelessWidget {
  const _BigValue(this.value);

  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        value,
        maxLines: 1,
        style: theme.textTheme.headlineSmall?.copyWith(
          fontFamily: LuminaTokens.fontDisplay,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurface,
        ),
      ),
    );
  }
}

/// Um elemento à esquerda e outro à direita. Quando não cabem lado a lado, o
/// segundo passa para a linha de baixo com a largura toda, em vez de encolher
/// até não se ler ou de esmagar o texto do primeiro.
class LuminaSplitRow extends StatelessWidget {
  const LuminaSplitRow({super.key, required this.start, required this.end});

  final Widget start;
  final Widget end;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: LuminaSpacing.sm,
      runSpacing: LuminaSpacing.xs,
      children: [start, end],
    ),
  );
}

/// Ficha ou medalha calorosa de pontos em Ambar (#FFB86B) com texto
/// Azul petroleo (#263D42) e relevo subtil (espirito acolhedor de jogo).
class LuminaPointsBadge extends StatelessWidget {
  const LuminaPointsBadge({
    super.key,
    required this.label,
    this.badgeKey,
    this.compact = false,
  });

  final String label;
  final Key? badgeKey;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      key: badgeKey,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [LuminaTokens.ambarBrilho, LuminaTokens.ambar],
        ),
        borderRadius: BorderRadius.circular(LuminaRadius.pill),
        border: Border.all(
          color: isDark
              ? LuminaTokens.ambarMargem
              : LuminaTokens.azulPetroleo.withValues(alpha: 0.22),
          width: 1,
        ),
        boxShadow: isDark
            ? const []
            : const [
                BoxShadow(
                  color: LuminaTokens.ambarSombra,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.star_rounded,
            size: compact ? 15 : 17,
            color: LuminaTokens.azulPetroleo,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: _WholeLabel(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                fontFamily: LuminaTokens.fontDisplay,
                color: LuminaTokens.azulPetroleo,
                fontWeight: FontWeight.w800,
                fontSize: compact ? 13 : 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cartao compacto de indicador para a grelha 2x2 de estado da casa.
class LuminaCompactStatCard extends StatelessWidget {
  const LuminaCompactStatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.tileKey,
    this.tone = LuminaBadgeTone.info,
    this.rewardStyle = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Key? tileKey;
  final LuminaBadgeTone tone;
  final bool rewardStyle;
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
            ? (
                LuminaTokens.escuroSuperficieSuave,
                LuminaTokens.escuroTextoPrimario,
              )
            : (LuminaTokens.neutroFundo, LuminaTokens.neutroTexto),
    };

    return LuminaCard(
      margin: EdgeInsets.zero,
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        key: tileKey,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          LuminaSplitRow(
            start: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(LuminaRadius.sm),
              ),
              child: Icon(icon, color: iconFg, size: 19),
            ),
            end: rewardStyle
                ? LuminaPointsBadge(label: value, compact: true)
                : _BigValue(value),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra de progresso com contraste WCAG 2.2 AA (ADR-052), brilho superior
/// subtil e contagem textual.
class LuminaProgressBar extends StatelessWidget {
  const LuminaProgressBar({
    super.key,
    required this.completed,
    required this.total,
    required this.label,
    this.labelWeight = FontWeight.w700,
  });

  final int completed;
  final int total;
  final String label;
  final FontWeight labelWeight;

  @override
  Widget build(BuildContext context) {
    final ratio = total <= 0 ? 0.0 : (completed / total).clamp(0.0, 1.0);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final fillColor = isDark
        ? LuminaTokens.progressoPreenchimentoEscuro
        : LuminaTokens.progressoPreenchimentoClaro;
    final trackColor = isDark
        ? LuminaTokens.escuroTrilho
        : LuminaTokens.trilhoProgresso;
    final trackBorder = isDark
        ? LuminaTokens.escuroBordaSuave
        : LuminaTokens.bordaSuave;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: labelWeight == FontWeight.w700
                ? theme.colorScheme.onSurface
                : theme.colorScheme.onSurfaceVariant,
            fontWeight: labelWeight,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(LuminaRadius.pill),
            border: Border.all(color: trackBorder, width: 0.8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              LinearProgressIndicator(
                value: ratio,
                minHeight: 11,
                color: fillColor,
                backgroundColor: trackColor,
              ),
              if (ratio > 0)
                Positioned(
                  left: 3,
                  right: 3,
                  top: 1.5,
                  height: 3,
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: ratio,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(
                          alpha: isDark ? 0.28 : 0.24,
                        ),
                        borderRadius: BorderRadius.circular(LuminaRadius.pill),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Roda de espera com nome para o leitor de ecrã.
class LuminaLoading extends StatelessWidget {
  const LuminaLoading({super.key, this.padding = LuminaSpacing.lg});

  final double padding;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: EdgeInsets.all(padding),
      child: CircularProgressIndicator(
        semanticsLabel: AppLocalizations.of(context).loadingLabel,
      ),
    ),
  );
}

/// Falhou só uma parte do ecrã: a mensagem com o botão ao lado, ou por baixo
/// quando não cabem os dois.
class LuminaInlineError extends StatelessWidget {
  const LuminaInlineError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: LuminaSpacing.sm),
    child: LuminaSplitRow(
      start: Text(message),
      end: TextButton(
        onPressed: onRetry,
        child: Text(AppLocalizations.of(context).retry),
      ),
    ),
  );
}

/// Não deu para carregar: diz o que falhou e deixa tentar outra vez. Num ecrã
/// baixo ou com letra grande desloca-se, em vez de cortar o botão.
class LuminaLoadError extends StatelessWidget {
  const LuminaLoadError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(LuminaSpacing.lg),
    child: LuminaEmptyState(
      icon: Icons.cloud_off_rounded,
      title: message,
      actionLabel: AppLocalizations.of(context).retry,
      onAction: onRetry,
    ),
  );
}

/// Estado vazio acolhedor da Lumina, com suporte a mascote Estrela estatica.
class LuminaEmptyState extends StatelessWidget {
  const LuminaEmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.showLogo = false,
    this.showMascot = false,
    this.actionLabel,
    this.actionIcon,
    this.actionKey,
    this.onAction,
    this.secondaryActionLabel,
    this.secondaryActionKey,
    this.onSecondaryAction,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool showLogo;
  final bool showMascot;
  final String? actionLabel;
  final IconData? actionIcon;
  final Key? actionKey;

  /// Nulo deixa o botão à vista, mas desativado.
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final Key? secondaryActionKey;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: LuminaCard(
            padding: const EdgeInsets.all(LuminaSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: showMascot
                      ? const LuminaMascot(size: 64)
                      : showLogo
                      ? const LuminaLogo(
                          variant: LuminaLogoVariant.symbol,
                          height: 56,
                        )
                      : Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: isDark
                                ? LuminaTokens.escuroMentaSuave
                                : LuminaTokens.mentaSuave,
                            borderRadius: BorderRadius.circular(
                              LuminaRadius.md,
                            ),
                          ),
                          child: Icon(
                            icon ?? Icons.auto_awesome_outlined,
                            size: 30,
                            color: isDark
                                ? LuminaTokens.escuroSucessoTexto
                                : LuminaTokens.verdeProfundo,
                          ),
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
                if (actionLabel != null) ...[
                  const SizedBox(height: 18),
                  actionIcon != null
                      ? FilledButton.icon(
                          key: actionKey,
                          onPressed: onAction,
                          icon: Icon(actionIcon),
                          label: Text(actionLabel!),
                        )
                      : FilledButton(
                          key: actionKey,
                          onPressed: onAction,
                          child: Text(actionLabel!),
                        ),
                ],
                if (secondaryActionLabel != null) ...[
                  const SizedBox(height: 10),
                  OutlinedButton(
                    key: secondaryActionKey,
                    onPressed: onSecondaryAction,
                    child: Text(secondaryActionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Faixa Luma em menta suave com a mascote oficial Luma Estrela.
class LuminaLumaBanner extends StatelessWidget {
  const LuminaLumaBanner({
    super.key,
    required this.message,
    this.onTap,
    this.expression = LumaExpression.neutral,
  });

  final String message;
  final VoidCallback? onTap;
  final LumaExpression expression;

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
          ? LuminaTokens.escuroBordaSuave
          : LuminaTokens.mentaMargem,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          LuminaMascot(size: 44, expression: expression),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Luma',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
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

/// Bloco de esqueleto de carregamento sem dependencias externas (ADR-051).
class LuminaSkeleton extends StatelessWidget {
  const LuminaSkeleton({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.radius = LuminaRadius.sm,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDark
            ? LuminaTokens.escuroTrilho.withValues(alpha: 0.55)
            : LuminaTokens.trilhoProgresso.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Lista de esqueletos de carregamento para paineis e listas 1.0 (ADR-051).
class LuminaSkeletonList extends StatelessWidget {
  const LuminaSkeletonList({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context).loadingLabel,
      child: ListView.separated(
        padding: const EdgeInsets.all(LuminaSpacing.md),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: LuminaSpacing.sm),
        itemBuilder: (_, index) => LuminaCard(
          padding: const EdgeInsets.all(LuminaSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LuminaSkeleton(width: index == 0 ? 180 : 140, height: 16),
              const SizedBox(height: 10),
              const LuminaSkeleton(height: 12),
              const SizedBox(height: 8),
              const LuminaSkeleton(width: 210, height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botao explicito «Atualizar» com alvo tátil minimo de 48x48 dp (ADR-051).
class LuminaRefreshButton extends StatelessWidget {
  const LuminaRefreshButton({super.key, required this.onPressed, this.tooltip});

  final VoidCallback onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip ?? AppLocalizations.of(context).actionRefresh,
      onPressed: onPressed,
      constraints: const BoxConstraints(
        minWidth: LuminaTokens.touchMin,
        minHeight: LuminaTokens.touchMin,
      ),
      icon: const Icon(Icons.refresh_rounded),
    );
  }
}
