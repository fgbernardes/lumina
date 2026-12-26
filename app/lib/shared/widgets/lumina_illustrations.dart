import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/lumina_tokens.dart';
import '../../domain/models/enums.dart';

/// Pictograma proprio por tipo de espaco (casa, garagem, armazem, escritorio, outro).
IconData spaceKindIcon(SpaceKind kind) => switch (kind) {
  SpaceKind.house => Icons.home_rounded,
  SpaceKind.garage => Icons.garage_rounded,
  SpaceKind.warehouse => Icons.warehouse_rounded,
  SpaceKind.storage => Icons.inventory_2_rounded,
  SpaceKind.sharedOffice => Icons.business_center_rounded,
  SpaceKind.other => Icons.holiday_village_rounded,
};

/// Iniciais de um nome para avatares circulares.
String memberInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    final first = parts.first;
    return first.length >= 2
        ? first.substring(0, 2).toUpperCase()
        : first.toUpperCase();
  }
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

/// Avatar circular expressivo com iniciais e detalhes em Lavanda (#B9A5E8).
/// Contraste Azul petroleo (#263D42) sobre Lavanda (#B9A5E8) = 5,26:1 (WCAG AA).
class LuminaMemberAvatar extends StatelessWidget {
  const LuminaMemberAvatar({
    super.key,
    required this.name,
    this.size = 44,
    this.highlight = false,
  });

  final String name;
  final double size;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ringColor = highlight
        ? (isDark ? LuminaTokens.turquesa : LuminaTokens.verdeProfundo)
        : LuminaTokens.lavanda;
    final bgColor = highlight ? LuminaTokens.ambar : LuminaTokens.lavanda;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bgColor,
        border: Border.all(color: ringColor, width: 2.5),
        boxShadow: isDark
            ? const []
            : const [
                BoxShadow(
                  color: Color(0x1A263D42),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      alignment: Alignment.center,
      child: Text(
        memberInitials(name),
        style: TextStyle(
          fontFamily: LuminaTokens.fontDisplay,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.36,
          color: LuminaTokens.azulPetroleo,
          height: 1,
        ),
      ),
    );
  }
}

/// Ilustracao original vista de cima de moveis domesticos (espirito acolhedor
/// com formas arredondadas e ligeiro volume). Usada tanto na Planta como em
/// miniaturas nos cartoes da Luma e de O nosso espaco.
class LuminaZoneFurniture extends StatelessWidget {
  const LuminaZoneFurniture({
    super.key,
    required this.kind,
    this.size = 44,
    this.showBackdrop = false,
  });

  final ZoneKind kind;
  final double size;
  final bool showBackdrop;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final painter = CustomPaint(
      size: Size.square(size),
      painter: LuminaZoneFurniturePainter(kind: kind, isDark: isDark),
    );
    if (!showBackdrop) return painter;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.12),
      decoration: BoxDecoration(
        color: isDark
            ? LuminaTokens.escuroSuperficieSuave
            : LuminaTokens.marfim,
        borderRadius: BorderRadius.circular(LuminaRadius.sm),
        border: Border.all(
          color: isDark
              ? LuminaTokens.escuroBordaSuave
              : LuminaTokens.bordaSuave,
        ),
      ),
      child: painter,
    );
  }
}

class LuminaZoneFurniturePainter extends CustomPainter {
  const LuminaZoneFurniturePainter({required this.kind, required this.isDark});

  final ZoneKind kind;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final u = math.min(w, h);
    if (u <= 0) return;

    final ink = isDark ? LuminaTokens.marfim : LuminaTokens.azulPetroleo;
    final shadow = Paint()
      ..color = LuminaTokens.azulPetroleo.withValues(
        alpha: isDark ? 0.35 : 0.16,
      )
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = ink.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (u * 0.045).clamp(1.0, 2.2)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case ZoneKind.kitchen:
        _paintStove(canvas, w, h, u, shadow, stroke, ink);
      case ZoneKind.livingRoom:
        _paintSofa(canvas, w, h, u, shadow, stroke, ink);
      case ZoneKind.bedroom:
        _paintBed(canvas, w, h, u, shadow, stroke, ink);
      case ZoneKind.bathroom:
        _paintBath(canvas, w, h, u, shadow, stroke, ink);
      case ZoneKind.laundry:
        _paintLaundry(canvas, w, h, u, shadow, stroke, ink);
      case ZoneKind.balcony:
      case ZoneKind.outdoor:
        _paintPlantTerrace(canvas, w, h, u, shadow, stroke, ink);
      case ZoneKind.hallway:
        _paintHallway(canvas, w, h, u, shadow, stroke, ink);
      case ZoneKind.garageBay:
        _paintGarage(canvas, w, h, u, shadow, stroke, ink);
      case ZoneKind.storageArea:
        _paintStorage(canvas, w, h, u, shadow, stroke, ink);
      case ZoneKind.workspace:
        _paintWorkspace(canvas, w, h, u, shadow, stroke, ink);
      case ZoneKind.other:
        _paintOther(canvas, w, h, u, shadow, stroke, ink);
    }
  }

  /// Fogao visto de cima com 4 bicos arredondados e manipulos frontais.
  void _paintStove(
    Canvas canvas,
    double w,
    double h,
    double u,
    Paint shadow,
    Paint stroke,
    Color ink,
  ) {
    final rect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.5),
      width: u * 0.74,
      height: u * 0.68,
    );
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(u * 0.12));
    canvas.drawRRect(rr.shift(Offset(0, u * 0.04)), shadow);
    canvas.drawRRect(
      rr,
      Paint()..color = isDark ? LuminaTokens.escuroCartao : LuminaTokens.marfim,
    );
    canvas.drawRRect(rr, stroke);

    // 4 bicos com aro interior
    final burnerFill = Paint()
      ..color = LuminaTokens.azulPetroleo.withValues(
        alpha: isDark ? 0.65 : 0.85,
      );
    final burnerAccent = Paint()..color = LuminaTokens.ambar;
    final positions = [
      Offset(rect.left + rect.width * 0.30, rect.top + rect.height * 0.30),
      Offset(rect.left + rect.width * 0.70, rect.top + rect.height * 0.30),
      Offset(rect.left + rect.width * 0.30, rect.top + rect.height * 0.62),
      Offset(rect.left + rect.width * 0.70, rect.top + rect.height * 0.62),
    ];
    for (int i = 0; i < positions.length; i++) {
      final r = i == 0 || i == 3 ? u * 0.095 : u * 0.075;
      canvas.drawCircle(positions[i], r, burnerFill);
      canvas.drawCircle(positions[i], r * 0.42, burnerAccent);
    }

    // Manipulos frontais (4 pequenos botoes arredondados)
    final knobPaint = Paint()..color = LuminaTokens.verdeProfundo;
    for (int i = 0; i < 4; i++) {
      final kx = rect.left + rect.width * (0.20 + i * 0.20);
      final ky = rect.bottom - rect.height * 0.11;
      canvas.drawCircle(Offset(kx, ky), u * 0.036, knobPaint);
    }
  }

  /// Sofa visto de cima com bracos arredondados, 2 almofadas e mesa de centro.
  void _paintSofa(
    Canvas canvas,
    double w,
    double h,
    double u,
    Paint shadow,
    Paint stroke,
    Color ink,
  ) {
    final baseRect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.42),
      width: u * 0.80,
      height: u * 0.42,
    );
    final baseRR = RRect.fromRectAndRadius(baseRect, Radius.circular(u * 0.12));
    canvas.drawRRect(baseRR.shift(Offset(0, u * 0.04)), shadow);
    canvas.drawRRect(baseRR, Paint()..color = LuminaTokens.ambar);
    canvas.drawRRect(baseRR, stroke);

    // Encosto superior
    final backRect = Rect.fromLTWH(
      baseRect.left + u * 0.06,
      baseRect.top + u * 0.03,
      baseRect.width - u * 0.12,
      baseRect.height * 0.30,
    );
    final backRR = RRect.fromRectAndRadius(backRect, Radius.circular(u * 0.06));
    canvas.drawRRect(
      backRR,
      Paint()..color = LuminaTokens.marfim.withValues(alpha: 0.72),
    );
    canvas.drawRRect(backRR, stroke);

    // Duas almofadas fofas no assento
    final cushionW = (baseRect.width - u * 0.20) / 2;
    for (int i = 0; i < 2; i++) {
      final cRect = Rect.fromLTWH(
        baseRect.left + u * 0.08 + i * (cushionW + u * 0.04),
        baseRect.top + baseRect.height * 0.36,
        cushionW,
        baseRect.height * 0.52,
      );
      final cRR = RRect.fromRectAndRadius(cRect, Radius.circular(u * 0.07));
      canvas.drawRRect(
        cRR,
        Paint()..color = LuminaTokens.marfim.withValues(alpha: 0.88),
      );
      canvas.drawRRect(cRR, stroke);
    }

    // Pequena mesa de centro arredondada a frente
    final tableRect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.78),
      width: u * 0.44,
      height: u * 0.16,
    );
    final tableRR = RRect.fromRectAndRadius(
      tableRect,
      Radius.circular(u * 0.07),
    );
    canvas.drawRRect(tableRR.shift(Offset(0, u * 0.03)), shadow);
    canvas.drawRRect(tableRR, Paint()..color = LuminaTokens.marfim);
    canvas.drawRRect(tableRR, stroke);
  }

  /// Cama vista de cima com cabeceira, duas almofadas e dobra no edredao.
  void _paintBed(
    Canvas canvas,
    double w,
    double h,
    double u,
    Paint shadow,
    Paint stroke,
    Color ink,
  ) {
    final rect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.52),
      width: u * 0.68,
      height: u * 0.74,
    );
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(u * 0.11));
    canvas.drawRRect(rr.shift(Offset(0, u * 0.04)), shadow);
    canvas.drawRRect(rr, Paint()..color = LuminaTokens.marfim);
    canvas.drawRRect(rr, stroke);

    // Cabeceira
    final headRect = Rect.fromLTWH(
      rect.left,
      rect.top,
      rect.width,
      rect.height * 0.14,
    );
    final headRR = RRect.fromRectAndRadius(headRect, Radius.circular(u * 0.06));
    canvas.drawRRect(headRR, Paint()..color = LuminaTokens.verdeProfundo);
    canvas.drawRRect(headRR, stroke);

    // Duas almofadas em Lavanda suave
    final pillowW = (rect.width - u * 0.14) / 2;
    for (int i = 0; i < 2; i++) {
      final pRect = Rect.fromLTWH(
        rect.left + u * 0.05 + i * (pillowW + u * 0.04),
        rect.top + rect.height * 0.19,
        pillowW,
        rect.height * 0.19,
      );
      final pRR = RRect.fromRectAndRadius(pRect, Radius.circular(u * 0.06));
      canvas.drawRRect(pRR, Paint()..color = LuminaTokens.lavanda);
      canvas.drawRRect(pRR, stroke);
    }

    // Edredao com dobra
    final duvetRect = Rect.fromLTWH(
      rect.left + u * 0.04,
      rect.top + rect.height * 0.44,
      rect.width - u * 0.08,
      rect.height * 0.50,
    );
    final duvetRR = RRect.fromRectAndRadius(
      duvetRect,
      Radius.circular(u * 0.08),
    );
    canvas.drawRRect(
      duvetRR,
      Paint()..color = LuminaTokens.lavanda.withValues(alpha: 0.55),
    );
    canvas.drawRRect(duvetRR, stroke);
    canvas.drawLine(
      Offset(
        duvetRect.left + u * 0.04,
        duvetRect.top + duvetRect.height * 0.22,
      ),
      Offset(
        duvetRect.right - u * 0.04,
        duvetRect.top + duvetRect.height * 0.22,
      ),
      stroke,
    );
  }

  /// Banheira arredondada + lavatorio oval.
  void _paintBath(
    Canvas canvas,
    double w,
    double h,
    double u,
    Paint shadow,
    Paint stroke,
    Color ink,
  ) {
    final tub = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.40),
      width: u * 0.74,
      height: u * 0.40,
    );
    final tubRR = RRect.fromRectAndRadius(tub, Radius.circular(u * 0.16));
    canvas.drawRRect(tubRR.shift(Offset(0, u * 0.04)), shadow);
    canvas.drawRRect(tubRR, Paint()..color = LuminaTokens.marfim);
    canvas.drawRRect(tubRR, stroke);

    final inner = tub.deflate(u * 0.07);
    final innerRR = RRect.fromRectAndRadius(inner, Radius.circular(u * 0.11));
    canvas.drawRRect(
      innerRR,
      Paint()..color = LuminaTokens.turquesa.withValues(alpha: 0.45),
    );
    canvas.drawRRect(innerRR, stroke);
    canvas.drawCircle(
      Offset(inner.right - u * 0.07, inner.center.dy),
      u * 0.035,
      Paint()..color = LuminaTokens.verdeProfundo,
    );

    final basin = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.77),
      width: u * 0.34,
      height: u * 0.20,
    );
    canvas.drawOval(basin.shift(Offset(0, u * 0.03)), shadow);
    canvas.drawOval(basin, Paint()..color = LuminaTokens.marfim);
    canvas.drawOval(basin, stroke);
  }

  void _paintLaundry(
    Canvas canvas,
    double w,
    double h,
    double u,
    Paint shadow,
    Paint stroke,
    Color ink,
  ) {
    final rect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.5),
      width: u * 0.64,
      height: u * 0.64,
    );
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(u * 0.12));
    canvas.drawRRect(rr.shift(Offset(0, u * 0.04)), shadow);
    canvas.drawRRect(rr, Paint()..color = LuminaTokens.marfim);
    canvas.drawRRect(rr, stroke);
    canvas.drawCircle(
      rect.center,
      u * 0.17,
      Paint()..color = LuminaTokens.turquesa.withValues(alpha: 0.45),
    );
    canvas.drawCircle(rect.center, u * 0.17, stroke);
  }

  void _paintPlantTerrace(
    Canvas canvas,
    double w,
    double h,
    double u,
    Paint shadow,
    Paint stroke,
    Color ink,
  ) {
    final c = Offset(w * 0.5, h * 0.5);
    canvas.drawCircle(c.translate(0, u * 0.04), u * 0.26, shadow);
    final leafPaint = Paint()..color = LuminaTokens.turquesa;
    for (int i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      final lc = Offset(
        c.dx + math.cos(a) * u * 0.16,
        c.dy + math.sin(a) * u * 0.16,
      );
      canvas.drawCircle(lc, u * 0.11, leafPaint);
      canvas.drawCircle(lc, u * 0.11, stroke);
    }
    canvas.drawCircle(c, u * 0.10, Paint()..color = LuminaTokens.ambar);
    canvas.drawCircle(c, u * 0.10, stroke);
  }

  void _paintHallway(
    Canvas canvas,
    double w,
    double h,
    double u,
    Paint shadow,
    Paint stroke,
    Color ink,
  ) {
    final mat = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.55),
      width: u * 0.70,
      height: u * 0.40,
    );
    final rr = RRect.fromRectAndRadius(mat, Radius.circular(u * 0.08));
    canvas.drawRRect(rr.shift(Offset(0, u * 0.03)), shadow);
    canvas.drawRRect(rr, Paint()..color = LuminaTokens.ambar);
    canvas.drawRRect(rr, stroke);
  }

  void _paintGarage(
    Canvas canvas,
    double w,
    double h,
    double u,
    Paint shadow,
    Paint stroke,
    Color ink,
  ) {
    final car = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.5),
      width: u * 0.50,
      height: u * 0.76,
    );
    final carRR = RRect.fromRectAndRadius(car, Radius.circular(u * 0.14));
    canvas.drawRRect(carRR.shift(Offset(0, u * 0.04)), shadow);
    canvas.drawRRect(carRR, Paint()..color = LuminaTokens.marfim);
    canvas.drawRRect(carRR, stroke);

    final glass = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.46),
      width: u * 0.34,
      height: u * 0.32,
    );
    final glassRR = RRect.fromRectAndRadius(glass, Radius.circular(u * 0.08));
    canvas.drawRRect(
      glassRR,
      Paint()..color = LuminaTokens.verdeProfundo.withValues(alpha: 0.45),
    );
    canvas.drawRRect(glassRR, stroke);
  }

  void _paintStorage(
    Canvas canvas,
    double w,
    double h,
    double u,
    Paint shadow,
    Paint stroke,
    Color ink,
  ) {
    final box1 = Rect.fromLTWH(w * 0.18, h * 0.22, u * 0.30, u * 0.30);
    final box2 = Rect.fromLTWH(w * 0.52, h * 0.48, u * 0.30, u * 0.30);
    for (final b in [box1, box2]) {
      final rr = RRect.fromRectAndRadius(b, Radius.circular(u * 0.06));
      canvas.drawRRect(rr.shift(Offset(0, u * 0.03)), shadow);
      canvas.drawRRect(rr, Paint()..color = LuminaTokens.ambar);
      canvas.drawRRect(rr, stroke);
    }
  }

  void _paintWorkspace(
    Canvas canvas,
    double w,
    double h,
    double u,
    Paint shadow,
    Paint stroke,
    Color ink,
  ) {
    final desk = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.36),
      width: u * 0.74,
      height: u * 0.30,
    );
    final rr = RRect.fromRectAndRadius(desk, Radius.circular(u * 0.07));
    canvas.drawRRect(rr.shift(Offset(0, u * 0.03)), shadow);
    canvas.drawRRect(rr, Paint()..color = LuminaTokens.marfim);
    canvas.drawRRect(rr, stroke);

    final chair = Offset(w * 0.5, h * 0.70);
    canvas.drawCircle(chair.translate(0, u * 0.03), u * 0.14, shadow);
    canvas.drawCircle(chair, u * 0.14, Paint()..color = LuminaTokens.lavanda);
    canvas.drawCircle(chair, u * 0.14, stroke);
  }

  void _paintOther(
    Canvas canvas,
    double w,
    double h,
    double u,
    Paint shadow,
    Paint stroke,
    Color ink,
  ) {
    final c = Offset(w * 0.5, h * 0.5);
    canvas.drawCircle(c.translate(0, u * 0.04), u * 0.26, shadow);
    canvas.drawCircle(c, u * 0.26, Paint()..color = LuminaTokens.marfim);
    canvas.drawCircle(c, u * 0.26, stroke);
    canvas.drawCircle(c, u * 0.09, Paint()..color = LuminaTokens.ambar);
  }

  @override
  bool shouldRepaint(covariant LuminaZoneFurniturePainter old) =>
      old.kind != kind || old.isDark != isDark;
}

/// Quatro cantos de selecao (corner brackets) para divisoes selecionadas na Planta,
/// reservando o visto exclusivamente para o estado «Em dia».
class LuminaCornerBrackets extends StatelessWidget {
  const LuminaCornerBrackets({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final c =
        color ?? (isDark ? LuminaTokens.turquesa : LuminaTokens.verdeProfundo);
    return IgnorePointer(
      child: CustomPaint(
        key: const Key('floorplan-selection-brackets'),
        painter: _CornerBracketsPainter(color: c),
      ),
    );
  }
}

class _CornerBracketsPainter extends CustomPainter {
  const _CornerBracketsPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final len = math.min(size.width, size.height) * 0.22;
    final arm = len.clamp(8.0, 18.0);
    const inset = 3.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      // Top-left
      ..moveTo(inset, inset + arm)
      ..lineTo(inset, inset)
      ..lineTo(inset + arm, inset)
      // Top-right
      ..moveTo(size.width - inset - arm, inset)
      ..lineTo(size.width - inset, inset)
      ..lineTo(size.width - inset, inset + arm)
      // Bottom-left
      ..moveTo(inset, size.height - inset - arm)
      ..lineTo(inset, size.height - inset)
      ..lineTo(inset + arm, size.height - inset)
      // Bottom-right
      ..moveTo(size.width - inset - arm, size.height - inset)
      ..lineTo(size.width - inset, size.height - inset)
      ..lineTo(size.width - inset, size.height - inset - arm);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerBracketsPainter old) =>
      old.color != color;
}

/// Pequena ilustracao original da Luma junto a uma planta domestica
/// para acolher quem abre a aplicacao na entrada.
class LumaWelcomeIllustration extends StatelessWidget {
  const LumaWelcomeIllustration({super.key, this.height = 72});

  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: SizedBox(
        key: const Key('auth-luma-welcome-illustration'),
        width: height * 2.1,
        height: height,
        child: CustomPaint(painter: _LumaWelcomePainter(isDark: isDark)),
      ),
    );
  }
}

class _LumaWelcomePainter extends CustomPainter {
  const _LumaWelcomePainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final ink = isDark ? LuminaTokens.marfim : LuminaTokens.azulPetroleo;
    final stroke = Paint()
      ..color = ink.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Tapete suave de base
    final rug = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.86),
      width: w * 0.78,
      height: h * 0.18,
    );
    canvas.drawOval(
      rug,
      Paint()
        ..color = (isDark
            ? LuminaTokens.escuroMentaSuave
            : LuminaTokens.mentaSuave),
    );

    // Vaso domestico a direita
    final potPath = Path()
      ..moveTo(w * 0.58, h * 0.56)
      ..lineTo(w * 0.76, h * 0.56)
      ..lineTo(w * 0.73, h * 0.84)
      ..lineTo(w * 0.61, h * 0.84)
      ..close();
    canvas.drawPath(potPath, Paint()..color = LuminaTokens.ambar);
    canvas.drawPath(potPath, stroke);

    // Folhas arredondadas da planta
    final leafLight = Paint()..color = LuminaTokens.turquesa;
    final leafDeep = Paint()..color = LuminaTokens.verdeProfundo;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.61, h * 0.42),
        width: w * 0.14,
        height: h * 0.28,
      ),
      leafLight,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.73, h * 0.40),
        width: w * 0.14,
        height: h * 0.30,
      ),
      leafDeep,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.67, h * 0.32),
        width: w * 0.13,
        height: h * 0.30,
      ),
      leafLight,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.67, h * 0.32),
        width: w * 0.13,
        height: h * 0.30,
      ),
      stroke,
    );

    // Mascote Luma (estrela amigavel a esquerda)
    final starCenter = Offset(w * 0.34, h * 0.48);
    final starOuter = h * 0.30;
    final starInner = h * 0.15;
    final starPath = Path();
    for (int i = 0; i < 10; i++) {
      final r = i.isEven ? starOuter : starInner;
      final a = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(
        starCenter.dx + math.cos(a) * r,
        starCenter.dy + math.sin(a) * r,
      );
      if (i == 0) {
        starPath.moveTo(pt.dx, pt.dy);
      } else {
        starPath.lineTo(pt.dx, pt.dy);
      }
    }
    starPath.close();
    canvas.drawPath(starPath, Paint()..color = LuminaTokens.ambar);
    canvas.drawPath(starPath, stroke);

    // Olhos e sorriso da Luma
    final eyePaint = Paint()..color = LuminaTokens.azulPetroleo;
    canvas.drawCircle(
      starCenter.translate(-h * 0.06, -h * 0.02),
      2.1,
      eyePaint,
    );
    canvas.drawCircle(starCenter.translate(h * 0.06, -h * 0.02), 2.1, eyePaint);
    final smile = Rect.fromCenter(
      center: starCenter.translate(0, h * 0.03),
      width: h * 0.14,
      height: h * 0.10,
    );
    canvas.drawArc(smile, 0.15 * math.pi, 0.7 * math.pi, false, stroke);

    // Pequeno brilho em Lavanda
    canvas.drawCircle(
      Offset(w * 0.18, h * 0.26),
      3.5,
      Paint()..color = LuminaTokens.lavanda,
    );
  }

  @override
  bool shouldRepaint(covariant _LumaWelcomePainter old) => old.isDark != isDark;
}
