import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/lumina_tokens.dart';
import '../../../domain/models/decor_parts.dart';
import '../../../shared/recolor/recolor.dart';

/// Lápis numa folha em que cada célula mede 100 de lado.
class DecorPen {
  DecorPen(
    this.canvas,
    this.ink,
    this.dp,
    int rotation, {
    this.colors = const {},
    this.pebbles = false,
  }) : _shadow = switch (rotation % 360) {
         90 => Offset(dp, 0),
         180 => Offset(0, -dp),
         270 => Offset(-dp, 0),
         _ => Offset(0, dp),
       };

  final Canvas canvas;
  final Color ink;

  /// Quanto mede 1 dp nesta folha.
  final double dp;
  final Offset _shadow;

  /// Cor escolhida para cada parte (ADR-062).
  final Map<DecorPart, DecorColor> colors;

  /// Pedras brancas por cima da terra (ADR-065).
  final bool pebbles;

  /// A cor de um pedaço de [part], que de origem é [color]. Os vários tons da
  /// mesma parte mantêm a diferença entre si: [main] é o tom principal, o que
  /// fica com a cor escolhida tal e qual.
  Color tint(DecorPart part, Color color, {Color? main}) {
    final chosen = colors[part];
    if (chosen == null) return color;
    return Color(
      Recolor.argb(
        from: (main ?? color).toARGB32(),
        to: chosen.argb,
      ).apply(color.toARGB32()),
    );
  }

  Paint _fill(Color color) => Paint()..color = color;

  Paint _line(double width, Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// Peça principal: com sombra e contorno.
  void body(Path path, Color color, {bool shadow = true}) {
    if (shadow) {
      canvas.drawPath(
        path.shift(_shadow),
        _fill(LuminaTokens.azulPetroleo.withValues(alpha: 0.12)),
      );
    }
    canvas.drawPath(path, _fill(color));
    canvas.drawPath(path, _line(1.5 * dp, ink));
  }

  void box(
    double left,
    double top,
    double right,
    double bottom,
    double radius,
    Color color, {
    bool shadow = true,
  }) => body(
    Path()..addRRect(_rounded(left, top, right, bottom, radius)),
    color,
    shadow: shadow,
  );

  void disc(double x, double y, double radius, Color color) => body(
    Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: radius)),
    color,
  );

  /// Pormenor sem contorno.
  void spot(double x, double y, double radius, Color color) =>
      canvas.drawCircle(Offset(x, y), radius, _fill(color));

  void patch(
    double left,
    double top,
    double right,
    double bottom,
    double radius,
    Color color,
  ) => canvas.drawRRect(
    _rounded(left, top, right, bottom, radius),
    _fill(color),
  );

  void oval(double x, double y, double width, double height, Color color) =>
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: width, height: height),
        _fill(color),
      );

  void stroke(
    double x1,
    double y1,
    double x2,
    double y2,
    double width,
    Color color,
  ) => canvas.drawLine(Offset(x1, y1), Offset(x2, y2), _line(width, color));

  /// Junta fina: portas, gavetas, tábuas.
  void seam(double x1, double y1, double x2, double y2) =>
      stroke(x1, y1, x2, y2, math.max(dp, 2), ink.withValues(alpha: 0.55));

  void ring(double x, double y, double radius, double width, Color color) =>
      canvas.drawCircle(Offset(x, y), radius, _line(width, color));

  void curve(Path path, double width, Color color) =>
      canvas.drawPath(path, _line(width, color));

  static RRect _rounded(
    double l,
    double t,
    double r,
    double b,
    double radius,
  ) => RRect.fromLTRBR(l, t, r, b, Radius.circular(radius));
}
