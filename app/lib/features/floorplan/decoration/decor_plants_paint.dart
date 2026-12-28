import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/lumina_tokens.dart';
import '../../../domain/models/decor_parts.dart';
import '../../../domain/models/plant.dart';
import '../../../domain/models/zone_decoration.dart';
import 'decor_pebbles.dart';
import 'decor_pen.dart';

const _ivory = LuminaTokens.marfim;
const _amber = LuminaTokens.ambar;
const _lavender = LuminaTokens.lavanda;
const _petrol = LuminaTokens.azulPetroleo;
const _green = LuminaTokens.verdeProfundo;
const _leaf = Color(0xFF009583);
const _soil = Color(0xFFA8875B);
const _pale = Color(0xFF6FD7C7);

/// Tons de folha murcha: verde seco e palha.
const _dry = Color(0xFF82925F);
const _straw = Color(0xFFD9BC82);
const _box = Color(0xFFD8A264);

/// O que muda de uma planta para outra, vista de cima.
class _Species {
  const _Species(
    this.leaves,
    this.width, {
    this.dark = _green,
    this.light = _leaf,
    this.mark = _Mark.none,
    this.flower = _Flower.none,
  });

  /// Folhas da coroa de fora, quando é grande.
  final int leaves;

  /// Largura da folha em relação ao comprimento.
  final double width;
  final Color dark;
  final Color light;
  final _Mark mark;
  final _Flower flower;
}

/// Desenho por cima da folha.
enum _Mark { none, vein, cuts, edge, fronds, dots }

/// O que aparece por cima das folhas quando a planta está bem tratada.
enum _Flower { none, lily, orchid, spike, olives, lemons, daisy }

_Species _speciesOf(DecorItem item) => switch (item) {
  DecorItem.monstera => const _Species(6, 0.95, mark: _Mark.cuts),
  DecorItem.ficus => const _Species(9, 0.62, mark: _Mark.vein),
  DecorItem.snake => const _Species(7, 0.26, light: _pale, mark: _Mark.edge),
  DecorItem.fern => const _Species(12, 0.3, mark: _Mark.fronds),
  DecorItem.palm => const _Species(8, 0.44, mark: _Mark.fronds),
  DecorItem.succulent => const _Species(8, 0.72, dark: _leaf, light: _pale),
  DecorItem.aloe => const _Species(9, 0.3, dark: _leaf, mark: _Mark.dots),
  DecorItem.peaceLily => const _Species(
    8,
    0.42,
    mark: _Mark.vein,
    flower: _Flower.lily,
  ),
  DecorItem.orchid => const _Species(5, 0.5, flower: _Flower.orchid),
  DecorItem.lavender => const _Species(11, 0.16, flower: _Flower.spike),
  DecorItem.olive => const _Species(
    13,
    0.24,
    light: _pale,
    flower: _Flower.olives,
  ),
  DecorItem.lemon => const _Species(9, 0.55, flower: _Flower.lemons),
  DecorItem.daisy => const _Species(10, 0.4, flower: _Flower.daisy),
  _ => const _Species(8, 0.5),
};

/// Desenha uma planta no estado dela. O vaso é a única parte que muda de cor
/// (ADR-062): nenhuma folha nem flor passa por [DecorPen.tint].
void paintPlant(DecorPen p, DecorItem item, PlantState plant) {
  switch (item) {
    case DecorItem.planter:
      _planter(p, plant);
    case DecorItem.cactus:
      _cactus(p, plant);
    case DecorItem.basil:
      _basil(p, plant);
    default:
      _leafy(p, _speciesOf(item), plant);
  }
}

/// Quanto mede uma planta, em relação a uma grande.
double plantScale(PlantSize size) => switch (size) {
  PlantSize.small => 0.65,
  PlantSize.medium => 0.82,
  PlantSize.large => 1,
};

/// Até onde chegam as folhas, a partir do centro.
double _reach(PlantState plant) => 46 * plantScale(plant.size);

void _pot(DecorPen p, double radius) {
  p.disc(50, 50, radius, p.tint(DecorPart.pot, _amber));
  p.spot(50, 50, radius - 5, _soil);
  _pebbles(
    p,
    RRect.fromRectAndRadius(
      Rect.fromCircle(center: const Offset(50, 50), radius: radius - 5),
      Radius.circular(radius),
    ),
  );
}

/// Pedras brancas entre a terra e as folhas, só se a pessoa as pôs.
void _pebbles(DecorPen p, RRect soil) {
  if (!p.pebbles) return;
  p.canvas
    ..save()
    ..clipRRect(soil);
  paintPebbles(p.canvas, soil.outerRect, 7);
  p.canvas.restore();
}

/// Coroa de folhas por fora, vaso ao meio e folhas novas por cima dele.
void _leafy(DecorPen p, _Species species, PlantState plant) {
  final reach = _reach(plant);
  final outer = switch (plant.size) {
    PlantSize.small => math.max(3, (species.leaves * 0.5).round()),
    PlantSize.medium => math.max(4, (species.leaves * 0.75).round()),
    PlantSize.large => species.leaves,
  };
  // Murcha perde folhas e as que ficam caem para o lado.
  final count = plant.wilted ? math.max(3, (outer * 0.75).round()) : outer;
  for (var i = 0; i < count; i++) {
    _leafAt(p, species, plant, i * 2 * math.pi / count, reach, i.isEven);
  }
  final pot = reach * 0.54;
  _pot(p, pot);
  final inner = plant.wilted ? 3 : math.max(3, count ~/ 2);
  for (var i = 0; i < inner; i++) {
    _leafAt(
      p,
      species,
      plant,
      (i + 0.5) * 2 * math.pi / inner,
      pot * (plant.wilted ? 0.8 : 0.88),
      i.isOdd,
    );
  }
  if (!plant.wilted) _flowers(p, species.flower, reach);
}

void _leafAt(
  DecorPen p,
  _Species species,
  PlantState plant,
  double angle,
  double length,
  bool dark,
) {
  final half = length * species.width / 2;
  // Ponta da folha: direita quando está viva, tombada quando está murcha.
  final droop = plant.wilted ? length * 0.36 : 0.0;
  final tipX = plant.wilted ? length * 0.92 : length;
  final thin = plant.wilted ? 0.7 : 1.0;
  final shape = Path()
    ..moveTo(0, 0)
    ..cubicTo(
      length * 0.25,
      -half * 1.3 * thin,
      length * 0.75,
      -half * 1.3 * thin,
      tipX,
      droop,
    )
    ..cubicTo(
      length * 0.6,
      half * 1.3 * thin + droop * 0.4,
      length * 0.25,
      half * 1.3 * thin,
      0,
      0,
    );
  final turn = Matrix4.translationValues(50, 50, 0)
    ..rotateZ(angle - math.pi / 2);
  Path turned(Path path) => path.transform(turn.storage);
  final color = plant.wilted
      ? (dark ? _dry : _straw)
      : (dark ? species.dark : species.light);
  p.body(turned(shape), color, shadow: false);
  final line = Path();
  switch (species.mark) {
    case _ when plant.wilted:
      line
        ..moveTo(length * 0.15, 0)
        ..quadraticBezierTo(length * 0.6, 0, tipX * 0.9, droop * 0.85);
    case _Mark.none:
      return;
    case _Mark.vein:
      line
        ..moveTo(length * 0.15, 0)
        ..lineTo(length * 0.85, 0);
    case _Mark.cuts:
      for (final (at, wide) in const [(0.32, 0.8), (0.5, 0.75), (0.66, 0.5)]) {
        for (final side in const [-1, 1]) {
          line
            ..moveTo(length * at, side * half * 0.25)
            ..lineTo(length * (at + 0.1), side * half * wide);
        }
      }
    case _Mark.edge:
      p.curve(turned(shape), 2.2, _amber);
      return;
    case _Mark.fronds:
      line
        ..moveTo(length * 0.1, 0)
        ..lineTo(length * 0.9, 0);
      for (final at in const [0.3, 0.48, 0.66]) {
        for (final side in const [-1, 1]) {
          line
            ..moveTo(length * at, 0)
            ..lineTo(length * (at + 0.12), side * half * 0.7);
        }
      }
    case _Mark.dots:
      for (final at in const [0.35, 0.55, 0.75]) {
        final spot = MatrixUtils.transformPoint(turn, Offset(length * at, 0));
        p.spot(spot.dx, spot.dy, 1.6, _ivory);
      }
      return;
  }
  p.curve(turned(line), 1.6, plant.wilted ? _petrol : _pale);
}

void _flowers(DecorPen p, _Flower flower, double reach) {
  void around(int count, double at, void Function(double x, double y) draw) {
    for (var i = 0; i < count; i++) {
      final angle = 0.4 + i * 2 * math.pi / count;
      draw(
        50 + reach * at * math.cos(angle),
        50 + reach * at * math.sin(angle),
      );
    }
  }

  switch (flower) {
    case _Flower.none:
      break;
    case _Flower.lily:
      around(3, 0.55, (x, y) {
        p.disc(x, y, reach * 0.17, _ivory);
        p.spot(x, y, reach * 0.07, _amber);
      });
    case _Flower.orchid:
      around(4, 0.5, (x, y) {
        for (var i = 0; i < 5; i++) {
          final angle = i * 2 * math.pi / 5;
          p.spot(
            x + reach * 0.11 * math.cos(angle),
            y + reach * 0.11 * math.sin(angle),
            reach * 0.1,
            _lavender,
          );
        }
        p.spot(x, y, reach * 0.06, _ivory);
      });
    case _Flower.daisy:
      around(5, 0.52, (x, y) {
        for (var i = 0; i < 8; i++) {
          final angle = i * math.pi / 4;
          p.spot(
            x + reach * 0.13 * math.cos(angle),
            y + reach * 0.13 * math.sin(angle),
            reach * 0.075,
            _ivory,
          );
        }
        p.spot(x, y, reach * 0.085, _amber);
      });
    case _Flower.spike:
      around(9, 0.78, (x, y) {
        final dx = (x - 50) * 0.16, dy = (y - 50) * 0.16;
        p.stroke(x - dx, y - dy, x + dx, y + dy, reach * 0.17, _lavender);
      });
    case _Flower.olives:
      around(6, 0.62, (x, y) => p.spot(x, y, reach * 0.075, _petrol));
    case _Flower.lemons:
      around(5, 0.6, (x, y) => p.disc(x, y, reach * 0.12, _amber));
  }
}

/// Um corpo redondo com gomos e picos. Murcho, encolhe e fica enrugado.
void _cactus(DecorPen p, PlantState plant) {
  final pot = _reach(plant) * 0.8;
  _pot(p, pot);
  final radius = pot * (plant.wilted ? 0.56 : 0.7);
  if (plant.wilted) {
    // Tombado para um lado do vaso.
    p.body(
      Path()..addOval(
        Rect.fromCenter(
          center: const Offset(54, 54),
          width: radius * 2.1,
          height: radius * 1.5,
        ),
      ),
      _straw,
    );
    p.stroke(54 - radius * 0.6, 52, 54 + radius * 0.6, 57, 2, _dry);
    p.stroke(54 - radius * 0.5, 58, 54 + radius * 0.4, 51, 2, _dry);
    return;
  }
  p.disc(50, 50, radius, _leaf);
  for (var i = 0; i < 8; i++) {
    final angle = i * math.pi / 4;
    final x = math.cos(angle), y = math.sin(angle);
    p.stroke(
      50 + x * radius * 0.3,
      50 + y * radius * 0.3,
      50 + x * radius * 0.85,
      50 + y * radius * 0.85,
      2,
      _green,
    );
    final between = angle + math.pi / 8;
    p.spot(
      50 + math.cos(between) * radius * 0.68,
      50 + math.sin(between) * radius * 0.68,
      1.8,
      _ivory,
    );
  }
  if (plant.size != PlantSize.small) p.spot(50, 50, radius * 0.24, _lavender);
}

/// Manjerico: uma bola cerrada de folhas miúdas.
void _basil(DecorPen p, PlantState plant) {
  final pot = _reach(plant) * 0.9;
  _pot(p, pot);
  final radius = pot * 0.8;
  if (!plant.wilted) p.disc(50, 50, radius, _green);
  for (final (ring, count) in const [(0.8, 14), (0.5, 9), (0.18, 4)]) {
    for (var i = 0; i < count; i++) {
      // Murcho fica ralo, com o vaso à vista.
      if (plant.wilted && i.isOdd) continue;
      final angle = i * 2 * math.pi / count + ring;
      p.spot(
        50 + radius * ring * math.cos(angle),
        50 + radius * ring * math.sin(angle),
        radius * (plant.wilted ? 0.15 : 0.14),
        plant.wilted
            ? (i % 4 == 0 ? _dry : _straw)
            : i.isEven
            ? _leaf
            : _pale,
      );
    }
  }
}

/// Floreira: uma caixa comprida com três pés de flor.
void _planter(DecorPen p, PlantState plant) {
  p.box(6, 18, 194, 86, 12, p.tint(DecorPart.pot, _box));
  p.patch(16, 28, 184, 76, 8, _soil);
  _pebbles(p, RRect.fromLTRBR(16, 28, 184, 76, const Radius.circular(8)));
  final length = _reach(plant) * 0.5;
  for (final (x, flower) in const [
    (44.0, _lavender),
    (100.0, _amber),
    (156.0, _lavender),
  ]) {
    if (plant.wilted) {
      paintTuft(p, x, 52, length, 3, dark: _dry, light: _straw);
      continue;
    }
    paintTuft(p, x, 52, length, 6);
    if (plant.size == PlantSize.small) continue;
    p.spot(x, 52, length / 3, flower);
    p.spot(x, 52, length / 7, _ivory);
  }
}

/// Tufo de folhas visto de cima, à volta de um ponto.
void paintTuft(
  DecorPen p,
  double x,
  double y,
  double length,
  int count, {
  Color dark = _green,
  Color light = _leaf,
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
    p.canvas.drawPath(turned, Paint()..color = i.isEven ? dark : light);
  }
}
