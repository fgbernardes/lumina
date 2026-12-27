import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/lumina_tokens.dart';
import '../../../domain/models/zone_decoration.dart';

const _ivory = LuminaTokens.marfim;
const _turquoise = LuminaTokens.turquesa;
const _green = LuminaTokens.verdeProfundo;
const _ink = LuminaTokens.azulPetroleo;
const _amber = LuminaTokens.ambar;
const _lavender = LuminaTokens.lavanda;
const _woodLight = Color(0xFFFBD3A6);
const _wood = Color(0xFFFDC485);
const _woodMid = Color(0xFFD8A264);
const _woodDark = Color(0xFFA8875B);
const _metal = Color(0xFF909F9E);
const _metalLight = Color(0xFFB5BEBB);
const _water = Color(0xFF6FD7C7);
const _leaf = Color(0xFF009583);
const _lavenderSoft = Color(0xFFC8B9EA);
const _amberSoft = Color(0xFFFDCA93);
const _inkSoft = Color(0xFF5A6B6D);

/// Desenha [item] visto de cima, na rotação 0 (frente em baixo), com o canto
/// de cima à esquerda na origem e [cell] dp por célula.
///
/// [ink] é a cor do contorno. [rotation] só serve para a sombra cair sempre
/// para baixo no ecrã: quem chama é que roda a tela.
void paintDecorItem(
  Canvas canvas,
  DecorItem item, {
  required double cell,
  required Color ink,
  int rotation = 0,
}) {
  if (cell <= 0) return;
  canvas.save();
  canvas.scale(cell / 100);
  _paintItem(_Pen(canvas, ink, 100 / cell, rotation), item);
  canvas.restore();
}

/// Lápis numa folha em que cada célula mede 100 de lado.
class _Pen {
  _Pen(this.canvas, this.ink, this.dp, int rotation)
    : _shadow = switch (rotation % 360) {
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

void _paintItem(_Pen p, DecorItem item) {
  switch (item) {
    case DecorItem.sofa:
      p.box(6, 8, 294, 52, 18, _green);
      p.box(6, 22, 46, 94, 16, _green);
      p.box(254, 22, 294, 94, 16, _green);
      p.box(42, 34, 258, 92, 12, _turquoise, shadow: false);
      p.seam(150, 38, 150, 88);
      p.patch(54, 26, 94, 58, 10, _amber);
      p.patch(206, 26, 246, 58, 10, _lavender);
    case DecorItem.armchair:
      p.box(8, 8, 92, 50, 18, _lavenderSoft);
      p.box(8, 22, 30, 92, 11, _lavenderSoft);
      p.box(70, 22, 92, 92, 11, _lavenderSoft);
      p.box(27, 34, 73, 90, 10, _lavender, shadow: false);
      p.patch(36, 26, 64, 50, 8, _amber);
    case DecorItem.coffeeTable:
      p.box(8, 14, 192, 86, 26, _woodLight);
      p.patch(38, 34, 88, 68, 6, _turquoise);
      p.stroke(48, 40, 48, 62, 4, _green);
      p.spot(144, 50, 18, _amber);
      p.spot(144, 50, 10, _amberSoft);
    case DecorItem.tvStand:
      p.box(6, 34, 194, 92, 10, _woodMid);
      p.seam(68, 66, 68, 90);
      p.seam(132, 66, 132, 90);
      p.stroke(10, 66, 190, 66, 2, p.ink.withValues(alpha: 0.35));
      p.spot(58, 79, 5, _amber);
      p.spot(100, 79, 5, _amber);
      p.spot(142, 79, 5, _amber);
      p.box(26, 12, 174, 40, 8, _ink);
      p.patch(38, 18, 162, 25, 3, _water);
    case DecorItem.bookshelf:
      p.box(6, 12, 194, 88, 8, _woodMid);
      p.patch(18, 24, 182, 76, 4, _woodDark);
      var x = 24.0;
      for (final (width, color) in const [
        (14.0, _turquoise),
        (11.0, _amber),
        (15.0, _lavender),
        (11.0, _green),
        (14.0, _amber),
        (12.0, _turquoise),
        (14.0, _lavender),
      ]) {
        p.patch(x, 28, x + width, 72, 3, color);
        x += width + 2;
      }
      p.spot(158, 50, 18, _ivory);
      _leaves(p, 158, 50, 14, 5);
    case DecorItem.rugRound:
      // Sem sombra: está no chão.
      final outer = Path()
        ..addOval(Rect.fromCircle(center: const Offset(100, 100), radius: 92));
      p.body(outer, _amber, shadow: false);
      p.spot(100, 100, 74, _ivory);
      p.spot(100, 100, 56, _turquoise);
      p.spot(100, 100, 36, _ivory);
      p.spot(100, 100, 18, _amber);
    case DecorItem.diningTable:
      for (final (x, y) in const [
        (62.0, 28.0),
        (138.0, 28.0),
        (62.0, 172.0),
        (138.0, 172.0),
      ]) {
        p.box(x - 26, y - 22, x + 26, y + 22, 12, _lavender);
      }
      p.box(16, 40, 184, 160, 28, _wood);
      p.spot(100, 100, 24, _ivory);
      p.spot(100, 100, 13, _amber);
      p.spot(62, 72, 13, _ivory);
      p.spot(138, 72, 13, _ivory);
      p.spot(62, 128, 13, _ivory);
      p.spot(138, 128, 13, _ivory);
    case DecorItem.chair:
      p.box(18, 24, 82, 90, 14, _woodLight);
      p.box(14, 10, 86, 34, 11, _woodMid);
      p.patch(29, 42, 71, 80, 10, _turquoise);
    case DecorItem.stove:
      p.box(8, 8, 92, 92, 10, _ivory);
      for (final (x, y) in const [
        (32.0, 28.0),
        (68.0, 28.0),
        (32.0, 58.0),
        (68.0, 58.0),
      ]) {
        p.spot(x, y, 13, _ink);
        p.ring(x, y, 7, 3, _inkSoft);
      }
      p.stroke(10, 76, 90, 76, 2, _ink.withValues(alpha: 0.4));
      for (final x in const [24.0, 41.0, 59.0, 76.0]) {
        p.spot(x, 84, 4.5, _green);
      }
    case DecorItem.counter:
      p.box(6, 10, 194, 92, 8, _metalLight);
      p.patch(10, 74, 190, 88, 4, _turquoise);
      p.seam(68, 76, 68, 88);
      p.seam(132, 76, 132, 88);
      p.patch(28, 24, 86, 60, 7, _woodLight);
      p.spot(40, 42, 4, _woodDark);
      p.spot(144, 42, 21, _amber);
      p.spot(137, 37, 8, _leaf);
      p.spot(151, 40, 8, _lavender);
      p.spot(143, 50, 8, _ivory);
    case DecorItem.sinkKitchen:
      p.box(8, 8, 92, 92, 10, _metalLight);
      p.box(22, 32, 78, 82, 14, _water, shadow: false);
      p.spot(50, 62, 5, _ink);
      p.stroke(50, 18, 50, 42, 9, _metal);
      p.spot(50, 18, 9, _metal);
    case DecorItem.fridge:
      p.box(12, 8, 88, 92, 12, _turquoise);
      p.seam(14, 38, 86, 38);
      p.stroke(26, 20, 26, 30, 6, _ivory);
      p.stroke(26, 48, 26, 72, 6, _ivory);
      p.patch(58, 50, 74, 66, 4, _amber);
    case DecorItem.dishwasher:
      p.box(8, 8, 92, 92, 10, _ivory);
      p.patch(18, 18, 82, 62, 8, _metalLight);
      for (final y in const [28.0, 40.0, 52.0]) {
        p.stroke(27, y, 73, y, 3.5, _ivory);
      }
      p.patch(12, 72, 88, 88, 5, _metal);
      p.spot(28, 80, 4.5, _amber);
      p.spot(42, 80, 4.5, _amber);
      p.stroke(58, 80, 78, 80, 5, _ivory);
    case DecorItem.bedDouble:
      p.box(10, 20, 190, 292, 18, _woodMid);
      p.box(6, 8, 194, 40, 14, _green);
      p.patch(20, 40, 180, 280, 12, _ivory);
      p.box(28, 50, 94, 96, 14, _lavender, shadow: false);
      p.box(106, 50, 172, 96, 14, _lavender, shadow: false);
      p.box(18, 116, 182, 284, 16, _turquoise, shadow: false);
      p.patch(20, 118, 180, 144, 10, _water);
    case DecorItem.bedSingle:
      p.box(10, 18, 90, 192, 14, _woodMid);
      p.box(6, 8, 94, 34, 12, _green);
      p.patch(17, 34, 83, 184, 9, _ivory);
      p.box(24, 42, 76, 74, 11, _lavender, shadow: false);
      p.box(16, 88, 84, 186, 12, _amber, shadow: false);
      p.patch(18, 90, 82, 108, 8, _amberSoft);
    case DecorItem.nightstand:
      p.box(12, 12, 88, 88, 12, _wood);
      p.seam(16, 70, 84, 70);
      p.stroke(43, 79, 57, 79, 5, _woodDark);
      p.spot(50, 42, 21, _amber);
      p.spot(50, 42, 11, _ivory);
    case DecorItem.wardrobe:
      p.box(6, 10, 194, 90, 10, _turquoise);
      p.patch(10, 14, 190, 32, 6, _green);
      p.seam(100, 34, 100, 88);
      p.stroke(88, 52, 88, 70, 6, _amber);
      p.stroke(112, 52, 112, 70, 6, _amber);
    case DecorItem.bathtub:
      p.box(6, 10, 194, 90, 38, _ivory);
      p.box(24, 24, 178, 76, 26, _water, shadow: false);
      p.stroke(12, 50, 38, 50, 9, _metal);
      p.spot(16, 38, 5, _metal);
      p.spot(16, 62, 5, _metal);
      p.spot(140, 42, 7, _ivory);
      p.spot(154, 53, 5, _ivory);
      p.spot(130, 57, 4, _ivory);
    case DecorItem.shower:
      p.box(8, 8, 92, 92, 10, _ivory);
      p.curve(
        Path()
          ..moveTo(16, 84)
          ..lineTo(84, 84)
          ..lineTo(84, 16),
        8,
        _turquoise,
      );
      p.spot(58, 60, 7, _metal);
      p.spot(58, 60, 3, _ink);
      p.stroke(16, 16, 32, 32, 7, _metal);
      p.spot(35, 35, 15, _metalLight);
      p.ring(35, 35, 15, 2.5, _metal);
      for (final (x, y) in const [(30.0, 32.0), (40.0, 32.0), (35.0, 41.0)]) {
        p.spot(x, y, 2.5, _ink);
      }
    case DecorItem.toilet:
      p.box(18, 8, 82, 36, 10, _ivory);
      p.body(Path()..addOval(const Rect.fromLTRB(22, 30, 78, 94)), _ivory);
      p.oval(50, 64, 32, 40, _water);
      p.spot(50, 21, 5, _metal);
    case DecorItem.basin:
      p.box(8, 12, 92, 90, 12, _turquoise);
      p.body(
        Path()..addOval(const Rect.fromLTRB(18, 28, 82, 80)),
        _ivory,
        shadow: false,
      );
      p.oval(50, 56, 44, 32, _water);
      p.stroke(50, 20, 50, 42, 8, _metal);
    case DecorItem.washer:
      p.box(8, 8, 92, 92, 10, _ivory);
      p.patch(14, 14, 86, 28, 5, _metalLight);
      p.spot(24, 21, 4.5, _green);
      p.stroke(56, 21, 76, 21, 5, _amber);
      p.spot(50, 60, 27, _turquoise);
      p.ring(50, 60, 27, 2.5, _green);
      p.spot(50, 60, 17, _water);
      p.stroke(42, 55, 48, 50, 4, _ivory);
    case DecorItem.laundryBasket:
      p.disc(50, 50, 41, _woodLight);
      for (var i = 0; i < 16; i++) {
        final angle = i * math.pi / 8;
        p.stroke(
          50 + 32 * math.cos(angle),
          50 + 32 * math.sin(angle),
          50 + 38 * math.cos(angle),
          50 + 38 * math.sin(angle),
          4,
          _woodDark,
        );
      }
      p.spot(50, 50, 28, _woodDark);
      p.patch(27, 30, 55, 56, 10, _turquoise);
      p.patch(44, 28, 74, 54, 11, _lavender);
      p.patch(33, 48, 67, 74, 11, _amber);
    case DecorItem.desk:
      p.box(6, 12, 194, 90, 10, _wood);
      p.box(58, 18, 142, 34, 6, _ink, shadow: false);
      p.stroke(100, 36, 100, 44, 8, _inkSoft);
      p.patch(66, 54, 122, 76, 5, _metalLight);
      p.stroke(74, 61, 114, 61, 3, _inkSoft);
      p.stroke(74, 69, 114, 69, 3, _inkSoft);
      p.spot(134, 66, 6, _ivory);
      p.patch(20, 42, 50, 78, 4, _lavender);
      p.stroke(26, 46, 26, 74, 3, _ink);
      p.spot(168, 34, 12, _amber);
    case DecorItem.officeChair:
      for (var i = 0; i < 5; i++) {
        final angle = math.pi / 2 + i * 2 * math.pi / 5;
        final x = 50 + 38 * math.cos(angle);
        final y = 53 + 38 * math.sin(angle);
        p.stroke(50, 53, x, y, 8, _inkSoft);
        p.spot(x, y, 6, p.ink);
      }
      p.disc(50, 55, 29, _turquoise);
      p.box(20, 10, 80, 32, 11, _green);
    case DecorItem.filingCabinet:
      p.box(12, 8, 88, 92, 8, _metal);
      p.seam(14, 36, 86, 36);
      p.seam(14, 64, 86, 64);
      for (final y in const [22.0, 50.0, 78.0]) {
        p.stroke(38, y, 62, y, 7, _ivory);
      }
    case DecorItem.plantPot:
      _leaves(p, 50, 50, 40, 6, outlined: true);
      p.disc(50, 50, 15, _amber);
      p.spot(50, 50, 7, _woodDark);
    case DecorItem.floorLamp:
      p.disc(50, 50, 40, _amber);
      p.spot(50, 50, 27, _amberSoft);
      p.spot(50, 50, 12, _ivory);
    case DecorItem.planter:
      p.box(6, 18, 194, 86, 12, _woodMid);
      p.patch(16, 28, 184, 76, 8, _woodDark);
      for (final (x, flower) in const [
        (44.0, _lavender),
        (100.0, _amber),
        (156.0, _lavender),
      ]) {
        _leaves(p, x, 52, 27, 6);
        p.spot(x, 52, 9, flower);
        p.spot(x, 52, 4, _ivory);
      }
    case DecorItem.coatRack:
      p.disc(50, 50, 24, _woodMid);
      for (final (dx, dy) in const [
        (0.0, -1.0),
        (1.0, 0.0),
        (0.0, 1.0),
        (-1.0, 0.0),
      ]) {
        p.stroke(50, 50, 50 + 38 * dx, 50 + 38 * dy, 7, p.ink);
        p.spot(50 + 39 * dx, 50 + 39 * dy, 6, p.ink);
      }
      p.spot(50, 50, 9, _woodLight);
      p.body(
        Path()
          ..moveTo(64, 34)
          ..quadraticBezierTo(80, 26, 92, 36)
          ..lineTo(90, 66)
          ..quadraticBezierTo(78, 74, 64, 66)
          ..close(),
        _lavender,
      );
    case DecorItem.car:
      for (final (x, y) in const [
        (18.0, 66.0),
        (182.0, 66.0),
        (18.0, 228.0),
        (182.0, 228.0),
      ]) {
        p.patch(x - 10, y - 26, x + 10, y + 26, 8, p.ink);
      }
      p.box(18, 10, 182, 290, 46, _turquoise);
      p.box(40, 78, 160, 214, 26, _green, shadow: false);
      p.patch(50, 86, 150, 112, 10, _water);
      p.patch(46, 172, 154, 208, 14, _water);
      p.patch(52, 120, 148, 164, 8, _turquoise);
      p.oval(52, 272, 30, 17, _amber);
      p.oval(148, 272, 30, 17, _amber);
      p.stroke(48, 24, 66, 21, 7, _lavender);
      p.stroke(134, 21, 152, 24, 7, _lavender);
      p.stroke(84, 278, 116, 278, 5, _ivory);
    case DecorItem.workbench:
      p.box(6, 32, 194, 92, 8, _wood);
      p.box(6, 10, 194, 40, 8, _green);
      p.stroke(28, 25, 52, 25, 6, _amber);
      p.stroke(76, 25, 98, 25, 6, _metalLight);
      p.spot(76, 25, 6, _metalLight);
      p.stroke(122, 25, 140, 25, 6, _lavender);
      p.stroke(160, 19, 160, 31, 6, _amber);
      p.stroke(172, 19, 172, 31, 6, _ivory);
      p.patch(24, 56, 56, 80, 5, _metal);
      p.seam(40, 58, 40, 78);
      p.stroke(96, 72, 138, 62, 7, _woodDark);
      p.stroke(134, 54, 142, 72, 10, _inkSoft);
    case DecorItem.toolbox:
      p.box(8, 20, 92, 84, 10, _green);
      p.patch(13, 25, 87, 53, 7, _turquoise);
      p.box(28, 34, 72, 48, 7, _amber, shadow: false);
      p.patch(43, 58, 57, 70, 3, _metalLight);
    case DecorItem.bicycle:
      for (final y in const [44.0, 156.0]) {
        p.body(
          Path()..addOval(
            Rect.fromCenter(center: Offset(50, y), width: 22, height: 76),
          ),
          _ivory,
        );
        p.stroke(50, y - 26, 50, y + 26, 3, p.ink);
      }
      p.stroke(50, 46, 50, 152, 11, p.ink);
      p.stroke(50, 46, 50, 152, 7, _turquoise);
      p.stroke(22, 50, 78, 50, 10, p.ink);
      p.stroke(22, 50, 78, 50, 5, _green);
      p.box(30, 10, 70, 36, 8, _amber);
      p.box(38, 112, 62, 146, 11, _inkSoft);
      p.stroke(34, 98, 66, 98, 7, _metal);
    case DecorItem.metalShelf:
      p.box(6, 12, 194, 88, 5, _metal);
      p.patch(16, 22, 184, 78, 3, _metalLight);
      p.box(26, 28, 76, 72, 4, _woodLight, shadow: false);
      p.stroke(51, 30, 51, 70, 5, _amber);
      p.box(84, 32, 122, 72, 4, _turquoise, shadow: false);
      p.box(130, 28, 174, 72, 4, _woodLight, shadow: false);
      p.stroke(152, 30, 152, 70, 5, _amber);
      for (final (x, y) in const [
        (12.0, 18.0),
        (188.0, 18.0),
        (12.0, 82.0),
        (188.0, 82.0),
      ]) {
        p.patch(x - 7, y - 7, x + 7, y + 7, 3, _green);
      }
    case DecorItem.metalCabinet:
      p.box(6, 10, 194, 90, 8, _green);
      p.seam(100, 14, 100, 86);
      for (final y in const [28.0, 40.0]) {
        p.stroke(24, y, 78, y, 5, _turquoise);
        p.stroke(122, y, 176, y, 5, _turquoise);
      }
      p.stroke(88, 56, 88, 72, 6, _amber);
      p.stroke(112, 56, 112, 72, 6, _amber);
    case DecorItem.pallet:
      p.box(8, 8, 192, 192, 6, _woodMid);
      for (var i = 0; i < 5; i++) {
        final top = 15.0 + i * 35;
        p.patch(13, top, 187, top + 25, 4, _woodLight);
      }
      p.box(26, 28, 124, 126, 6, _wood);
      p.stroke(75, 32, 75, 122, 12, _amber);
      p.box(104, 104, 174, 174, 6, _turquoise);
      p.stroke(108, 139, 170, 139, 6, _water);
    case DecorItem.handTruck:
      p.stroke(26, 22, 26, 120, 13, p.ink);
      p.stroke(74, 22, 74, 120, 13, p.ink);
      p.stroke(26, 22, 74, 22, 15, p.ink);
      p.stroke(26, 22, 26, 120, 7, _metalLight);
      p.stroke(74, 22, 74, 120, 7, _metalLight);
      p.stroke(26, 22, 74, 22, 8, _green);
      p.patch(8, 146, 24, 184, 7, p.ink);
      p.patch(76, 146, 92, 184, 7, p.ink);
      p.box(16, 74, 84, 190, 9, _turquoise);
      p.box(25, 88, 75, 160, 6, _woodLight, shadow: false);
      p.stroke(50, 92, 50, 156, 6, _amber);
  }
}

/// Tufo de folhas visto de cima, à volta de um ponto.
void _leaves(
  _Pen p,
  double x,
  double y,
  double length,
  int count, {
  bool outlined = false,
}) {
  final leaf = Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(length * 0.45, -length * 0.42, length, 0)
    ..quadraticBezierTo(length * 0.45, length * 0.42, 0, 0);
  for (var i = 0; i < count; i++) {
    final angle = -math.pi / 2 + i * 2 * math.pi / count;
    final turned = leaf.transform(
      (Matrix4.translationValues(x, y, 0)..rotateZ(angle)).storage,
    );
    final color = i.isEven ? _green : _leaf;
    if (outlined) {
      p.body(turned, color);
    } else {
      p.canvas.drawPath(turned, Paint()..color = color);
    }
  }
}
