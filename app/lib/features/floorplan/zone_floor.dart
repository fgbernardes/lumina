import 'package:flutter/material.dart';

import '../../core/theme/lumina_tokens.dart';
import '../../domain/models/enums.dart';

/// Chão de uma divisão, visto de cima.
enum ZoneFloor {
  /// Tábuas com um tapete ao meio: só onde se está, na sala e no quarto.
  woodWithRug,

  /// Azulejo pequeno das divisões com água.
  tiles,

  /// Lajes desencontradas, para passar.
  slabs,

  /// Betão com as marcas de um lugar de estacionamento.
  parkingBay,

  /// Betão com juntas largas.
  concrete,

  /// Vinil salpicado, para trabalhar.
  speckled,

  /// Réguas de exterior, ao alto.
  deck,

  /// Relva.
  grass,
}

ZoneFloor zoneFloor(ZoneKind kind) => switch (kind) {
  ZoneKind.livingRoom || ZoneKind.bedroom => ZoneFloor.woodWithRug,
  ZoneKind.kitchen || ZoneKind.bathroom || ZoneKind.laundry => ZoneFloor.tiles,
  ZoneKind.hallway => ZoneFloor.slabs,
  ZoneKind.garageBay => ZoneFloor.parkingBay,
  ZoneKind.storageArea => ZoneFloor.concrete,
  ZoneKind.workspace || ZoneKind.other => ZoneFloor.speckled,
  ZoneKind.balcony => ZoneFloor.deck,
  ZoneKind.outdoor => ZoneFloor.grass,
};

/// Textura suave do chão, para o nome por cima se ler sempre, e um vaso num
/// canto da sala.
class ZoneFloorPainter extends CustomPainter {
  const ZoneFloorPainter({required this.kind, required this.isDark});

  final ZoneKind kind;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = isDark ? LuminaTokens.marfim : LuminaTokens.azulPetroleo;
    final line = Paint()
      ..color = ink.withValues(alpha: isDark ? 0.07 : 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    final joint = Paint()
      ..color = ink.withValues(alpha: isDark ? 0.10 : 0.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final w = size.width;
    final h = size.height;

    void rows(double step, Paint paint) {
      for (var y = step; y < h; y += step) {
        canvas.drawLine(Offset(0, y), Offset(w, y), paint);
      }
    }

    void columns(double step, Paint paint) {
      for (var x = step; x < w; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, h), paint);
      }
    }

    /// Pontos de uma grelha com as linhas desencontradas.
    void scatter(double step, void Function(Offset point) draw) {
      var odd = false;
      for (var y = step / 2; y < h; y += step / 2, odd = !odd) {
        for (var x = odd ? step : step / 2; x < w; x += step) {
          draw(Offset(x, y));
        }
      }
    }

    switch (zoneFloor(kind)) {
      case ZoneFloor.tiles:
        rows(14, line);
        columns(14, line);
      case ZoneFloor.woodWithRug:
        rows(12, line);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(w * 0.5, h * 0.56),
              width: w * 0.62,
              height: h * 0.48,
            ),
            const Radius.circular(8),
          ),
          Paint()
            ..color = (isDark ? LuminaTokens.ambar : LuminaTokens.marfim)
                .withValues(alpha: isDark ? 0.06 : 0.24),
        );
      case ZoneFloor.slabs:
        const slab = Size(34, 17);
        rows(slab.height, joint);
        var odd = false;
        for (var y = 0.0; y < h; y += slab.height, odd = !odd) {
          for (
            var x = odd ? slab.width / 2 : slab.width;
            x < w;
            x += slab.width
          ) {
            final bottom = y + slab.height;
            canvas.drawLine(
              Offset(x, y),
              Offset(x, bottom < h ? bottom : h),
              joint,
            );
          }
        }
      case ZoneFloor.concrete:
        rows(32, joint);
        columns(32, joint);
      case ZoneFloor.parkingBay:
        rows(48, joint);
        if (w < 40 || h < 60) break;
        final paint = Paint()
          ..color = LuminaTokens.marfim.withValues(alpha: isDark ? 0.42 : 0.95)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        for (final x in [w * 0.12, w * 0.88]) {
          canvas.drawLine(Offset(x, 30), Offset(x, h - 12), paint);
        }
        // Batente das rodas.
        canvas.drawLine(
          Offset(w * 0.34, h - 10),
          Offset(w * 0.66, h - 10),
          Paint()
            ..color = LuminaTokens.ambar.withValues(alpha: isDark ? 0.7 : 1)
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round,
        );
      case ZoneFloor.speckled:
        final dot = Paint()
          ..color = ink.withValues(alpha: isDark ? 0.12 : 0.11);
        scatter(14, (point) => canvas.drawCircle(point, 1, dot));
      case ZoneFloor.deck:
        columns(11, joint);
      case ZoneFloor.grass:
        final blade = Paint()
          ..color =
              (isDark ? LuminaTokens.turquesa : LuminaTokens.verdeProfundo)
                  .withValues(alpha: 0.20)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round;
        scatter(
          26,
          (point) => canvas.drawPath(
            Path()
              ..moveTo(point.dx - 3, point.dy - 4)
              ..lineTo(point.dx, point.dy)
              ..lineTo(point.dx + 3, point.dy - 4),
            blade,
          ),
        );
    }

    if (kind == ZoneKind.livingRoom && w >= 60 && h >= 72) _plant(canvas, h);
  }

  /// À esquerda, porque o canto da direita é do selo «Em dia».
  void _plant(Canvas canvas, double height) {
    final center = Offset(17, height - 17);
    canvas.drawCircle(
      center.translate(0, 1.5),
      6.5,
      Paint()..color = LuminaTokens.azulPetroleo.withValues(alpha: 0.14),
    );
    canvas.drawCircle(center, 5.5, Paint()..color = LuminaTokens.ambar);
    for (final (offset, radius, color) in [
      (const Offset(-2.2, -1.8), 3.2, LuminaTokens.verdeProfundo),
      (const Offset(2.2, -1.2), 3.0, LuminaTokens.turquesa),
      (const Offset(0, 2), 2.8, LuminaTokens.verdeProfundo),
    ]) {
      canvas.drawCircle(center + offset, radius, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant ZoneFloorPainter old) =>
      old.kind != kind || old.isDark != isDark;
}
