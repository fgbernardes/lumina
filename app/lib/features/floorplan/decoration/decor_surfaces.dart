import 'package:flutter/material.dart';

import '../../../core/theme/lumina_tokens.dart';
import '../../../domain/models/zone_decoration.dart';

/// Cor de fundo de um chão escolhido. Fica clara nos dois temas.
Color decorFloorColor(DecorFloor floor) => switch (floor) {
  DecorFloor.woodLight => const Color(0xFFFCD2A2),
  DecorFloor.woodHoney => const Color(0xFFFEC383),
  DecorFloor.tileMint => const Color(0xFFB2E6DB),
  DecorFloor.tileCream => const Color(0xFFD9EFE6),
  DecorFloor.concrete => const Color(0xFFD6D8D3),
  DecorFloor.stone => const Color(0xFFC8CECA),
  DecorFloor.grass => const Color(0xFFB2D2CA),
  DecorFloor.carpetLavender => const Color(0xFFDFD7EC),
};

/// Cor de uma parede escolhida. As variantes claras são para o tema escuro por
/// cima do chão por defeito; sobre um chão escolhido usa-se sempre a escura.
Color decorWallColor(DecorWall wall, {required bool onDark}) => switch (wall) {
  DecorWall.ink => onDark ? LuminaTokens.marfim : LuminaTokens.azulPetroleo,
  DecorWall.greenNight =>
    onDark ? const Color(0xFF6FB1A6) : const Color(0xFF0D645D),
  DecorWall.tealNight =>
    onDark ? const Color(0xFF56D2C0) : const Color(0xFF1B6460),
  DecorWall.slate => onDark ? const Color(0xFF9FB5B3) : const Color(0xFF485F61),
  DecorWall.lavenderNight =>
    onDark ? const Color(0xFFC8B9EA) : const Color(0xFF525C74),
  DecorWall.amberNight =>
    onDark ? const Color(0xFFFEC17F) : const Color(0xFF5C5C4C),
};

/// Padrão subtil de um chão escolhido, para o nome por cima se ler sempre.
class DecorFloorPainter extends CustomPainter {
  const DecorFloorPainter(this.floor);

  final DecorFloor floor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = decorFloorColor(floor),
    );

    Paint line(double alpha) => Paint()
      ..color = LuminaTokens.azulPetroleo.withValues(alpha: alpha)
      ..strokeWidth = 1;

    void rows(double step, Paint paint) {
      for (var y = step; y < h; y += step) {
        canvas.drawLine(Offset(0, y), Offset(w, y), paint);
      }
    }

    /// Juntas ao alto, desencontradas de fila para fila.
    void joints(double length, double step, Paint paint) {
      var odd = false;
      for (var y = 0.0; y < h; y += step, odd = !odd) {
        for (var x = odd ? length / 2 : length; x < w; x += length) {
          canvas.drawLine(
            Offset(x, y),
            Offset(x, y + step < h ? y + step : h),
            paint,
          );
        }
      }
    }

    void scatter(double step, void Function(Offset point) draw) {
      var odd = false;
      for (var y = step / 2; y < h; y += step / 2, odd = !odd) {
        for (var x = odd ? step : step / 2; x < w; x += step) {
          draw(Offset(x, y));
        }
      }
    }

    switch (floor) {
      case DecorFloor.woodLight:
        rows(12, line(0.08));
      case DecorFloor.woodHoney:
        rows(12, line(0.08));
        joints(44, 12, line(0.08));
      case DecorFloor.tileMint || DecorFloor.tileCream:
        final paint = line(floor == DecorFloor.tileMint ? 0.08 : 0.06);
        rows(14, paint);
        for (var x = 14.0; x < w; x += 14) {
          canvas.drawLine(Offset(x, 0), Offset(x, h), paint);
        }
      case DecorFloor.concrete:
        final dot = line(0.05);
        scatter(12, (point) => canvas.drawCircle(point, 1.2, dot));
      case DecorFloor.stone:
        rows(14, line(0.08));
        joints(20, 14, line(0.08));
      case DecorFloor.grass:
        final blade = Paint()
          ..color = LuminaTokens.verdeProfundo.withValues(alpha: 0.10)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round;
        scatter(14, (point) {
          canvas
            ..drawLine(point, point.translate(-2, -4), blade)
            ..drawLine(point, point.translate(2, -4), blade);
        });
      case DecorFloor.carpetLavender:
        final dot = Paint()
          ..color = LuminaTokens.lavanda.withValues(alpha: 0.18);
        scatter(8, (point) => canvas.drawCircle(point, 1.6, dot));
    }
  }

  @override
  bool shouldRepaint(DecorFloorPainter old) => old.floor != floor;
}
