import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/i18n/gen/app_localizations.dart';
import '../../../core/theme/lumina_palette.dart';
import '../../../domain/models/dynamic_decor_catalog.dart';
import '../../../core/theme/lumina_tokens.dart';
import '../../../domain/models/decor_parts.dart';
import '../../../domain/models/plant.dart';
import '../../../domain/models/zone_decoration.dart';
import 'decor_art.dart';
import 'decor_items_paint.dart';

/// Traço dos objetos desenhados, igual em todos os temas de cor: petróleo sobre
/// chão claro, marfim sobre chão escuro.
Color decorInk({required bool onDark}) =>
    onDark ? LuminaTokens.marfim : LuminaTokens.azulPetroleo;

/// Retângulo de [spot] na divisão, em dp.
Rect decorSpotRect(DecorSpot spot, double cell) => Rect.fromLTWH(
  spot.column * cell,
  spot.row * cell,
  spot.width * cell,
  spot.height * cell,
);

String pieceName(AppLocalizations t, DecorPiece piece) => piece is DynamicPiece
    ? piece.name ?? t.decorCategoryName(piece.category.name)
    : t.decorItemName(piece.key);

void _paintPiece(
  Canvas canvas,
  DecorPiece item, {
  required double cell,
  required Color ink,
  int rotation = 0,
  required Map<DecorPart, DecorColor> colors,
  required PlantState plant,
  required bool pebbles,
}) {
  if (item is DecorItem) {
    paintDecorItem(
      canvas,
      item,
      cell: cell,
      ink: ink,
      rotation: rotation,
      colors: colors,
      plant: plant,
      pebbles: pebbles,
    );
    return;
  }
  if (cell <= 0) return;
  final box = Rect.fromLTWH(0, 0, item.width * cell, item.height * cell);
  final pen = Paint()
    ..color = ink
    ..strokeWidth = cell * .055
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      box.deflate(cell * .08),
      Radius.circular(cell * .13),
    ),
    pen,
  );
  // Símbolos em grelha de 5 por 5, centrados mesmo nas peças compridas.
  final points = switch (item.category) {
    DecorCategory.living => [10, 40, 44, 14, 10, 20, 24],
    DecorCategory.kitchen => [0, 20, 22, 2, 0, 2, 24, 44],
    DecorCategory.bedroom => [0, 40, 30, 34, 44, 4, 0, 10, 14],
    DecorCategory.bathroom => [2, 31, 42, 33, 2],
    DecorCategory.laundry => [1, 3, 14, 34, 43, 41, 30, 10, 1, 12, 22, 32],
    DecorCategory.office => [0, 4, 34, 30, 0, 30, 32, 42, 41, 43],
    DecorCategory.decor => [2, 13, 24, 33, 42, 31, 20, 11, 2],
    DecorCategory.plants => [42, 22, 20, 10, 22, 13, 4, 14, 22],
    DecorCategory.garage => [40, 10, 2, 14, 44, 40, 30, 34],
    DecorCategory.warehouse => [0, 4, 44, 40, 0, 2, 22, 24, 20],
  };
  Offset point(int n) =>
      box.center + Offset(n % 10 - 2.0, n ~/ 10 - 2.0) * (cell * .13);
  canvas.drawPath(Path()..addPolygon(points.map(point).toList(), false), pen);
}

/// Desenha [object] no sítio dele, já rodado à volta do centro.
void paintDecorObject(
  Canvas canvas,
  DecorObject object,
  DecorRoom room,
  double cell, {
  required Color ink,
}) {
  final item = object.piece!;
  final center = decorSpotRect(room.spotOf(object), cell).center;
  canvas
    ..save()
    ..translate(center.dx, center.dy)
    ..rotate(object.rotation * math.pi / 180)
    ..translate(-item.width * cell / 2, -item.height * cell / 2);
  _paintPiece(
    canvas,
    item,
    cell: cell,
    ink: ink,
    rotation: object.rotation,
    colors: object.paint,
    plant: object.plant ?? PlantState.fresh,
    pebbles: object.pebbles,
  );
  canvas.restore();
}

/// Contorno tracejado à volta de [rect].
void paintDashedOutline(
  Canvas canvas,
  Rect rect,
  Color color, {
  double width = 2,
}) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;
  final outline = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        rect.deflate(width / 2),
        const Radius.circular(5),
      ),
    );
  for (final metric in outline.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += 9) {
      canvas.drawPath(metric.extractPath(at, at + 4.5), paint);
    }
  }
}

/// Um `error_outline` num disco claro, no canto de [rect].
void paintDecorWarning(Canvas canvas, Rect rect, Color color, Color backdrop) {
  const icon = Icons.error_outline;
  final side = math.min(18.0, math.max(12.0, rect.shortestSide * 0.6));
  final center = rect.topRight.translate(-side / 2 - 1, side / 2 + 1);
  canvas.drawCircle(center, side / 2, Paint()..color = backdrop);
  final painter = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        fontSize: side,
        height: 1,
        color: color,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
  painter.dispose();
}

/// Objetos de uma divisão. Os que deixaram de caber ficam desenhados, com
/// contorno tracejado e aviso, até alguém os mover ou retirar.
class DecorObjectsPainter extends CustomPainter {
  DecorObjectsPainter({
    required this.decoration,
    required this.room,
    required this.cell,
    required this.onDark,
    required this.ground,
    this.origin = Offset.zero,
  }) : super(repaint: DecorArt.instance);

  final ZoneDecoration decoration;
  final DecorRoom room;
  final double cell;

  /// O chão da divisão é escuro?
  final bool onDark;

  /// Cores dos avisos por cima deste chão, no tema em uso.
  final LuminaPalette ground;

  /// Onde começa a grelha da divisão nesta tela.
  final Offset origin;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(origin.dx, origin.dy);
    final objects = decoration.drawable;
    final ink = decorInk(onDark: onDark);
    for (final object in objects) {
      paintDecorObject(canvas, object, room, cell, ink: ink);
    }
    final whole = Rect.fromLTWH(0, 0, room.width * cell, room.height * cell);
    for (final object in objects) {
      if (room.issueOf(object, objects) == null) continue;
      final rect = decorSpotRect(
        room.spotOf(object),
        cell,
      ).intersect(whole.deflate(2.5));
      final color = ground.scheme.error;
      paintDashedOutline(canvas, rect, color);
      paintDecorWarning(canvas, rect, color, ground.groundHalo);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(DecorObjectsPainter old) =>
      !old.decoration.looksLike(decoration) ||
      !listEquals(
        old.decoration.objects.map((o) => o.metadata).toList(),
        decoration.objects.map((o) => o.metadata).toList(),
      ) ||
      old.room.width != room.width ||
      old.room.height != room.height ||
      old.cell != cell ||
      old.onDark != onDark ||
      old.ground != ground ||
      old.origin != origin;
}

/// Miniatura de um objeto num quadrado de [size], sobre marfim nos dois temas.
class DecorItemThumbnail extends StatelessWidget {
  const DecorItemThumbnail(
    this.item, {
    super.key,
    this.size = 64,
    this.colors = const {},
    this.plant = PlantState.best,
    this.pebbles = false,
  });

  /// Um objeto já colocado, com as cores e o estado dele.
  DecorItemThumbnail.of(DecorObject object, {super.key, this.size = 64})
    : item = object.piece!,
      colors = object.paint,
      plant = object.plant ?? PlantState.fresh,
      pebbles = object.pebbles;

  final DecorPiece item;
  final Map<DecorPart, DecorColor> colors;
  final PlantState plant;
  final bool pebbles;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: LuminaTokens.marfim,
      borderRadius: BorderRadius.circular(size < 48 ? 8 : LuminaRadius.sm),
    ),
    child: CustomPaint(
      painter: _ThumbnailPainter(item, colors, plant, pebbles),
    ),
  );
}

class _ThumbnailPainter extends CustomPainter {
  _ThumbnailPainter(this.item, this.colors, this.plant, this.pebbles)
    : super(repaint: DecorArt.instance);

  final DecorPiece item;
  final Map<DecorPart, DecorColor> colors;
  final PlantState plant;
  final bool pebbles;

  @override
  void paint(Canvas canvas, Size size) {
    final inner = size.shortestSide * 0.94;
    // Uma cadeira não enche a miniatura toda, para se ver que é mais pequena.
    final cells = math.max(1.35, math.max(item.width, item.height));
    final cell = inner / cells;
    canvas
      ..save()
      ..translate(
        (size.width - item.width * cell) / 2,
        (size.height - item.height * cell) / 2,
      );
    _paintPiece(
      canvas,
      item,
      cell: cell,
      ink: LuminaTokens.azulPetroleo,
      colors: colors,
      plant: plant,
      pebbles: pebbles,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ThumbnailPainter old) =>
      old.item != item ||
      old.plant != plant ||
      old.pebbles != pebbles ||
      !mapEquals(old.colors, colors);
}
