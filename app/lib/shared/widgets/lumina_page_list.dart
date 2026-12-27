import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/lumina_tokens.dart';

/// Lista vertical de um ecrã. Em computador centra o conteúdo numa coluna que
/// se lê bem; em telemóvel deixa no fim a folga da barra do sistema, para o
/// último botão nunca ficar tapado.
class LuminaPageList extends StatelessWidget {
  const LuminaPageList({
    super.key,
    required this.children,
    this.top = LuminaSpacing.md,
    this.bottom = LuminaSpacing.xl,
    this.physics,
  });

  final List<Widget> children;

  /// [AlwaysScrollableScrollPhysics] quando se puxa para atualizar.
  final ScrollPhysics? physics;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ListView(
      physics: physics,
      padding: luminaPagePadding(
        context,
        constraints.maxWidth,
        top: top,
        bottom: bottom,
      ),
      children: children,
    ),
  );
}

/// Margens de [LuminaPageList] para quem precisa de outra lista.
EdgeInsets luminaPagePadding(
  BuildContext context,
  double width, {
  double top = LuminaSpacing.md,
  double bottom = LuminaSpacing.xl,
}) {
  final side = math.max(
    LuminaSpacing.md,
    (width - LuminaTokens.contentMaxWidth) / 2,
  );
  return EdgeInsets.fromLTRB(
    side,
    top,
    side,
    bottom + MediaQuery.paddingOf(context).bottom,
  );
}
