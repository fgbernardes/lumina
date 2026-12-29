import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/lumina_tokens.dart';

const _tones = [
  Color(0xFFFFFFFF),
  LuminaTokens.marfim,
  Color(0xFFE9EAE6),
  Color(0xFFFBFAF7),
];

/// Pedras brancas roladas a cobrir [area], vistas de cima (ADR-065). [size] é o
/// diâmetro de uma pedra. Saem sempre iguais, para nada saltar ao redesenhar.
///
/// Serve para o desenho em código e para as imagens ilustradas: quem chama é
/// que recorta à terra que se vê.
void paintPebbles(Canvas canvas, Rect area, double size) {
  if (!size.isFinite || size <= 0) return;
  if (!area.left.isFinite ||
      !area.top.isFinite ||
      !area.right.isFinite ||
      !area.bottom.isFinite) {
    return;
  }
  if (area.width <= 0 || area.height <= 0) return;

  final random = math.Random(65);
  final shade = Paint()
    ..color = LuminaTokens.azulPetroleo.withValues(alpha: 0.34);
  final step = size * 0.86;
  var odd = false;
  for (var y = area.top; y < area.bottom + size; y += step * 0.84) {
    odd = !odd;
    for (
      var x = area.left - (odd ? step / 2 : 0);
      x < area.right + size;
      x += step
    ) {
      double jitter() => (random.nextDouble() - 0.5) * size * 0.26;
      final wide = size * (0.84 + random.nextDouble() * 0.26);
      final stone = Rect.fromCenter(
        center: Offset.zero,
        width: wide,
        height: wide * (0.7 + random.nextDouble() * 0.2),
      );
      canvas
        ..save()
        ..translate(x + jitter(), y + jitter())
        ..rotate(random.nextDouble() * math.pi)
        ..drawOval(stone.inflate(size * 0.06), shade)
        ..drawOval(
          stone,
          Paint()..color = _tones[random.nextInt(_tones.length)],
        )
        ..restore();
    }
  }
}
