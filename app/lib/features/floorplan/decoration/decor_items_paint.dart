import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/lumina_tokens.dart';
import '../../../domain/models/decor_parts.dart';
import '../../../domain/models/plant.dart';
import '../../../domain/models/zone_decoration.dart';
import 'decor_art.dart';
import 'decor_pen.dart';
import 'decor_plants_paint.dart';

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
/// para baixo no ecrã: quem chama é que roda a tela. [colors] pinta as partes
/// escolhidas, [plant] diz como está uma planta e [pebbles] se tem pedras
/// brancas por cima da terra.
void paintDecorItem(
  Canvas canvas,
  DecorItem item, {
  required double cell,
  required Color ink,
  int rotation = 0,
  Map<DecorPart, DecorColor> colors = const {},
  PlantState plant = PlantState.best,
  bool pebbles = false,
}) {
  if (cell <= 0) return;
  final art = DecorArt.instance.imageFor(
    item,
    colors: colors,
    plant: plant,
    pebbles: pebbles,
  );
  if (art != null) {
    _paintArt(canvas, item, art, cell, plant);
    return;
  }
  canvas.save();
  canvas.scale(cell / 100);
  _paintItem(
    DecorPen(
      canvas,
      ink,
      100 / cell,
      rotation,
      colors: colors,
      pebbles: pebbles,
    ),
    item,
    plant,
  );
  canvas.restore();
}

/// A imagem ilustrada, inteira e ao centro da caixa do objeto.
void _paintArt(
  Canvas canvas,
  DecorItem item,
  ui.Image art,
  double cell,
  PlantState plant,
) {
  final box = Size(item.width * cell, item.height * cell);
  final size = Size(art.width.toDouble(), art.height.toDouble());
  final scale =
      math.min(box.width / size.width, box.height / size.height) *
      (item.isPlant ? plantScale(plant.size) : 1);
  canvas.drawImageRect(
    art,
    Offset.zero & size,
    Rect.fromCenter(
      center: box.center(Offset.zero),
      width: size.width * scale,
      height: size.height * scale,
    ),
    Paint()..filterQuality = FilterQuality.medium,
  );
}

void _paintItem(DecorPen p, DecorItem item, PlantState plant) {
  switch (item) {
    case DecorItem.sofa:
      p.box(
        6,
        8,
        294,
        52,
        18,
        p.tint(DecorPart.fabric, _green, main: _turquoise),
      );
      p.box(
        6,
        22,
        46,
        94,
        16,
        p.tint(DecorPart.fabric, _green, main: _turquoise),
      );
      p.box(
        254,
        22,
        294,
        94,
        16,
        p.tint(DecorPart.fabric, _green, main: _turquoise),
      );
      p.box(
        42,
        34,
        258,
        92,
        12,
        p.tint(DecorPart.fabric, _turquoise),
        shadow: false,
      );
      p.seam(150, 38, 150, 88);
      p.patch(54, 26, 94, 58, 10, p.tint(DecorPart.cushions, _amber));
      p.patch(206, 26, 246, 58, 10, p.tint(DecorPart.cushions, _lavender));
    case DecorItem.armchair:
      p.box(
        8,
        8,
        92,
        50,
        18,
        p.tint(DecorPart.fabric, _lavenderSoft, main: _lavender),
      );
      p.box(
        8,
        22,
        30,
        92,
        11,
        p.tint(DecorPart.fabric, _lavenderSoft, main: _lavender),
      );
      p.box(
        70,
        22,
        92,
        92,
        11,
        p.tint(DecorPart.fabric, _lavenderSoft, main: _lavender),
      );
      p.box(
        27,
        34,
        73,
        90,
        10,
        p.tint(DecorPart.fabric, _lavender),
        shadow: false,
      );
      p.patch(36, 26, 64, 50, 8, p.tint(DecorPart.cushions, _amber));
    case DecorItem.coffeeTable:
      p.box(8, 14, 192, 86, 26, p.tint(DecorPart.wood, _woodLight));
      p.patch(38, 34, 88, 68, 6, _turquoise);
      p.stroke(48, 40, 48, 62, 4, _green);
      p.spot(144, 50, 18, _amber);
      p.spot(144, 50, 10, _amberSoft);
    case DecorItem.tvStand:
      p.box(6, 34, 194, 92, 10, p.tint(DecorPart.wood, _woodMid));
      p.seam(68, 66, 68, 90);
      p.seam(132, 66, 132, 90);
      p.stroke(10, 66, 190, 66, 2, p.ink.withValues(alpha: 0.35));
      p.spot(58, 79, 5, _amber);
      p.spot(100, 79, 5, _amber);
      p.spot(142, 79, 5, _amber);
      p.box(26, 12, 174, 40, 8, _ink);
      p.patch(38, 18, 162, 25, 3, _water);
    case DecorItem.bookshelf:
      p.box(6, 12, 194, 88, 8, p.tint(DecorPart.wood, _woodMid));
      p.patch(
        18,
        24,
        182,
        76,
        4,
        p.tint(DecorPart.wood, _woodDark, main: _woodMid),
      );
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
      paintTuft(p, 158, 50, 14, 5);
    case DecorItem.rugRound:
      // Sem sombra: está no chão.
      final outer = Path()
        ..addOval(Rect.fromCircle(center: const Offset(100, 100), radius: 92));
      p.body(outer, p.tint(DecorPart.fabric, _amber), shadow: false);
      p.spot(100, 100, 74, _ivory);
      p.spot(100, 100, 56, p.tint(DecorPart.accent, _turquoise));
      p.spot(100, 100, 36, _ivory);
      p.spot(100, 100, 18, p.tint(DecorPart.fabric, _amber));
    case DecorItem.diningTable:
      for (final (x, y) in const [
        (62.0, 28.0),
        (138.0, 28.0),
        (62.0, 172.0),
        (138.0, 172.0),
      ]) {
        p.box(
          x - 26,
          y - 22,
          x + 26,
          y + 22,
          12,
          p.tint(DecorPart.seat, _lavender),
        );
      }
      p.box(16, 40, 184, 160, 28, p.tint(DecorPart.wood, _wood));
      p.spot(100, 100, 24, _ivory);
      p.spot(100, 100, 13, _amber);
      p.spot(62, 72, 13, _ivory);
      p.spot(138, 72, 13, _ivory);
      p.spot(62, 128, 13, _ivory);
      p.spot(138, 128, 13, _ivory);
    case DecorItem.chair:
      p.box(
        18,
        24,
        82,
        90,
        14,
        p.tint(DecorPart.wood, _woodLight, main: _woodMid),
      );
      p.box(14, 10, 86, 34, 11, p.tint(DecorPart.wood, _woodMid));
      p.patch(29, 42, 71, 80, 10, p.tint(DecorPart.seat, _turquoise));
    case DecorItem.stove:
      p.box(8, 8, 92, 92, 10, p.tint(DecorPart.body, _ivory));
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
      p.patch(10, 74, 190, 88, 4, p.tint(DecorPart.body, _turquoise));
      p.seam(68, 76, 68, 88);
      p.seam(132, 76, 132, 88);
      p.patch(28, 24, 86, 60, 7, _woodLight);
      p.spot(40, 42, 4, _woodDark);
      p.spot(144, 42, 21, _amber);
      p.spot(137, 37, 8, _leaf);
      p.spot(151, 40, 8, _lavender);
      p.spot(143, 50, 8, _ivory);
    case DecorItem.sinkKitchen:
      p.box(8, 8, 92, 92, 10, p.tint(DecorPart.body, _metalLight));
      p.box(22, 32, 78, 82, 14, _water, shadow: false);
      p.spot(50, 62, 5, _ink);
      p.stroke(50, 18, 50, 42, 9, _metal);
      p.spot(50, 18, 9, _metal);
    case DecorItem.fridge:
      p.box(12, 8, 88, 92, 12, p.tint(DecorPart.body, _turquoise));
      p.seam(14, 38, 86, 38);
      p.stroke(26, 20, 26, 30, 6, _ivory);
      p.stroke(26, 48, 26, 72, 6, _ivory);
      p.patch(58, 50, 74, 66, 4, _amber);
    case DecorItem.dishwasher:
      p.box(8, 8, 92, 92, 10, p.tint(DecorPart.body, _ivory));
      p.patch(18, 18, 82, 62, 8, _metalLight);
      for (final y in const [28.0, 40.0, 52.0]) {
        p.stroke(27, y, 73, y, 3.5, _ivory);
      }
      p.patch(12, 72, 88, 88, 5, _metal);
      p.spot(28, 80, 4.5, _amber);
      p.spot(42, 80, 4.5, _amber);
      p.stroke(58, 80, 78, 80, 5, _ivory);
    case DecorItem.bedDouble:
      p.box(10, 20, 190, 292, 18, p.tint(DecorPart.wood, _woodMid));
      p.box(6, 8, 194, 40, 14, p.tint(DecorPart.headboard, _green));
      p.patch(20, 40, 180, 280, 12, _ivory);
      p.box(
        28,
        50,
        94,
        96,
        14,
        p.tint(DecorPart.cushions, _lavender),
        shadow: false,
      );
      p.box(
        106,
        50,
        172,
        96,
        14,
        p.tint(DecorPart.cushions, _lavender),
        shadow: false,
      );
      p.box(
        18,
        116,
        182,
        284,
        16,
        p.tint(DecorPart.fabric, _turquoise),
        shadow: false,
      );
      p.patch(
        20,
        118,
        180,
        144,
        10,
        p.tint(DecorPart.fabric, _water, main: _turquoise),
      );
    case DecorItem.bedSingle:
      p.box(10, 18, 90, 192, 14, p.tint(DecorPart.wood, _woodMid));
      p.box(6, 8, 94, 34, 12, p.tint(DecorPart.headboard, _green));
      p.patch(17, 34, 83, 184, 9, _ivory);
      p.box(
        24,
        42,
        76,
        74,
        11,
        p.tint(DecorPart.cushions, _lavender),
        shadow: false,
      );
      p.box(
        16,
        88,
        84,
        186,
        12,
        p.tint(DecorPart.fabric, _amber),
        shadow: false,
      );
      p.patch(
        18,
        90,
        82,
        108,
        8,
        p.tint(DecorPart.fabric, _amberSoft, main: _amber),
      );
    case DecorItem.nightstand:
      p.box(12, 12, 88, 88, 12, p.tint(DecorPart.wood, _wood));
      p.seam(16, 70, 84, 70);
      p.stroke(
        43,
        79,
        57,
        79,
        5,
        p.tint(DecorPart.wood, _woodDark, main: _wood),
      );
      p.spot(50, 42, 21, _amber);
      p.spot(50, 42, 11, _ivory);
    case DecorItem.wardrobe:
      p.box(6, 10, 194, 90, 10, p.tint(DecorPart.body, _turquoise));
      p.patch(
        10,
        14,
        190,
        32,
        6,
        p.tint(DecorPart.body, _green, main: _turquoise),
      );
      p.seam(100, 34, 100, 88);
      p.stroke(88, 52, 88, 70, 6, _amber);
      p.stroke(112, 52, 112, 70, 6, _amber);
    case DecorItem.bathtub:
      p.box(6, 10, 194, 90, 38, p.tint(DecorPart.body, _ivory));
      p.box(24, 24, 178, 76, 26, _water, shadow: false);
      p.stroke(12, 50, 38, 50, 9, _metal);
      p.spot(16, 38, 5, _metal);
      p.spot(16, 62, 5, _metal);
      p.spot(140, 42, 7, _ivory);
      p.spot(154, 53, 5, _ivory);
      p.spot(130, 57, 4, _ivory);
    case DecorItem.shower:
      p.box(8, 8, 92, 92, 10, p.tint(DecorPart.body, _ivory));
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
      p.box(18, 8, 82, 36, 10, p.tint(DecorPart.body, _ivory));
      p.body(
        Path()..addOval(const Rect.fromLTRB(22, 30, 78, 94)),
        p.tint(DecorPart.body, _ivory),
      );
      p.oval(50, 64, 32, 40, _water);
      p.spot(50, 21, 5, _metal);
    case DecorItem.basin:
      p.box(8, 12, 92, 90, 12, p.tint(DecorPart.body, _turquoise));
      p.body(
        Path()..addOval(const Rect.fromLTRB(18, 28, 82, 80)),
        _ivory,
        shadow: false,
      );
      p.oval(50, 56, 44, 32, _water);
      p.stroke(50, 20, 50, 42, 8, _metal);
    case DecorItem.washer:
      p.box(8, 8, 92, 92, 10, p.tint(DecorPart.body, _ivory));
      p.patch(14, 14, 86, 28, 5, _metalLight);
      p.spot(24, 21, 4.5, _green);
      p.stroke(56, 21, 76, 21, 5, _amber);
      p.spot(50, 60, 27, _turquoise);
      p.ring(50, 60, 27, 2.5, _green);
      p.spot(50, 60, 17, _water);
      p.stroke(42, 55, 48, 50, 4, _ivory);
    case DecorItem.laundryBasket:
      p.disc(50, 50, 41, p.tint(DecorPart.wood, _woodLight));
      for (var i = 0; i < 16; i++) {
        final angle = i * math.pi / 8;
        p.stroke(
          50 + 32 * math.cos(angle),
          50 + 32 * math.sin(angle),
          50 + 38 * math.cos(angle),
          50 + 38 * math.sin(angle),
          4,
          p.tint(DecorPart.wood, _woodDark, main: _woodLight),
        );
      }
      p.spot(50, 50, 28, p.tint(DecorPart.wood, _woodDark, main: _woodLight));
      p.patch(27, 30, 55, 56, 10, _turquoise);
      p.patch(44, 28, 74, 54, 11, _lavender);
      p.patch(33, 48, 67, 74, 11, _amber);
    case DecorItem.desk:
      p.box(6, 12, 194, 90, 10, p.tint(DecorPart.wood, _wood));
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
      p.disc(50, 55, 29, p.tint(DecorPart.seat, _turquoise));
      p.box(
        20,
        10,
        80,
        32,
        11,
        p.tint(DecorPart.seat, _green, main: _turquoise),
      );
    case DecorItem.filingCabinet:
      p.box(12, 8, 88, 92, 8, p.tint(DecorPart.body, _metal));
      p.seam(14, 36, 86, 36);
      p.seam(14, 64, 86, 64);
      for (final y in const [22.0, 50.0, 78.0]) {
        p.stroke(38, y, 62, y, 7, _ivory);
      }
    case DecorItem.floorLamp:
      p.disc(50, 50, 40, p.tint(DecorPart.fabric, _amber));
      p.spot(50, 50, 27, p.tint(DecorPart.fabric, _amberSoft, main: _amber));
      p.spot(50, 50, 12, _ivory);
    case DecorItem.coatRack:
      p.disc(50, 50, 24, p.tint(DecorPart.wood, _woodMid));
      for (final (dx, dy) in const [
        (0.0, -1.0),
        (1.0, 0.0),
        (0.0, 1.0),
        (-1.0, 0.0),
      ]) {
        p.stroke(50, 50, 50 + 38 * dx, 50 + 38 * dy, 7, p.ink);
        p.spot(50 + 39 * dx, 50 + 39 * dy, 6, p.ink);
      }
      p.spot(50, 50, 9, p.tint(DecorPart.wood, _woodLight, main: _woodMid));
      p.body(
        Path()
          ..moveTo(64, 34)
          ..quadraticBezierTo(80, 26, 92, 36)
          ..lineTo(90, 66)
          ..quadraticBezierTo(78, 74, 64, 66)
          ..close(),
        p.tint(DecorPart.fabric, _lavender),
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
      p.box(18, 10, 182, 290, 46, p.tint(DecorPart.body, _turquoise));
      p.box(
        40,
        78,
        160,
        214,
        26,
        p.tint(DecorPart.body, _green, main: _turquoise),
        shadow: false,
      );
      p.patch(50, 86, 150, 112, 10, _water);
      p.patch(46, 172, 154, 208, 14, _water);
      p.patch(52, 120, 148, 164, 8, p.tint(DecorPart.body, _turquoise));
      p.oval(52, 272, 30, 17, _amber);
      p.oval(148, 272, 30, 17, _amber);
      p.stroke(48, 24, 66, 21, 7, _lavender);
      p.stroke(134, 21, 152, 24, 7, _lavender);
      p.stroke(84, 278, 116, 278, 5, _ivory);
    case DecorItem.workbench:
      p.box(6, 32, 194, 92, 8, p.tint(DecorPart.wood, _wood));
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
      p.box(8, 20, 92, 84, 10, p.tint(DecorPart.body, _green));
      p.patch(
        13,
        25,
        87,
        53,
        7,
        p.tint(DecorPart.body, _turquoise, main: _green),
      );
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
      p.stroke(50, 46, 50, 152, 7, p.tint(DecorPart.body, _turquoise));
      p.stroke(22, 50, 78, 50, 10, p.ink);
      p.stroke(
        22,
        50,
        78,
        50,
        5,
        p.tint(DecorPart.body, _green, main: _turquoise),
      );
      p.box(30, 10, 70, 36, 8, _amber);
      p.box(38, 112, 62, 146, 11, _inkSoft);
      p.stroke(34, 98, 66, 98, 7, _metal);
    case DecorItem.metalShelf:
      p.box(6, 12, 194, 88, 5, p.tint(DecorPart.body, _metal));
      p.patch(
        16,
        22,
        184,
        78,
        3,
        p.tint(DecorPart.body, _metalLight, main: _metal),
      );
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
      p.box(6, 10, 194, 90, 8, p.tint(DecorPart.body, _green));
      p.seam(100, 14, 100, 86);
      for (final y in const [28.0, 40.0]) {
        p.stroke(
          24,
          y,
          78,
          y,
          5,
          p.tint(DecorPart.body, _turquoise, main: _green),
        );
        p.stroke(
          122,
          y,
          176,
          y,
          5,
          p.tint(DecorPart.body, _turquoise, main: _green),
        );
      }
      p.stroke(88, 56, 88, 72, 6, _amber);
      p.stroke(112, 56, 112, 72, 6, _amber);
    case DecorItem.pallet:
      p.box(8, 8, 192, 192, 6, p.tint(DecorPart.wood, _woodMid));
      for (var i = 0; i < 5; i++) {
        final top = 15.0 + i * 35;
        p.patch(
          13,
          top,
          187,
          top + 25,
          4,
          p.tint(DecorPart.wood, _woodLight, main: _woodMid),
        );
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
      p.box(16, 74, 84, 190, 9, p.tint(DecorPart.body, _turquoise));
      p.box(25, 88, 75, 160, 6, _woodLight, shadow: false);
      p.stroke(50, 92, 50, 156, 6, _amber);
    case DecorItem.wateringCan:
      // O bico para a esquerda, a pega por cima do corpo.
      p.stroke(14, 30, 40, 48, 9, p.tint(DecorPart.body, _green));
      p.disc(15, 30, 11, p.tint(DecorPart.body, _turquoise, main: _green));
      for (final (x, y) in const [(12.0, 27.0), (18.0, 28.0), (14.0, 34.0)]) {
        p.spot(x, y, 2, p.ink);
      }
      p.disc(60, 56, 29, p.tint(DecorPart.body, _green));
      p.spot(60, 56, 19, _water);
      p.stroke(60, 24, 60, 88, 7, _amber);
    case DecorItem.toolBoard:
      p.box(6, 12, 194, 88, 8, p.tint(DecorPart.wood, _wood));
      p.patch(
        16,
        22,
        184,
        78,
        5,
        p.tint(DecorPart.wood, _woodLight, main: _wood),
      );
      // Martelo, chave, serrote e fita: contornos que se reconhecem de cima.
      p.stroke(36, 38, 36, 70, 7, _woodDark);
      p.stroke(26, 34, 48, 34, 10, _inkSoft);
      p.stroke(74, 40, 74, 70, 7, _metal);
      p.ring(74, 35, 7, 5, _metal);
      p.stroke(100, 66, 128, 38, 11, _metalLight);
      p.stroke(97, 69, 104, 62, 12, _amber);
      p.disc(158, 50, 16, _lavender);
      p.spot(158, 50, 6, _ink);
    case DecorItem.fruitBasket:
      p.disc(50, 50, 42, p.tint(DecorPart.wood, _woodMid));
      p.spot(50, 50, 34, p.tint(DecorPart.wood, _woodLight, main: _woodMid));
      p.disc(36, 40, 14, _amber);
      p.disc(63, 38, 14, _leaf);
      p.disc(50, 62, 15, _lavender);
      p.spot(36, 36, 2.5, _woodDark);
      p.spot(63, 34, 2.5, _ink);
    case DecorItem.plantPot ||
        DecorItem.planter ||
        DecorItem.monstera ||
        DecorItem.ficus ||
        DecorItem.snake ||
        DecorItem.fern ||
        DecorItem.palm ||
        DecorItem.cactus ||
        DecorItem.succulent ||
        DecorItem.aloe ||
        DecorItem.peaceLily ||
        DecorItem.orchid ||
        DecorItem.lavender ||
        DecorItem.basil ||
        DecorItem.olive ||
        DecorItem.lemon ||
        DecorItem.daisy:
      paintPlant(p, item, plant);
  }
}
