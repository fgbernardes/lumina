import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/lumina_tokens.dart';

/// Lista vertical de um ecrã. Em computador limita e centra o conteúdo, mas a
/// roda do rato desloca-o em qualquer ponto da janela; em telemóvel deixa no fim a folga da barra do sistema, para o
/// último botão nunca ficar tapado.
class LuminaPageList extends StatelessWidget {
  const LuminaPageList({
    super.key,
    required this.children,
    this.top = LuminaSpacing.md,
    this.bottom = LuminaSpacing.xl,
    this.physics,
    this.maxWidth = LuminaTokens.contentMaxWidth,
  });

  final List<Widget> children;

  /// [AlwaysScrollableScrollPhysics] quando se puxa para atualizar.
  final ScrollPhysics? physics;
  final double top;
  final double bottom;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ListView(
      physics: physics,
      padding: luminaPagePadding(
        context,
        constraints.maxWidth,
        top: top,
        bottom: bottom,
        maxWidth: maxWidth,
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
  double maxWidth = LuminaTokens.contentMaxWidth,
}) {
  final side = math.max(LuminaSpacing.md, (width - maxWidth) / 2);
  return EdgeInsets.fromLTRB(
    side,
    top,
    side,
    bottom + MediaQuery.paddingOf(context).bottom,
  );
}

/// Colunas do conteúdo: duas em computador, uma no resto. Com letra grande
/// fica uma, porque metade da largura já não chega para uma frase.
int luminaColumns(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= LuminaTokens.railBreakpoint &&
        MediaQuery.textScalerOf(context).scale(1) <= 1.3
    ? 2
    : 1;

/// Linhas que uma lista de [count] cartões ocupa com as colunas do ecrã.
int luminaRowCount(BuildContext context, int count) =>
    (count / luminaColumns(context)).ceil();

/// Uma linha da grelha de cartões, para listas construídas à medida que se
/// deslocam. [LuminaCardGrid] mostra-as todas de uma vez.
class LuminaCardRow extends StatelessWidget {
  const LuminaCardRow({
    super.key,
    required this.row,
    required this.count,
    required this.itemBuilder,
  });

  final int row;
  final int count;
  final Widget Function(int index) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final columns = luminaColumns(context);
    if (columns == 1) return itemBuilder(row);
    final first = row * columns;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: LuminaSpacing.md,
      children: [
        for (var i = first; i < first + columns; i++)
          Expanded(child: i < count ? itemBuilder(i) : const SizedBox()),
      ],
    );
  }
}

/// Os mesmos cartões, uma linha por filho de [LuminaPageList]: cada linha só se
/// constrói quando está quase à vista, por muitas que a lista tenha.
List<Widget> luminaCardRows(
  BuildContext context,
  int count,
  Widget Function(int index) itemBuilder,
) => [
  for (var row = 0; row < luminaRowCount(context, count); row++)
    LuminaCardRow(row: row, count: count, itemBuilder: itemBuilder),
];

/// Cartões em grelha: dois por linha em computador, um em telemóvel. Lê-se e
/// percorre-se com o teclado linha a linha.
class LuminaCardGrid extends StatelessWidget {
  const LuminaCardGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var r = 0; r < luminaRowCount(context, children.length); r++)
        LuminaCardRow(
          row: r,
          count: children.length,
          itemBuilder: (i) => children[i],
        ),
    ],
  );
}

/// Duas partes de um ecrã: lado a lado em computador, seguidas em telemóvel.
/// Com o teclado percorre-se uma coluna de cada vez.
class LuminaTwoColumns extends StatelessWidget {
  const LuminaTwoColumns({
    super.key,
    required this.left,
    required this.right,
    this.rowKey,
  });

  final List<Widget> left;
  final List<Widget> right;

  /// Só existe quando as colunas estão lado a lado.
  final Key? rowKey;

  @override
  Widget build(BuildContext context) => luminaColumns(context) == 1
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...left, ...right],
        )
      : Row(
          key: rowKey,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: LuminaSpacing.md,
          children: [
            for (final column in [left, right])
              Expanded(
                child: FocusTraversalGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: column,
                  ),
                ),
              ),
          ],
        );
}

/// Botão principal de um cartão: a largura toda em telemóvel, onde o polegar
/// chega melhor, e o tamanho do texto num ecrã largo, onde uma barra de lado a
/// lado já não parece um botão.
class LuminaCardAction extends StatelessWidget {
  const LuminaCardAction({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= LuminaTokens.compactBreakpoint
      ? Align(alignment: AlignmentDirectional.centerStart, child: child)
      : SizedBox(width: double.infinity, child: child);
}
