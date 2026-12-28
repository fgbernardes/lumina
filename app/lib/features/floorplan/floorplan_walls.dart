import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/lumina_tokens.dart';
import '../../domain/models/floorplan.dart';

/// Troço de parede ao longo de um eixo, em dp.
typedef _Run = ({double from, double to});

/// Divisórias entre divisões, com pequenas aberturas de porta.
///
/// Cada divisão com cor escolhida pinta só o seu lado: metade da espessura da
/// divisória e, na parede exterior, a metade de dentro.
class FloorplanWallsPainter extends CustomPainter {
  const FloorplanWallsPainter({
    required this.plan,
    required this.zones,
    required this.cell,
    required this.wallColor,
    this.colors = const {},
  });

  final Floorplan plan;
  final List<Zone> zones;
  final double cell;
  final Color wallColor;

  /// Cor escolhida, por id da divisão.
  final Map<String, Color> colors;

  static const _thickness = 2.6;

  /// Espessura da parede exterior, desenhada à volta desta tela.
  static const _outer = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final wall = _pen(wallColor);
    for (final z in zones) {
      for (final run in _wallsRight(z)) {
        final x = (z.x + z.width) * cell;
        canvas.drawLine(Offset(x, run.from), Offset(x, run.to), wall);
      }
      for (final run in _wallsBelow(z)) {
        final y = (z.y + z.height) * cell;
        canvas.drawLine(Offset(run.from, y), Offset(run.to, y), wall);
      }
    }
    for (final z in zones) {
      if (colors[z.id] case final color?) _paintOwnSide(canvas, size, z, color);
    }
  }

  static Paint _pen(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = _thickness
    ..strokeCap = StrokeCap.round;

  /// Divisória à direita de [z], quando não encosta à parede exterior.
  List<_Run> _wallsRight(Zone z) => z.x + z.width < plan.gridCols
      ? _withDoor(z.y * cell, (z.y + z.height) * cell)
      : const [];

  /// Divisória por baixo de [z], quando não encosta à parede exterior.
  List<_Run> _wallsBelow(Zone z) => z.y + z.height < plan.gridRows
      ? _withDoor(z.x * cell, (z.x + z.width) * cell)
      : const [];

  List<_Run> _withDoor(double start, double end) {
    final gap = (cell * 0.42).clamp(10.0, 22.0);
    if (end - start <= gap + 12) return [(from: start + 2, to: end - 2)];
    final middle = (start + end) / 2;
    return [
      (from: start + 2, to: middle - gap / 2),
      (from: middle + gap / 2, to: end - 2),
    ];
  }

  void _paintOwnSide(Canvas canvas, Size size, Zone z, Color color) {
    final left = z.x * cell;
    final top = z.y * cell;
    final right = (z.x + z.width) * cell;
    final bottom = (z.y + z.height) * cell;
    final pen = _pen(color);

    // Só se pinta do lado de dentro da linha da grelha.
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(left, top, right, bottom));
    void upright(double x, Iterable<_Run> runs) {
      for (final run in runs) {
        canvas.drawLine(Offset(x, run.from), Offset(x, run.to), pen);
      }
    }

    void across(double y, Iterable<_Run> runs) {
      for (final run in runs) {
        canvas.drawLine(Offset(run.from, y), Offset(run.to, y), pen);
      }
    }

    upright(right, _wallsRight(z));
    across(bottom, _wallsBelow(z));
    if (z.x > 0) {
      upright(
        left,
        _shared(top, bottom, [
          for (final n in zones)
            if (n.x + n.width == z.x)
              (n.y * cell, (n.y + n.height) * cell, _wallsRight(n)),
        ]),
      );
    }
    if (z.y > 0) {
      across(
        top,
        _shared(left, right, [
          for (final n in zones)
            if (n.y + n.height == z.y)
              (n.x * cell, (n.x + n.width) * cell, _wallsBelow(n)),
        ]),
      );
    }
    canvas.restore();

    _paintOuter(
      canvas,
      size,
      z,
      color,
      Rect.fromLTRB(left, top, right, bottom),
    );
  }

  /// Troços da parede da esquerda ou de cima, entre [start] e [end]. Encostada
  /// a uma vizinha, a parede (e a porta) é a dela; sem vizinha é corrida.
  List<_Run> _shared(
    double start,
    double end,
    List<(double, double, List<_Run>)> neighbours,
  ) {
    final touching = [
      for (final n in neighbours)
        if (n.$1 < end && n.$2 > start) n,
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final runs = <_Run>[];
    void add(double from, double to) {
      final a = math.max(from, start + 2);
      final b = math.min(to, end - 2);
      if (b > a) runs.add((from: a, to: b));
    }

    var at = start;
    for (final (from, to, walls) in touching) {
      if (from > at) add(at, from);
      for (final wall in walls) {
        add(wall.from, wall.to);
      }
      at = math.max(at, to);
    }
    if (at < end) add(at, end);
    return runs;
  }

  /// O troço da parede exterior encostado a [z], só na metade de dentro.
  void _paintOuter(Canvas canvas, Size size, Zone z, Color color, Rect rect) {
    final side = Rect.fromLTRB(
      z.x == 0 ? -_outer : rect.left,
      z.y == 0 ? -_outer : rect.top,
      z.x + z.width == plan.gridCols ? size.width + _outer : rect.right,
      z.y + z.height == plan.gridRows ? size.height + _outer : rect.bottom,
    );
    if (side == rect) return;
    const radius = LuminaRadius.md - _outer;
    final inner = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(radius),
    );
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(inner)
      ..addRRect(inner.inflate(_outer / 2));
    canvas
      ..save()
      ..clipRect(side)
      ..drawPath(ring, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(FloorplanWallsPainter old) =>
      old.zones != zones ||
      old.cell != cell ||
      old.wallColor != wallColor ||
      old.colors.length != colors.length ||
      colors.entries.any((c) => old.colors[c.key] != c.value);
}
