import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/lumina_palette.dart';
import '../../core/theme/lumina_tokens.dart';
import '../avatars/avatar_view.dart';
import '../avatars/member_avatars.dart';
import '../../core/theme/lumina_widgets.dart';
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

/// Paleta deterministica para o avatar ilustrado de cada morador,
/// sempre dentro das cores oficiais da Lumina.
class LuminaAvatarPalette {
  const LuminaAvatarPalette({
    required this.bg,
    required this.ring,
    required this.shirt,
    required this.hair,
    required this.skin,
    required this.hairStyle,
  });

  final Color bg;
  final Color ring;
  final Color shirt;
  final Color hair;
  final Color skin;
  final int hairStyle;

  static const List<LuminaAvatarPalette> presets = [
    LuminaAvatarPalette(
      bg: LuminaTokens.divisaoQuarto,
      ring: LuminaTokens.lavanda,
      shirt: LuminaTokens.verdeProfundo,
      hair: LuminaTokens.azulPetroleo,
      skin: Color(0xFFFFDFC4),
      hairStyle: 0,
    ),
    LuminaAvatarPalette(
      bg: LuminaTokens.divisaoSala,
      ring: LuminaTokens.ambar,
      shirt: LuminaTokens.lavanda,
      hair: Color(0xFF4A3B32),
      skin: Color(0xFFF3C6A5),
      hairStyle: 1,
    ),
    LuminaAvatarPalette(
      bg: LuminaTokens.divisaoCozinha,
      ring: LuminaTokens.verdeProfundo,
      shirt: LuminaTokens.ambar,
      hair: LuminaTokens.azulPetroleo,
      skin: Color(0xFFD79B74),
      hairStyle: 2,
    ),
    LuminaAvatarPalette(
      bg: LuminaTokens.divisaoBanho,
      ring: LuminaTokens.turquesa,
      shirt: LuminaTokens.azulPetroleo,
      hair: Color(0xFF5D4037),
      skin: Color(0xFFFFE5CE),
      hairStyle: 3,
    ),
    LuminaAvatarPalette(
      bg: Color(0xFFEFE7FA),
      ring: LuminaTokens.lavanda,
      shirt: LuminaTokens.turquesa,
      hair: Color(0xFF2C3E44),
      skin: Color(0xFFBA7E5A),
      hairStyle: 1,
    ),
  ];

  static LuminaAvatarPalette forKey(String seed) {
    final normalized = seed.trim().toLowerCase();
    var hash = 0;
    for (final unit in normalized.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return presets[hash % presets.length];
  }
}

/// Avatar circular expressivo e ilustrado (busto original e acolhedor),
/// com variacao deterministica por nome/id dentro da paleta oficial.
class LuminaMemberAvatar extends StatelessWidget {
  const LuminaMemberAvatar({
    super.key,
    required this.name,
    required this.userId,
    this.size = 44,
  });

  final String name;

  /// O desenho vem só daqui, e nunca do nome: é o avatar que a pessoa criou ou,
  /// se não criou nenhum, um que o id escolhe. A mesma pessoa tem o mesmo
  /// avatar em todos os ecrãs, mesmo depois de mudar de nome. Sem pessoa
  /// atribuída o desenho é sempre o mesmo.
  final String? userId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = LuminaAvatarPalette.forKey(userId ?? '');
    final saved = MemberAvatars.of(context, userId);

    return Semantics(
      label: name,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: palette.bg,
          border: Border.all(color: palette.ring, width: 2.2),
          boxShadow: isDark
              ? const []
              : const [
                  BoxShadow(
                    color: Color(0x1F263D42),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
        ),
        clipBehavior: Clip.antiAlias,
        child: saved == null
            ? CustomPaint(painter: _MemberAvatarPainter(palette: palette))
            : LuminaLayeredAvatar(recipe: saved, size: size),
      ),
    );
  }
}

class _MemberAvatarPainter extends CustomPainter {
  const _MemberAvatarPainter({required this.palette});

  final LuminaAvatarPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final ink = Paint()
      ..color = LuminaTokens.azulPetroleo
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.036).clamp(1.0, 1.8)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Ombros e camisola arredondada
    final bodyRect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.94),
      width: w * 0.72,
      height: h * 0.52,
    );
    canvas.drawOval(bodyRect, Paint()..color = palette.shirt);
    canvas.drawOval(bodyRect, ink);

    // Pescoço
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.65),
          width: w * 0.16,
          height: h * 0.14,
        ),
        Radius.circular(w * 0.05),
      ),
      Paint()..color = palette.skin,
    );

    // Cabelo traseiro para estilos mais compridos
    final hairPaint = Paint()..color = palette.hair;
    if (palette.hairStyle == 1 || palette.hairStyle == 3) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.44),
          width: w * 0.54,
          height: h * 0.50,
        ),
        hairPaint,
      );
    }

    // Rosto
    final headCenter = Offset(w * 0.5, h * 0.43);
    final headR = w * 0.22;
    canvas.drawCircle(headCenter, headR, Paint()..color = palette.skin);
    canvas.drawCircle(headCenter, headR, ink);

    // Franja ou topo do cabelo
    final capPath = Path();
    if (palette.hairStyle == 0) {
      capPath.addArc(
        Rect.fromCircle(center: headCenter, radius: headR * 1.04),
        math.pi * 1.05,
        math.pi * 0.90,
      );
      capPath.close();
      canvas.drawPath(capPath, hairPaint);
    } else if (palette.hairStyle == 1) {
      capPath.addArc(
        Rect.fromCircle(center: headCenter, radius: headR * 1.05),
        math.pi * 0.95,
        math.pi * 1.10,
      );
      capPath.close();
      canvas.drawPath(capPath, hairPaint);
    } else if (palette.hairStyle == 2) {
      // Caracois/ondulado suave no topo
      for (final dx in [-0.12, 0.0, 0.12]) {
        canvas.drawCircle(
          Offset(w * (0.5 + dx), h * 0.23),
          w * 0.09,
          hairPaint,
        );
      }
    } else {
      // Franja diagonal amigavel
      capPath
        ..moveTo(headCenter.dx - headR, headCenter.dy - headR * 0.15)
        ..quadraticBezierTo(
          headCenter.dx,
          headCenter.dy - headR * 1.35,
          headCenter.dx + headR,
          headCenter.dy - headR * 0.25,
        )
        ..quadraticBezierTo(
          headCenter.dx + headR * 0.1,
          headCenter.dy - headR * 0.45,
          headCenter.dx - headR,
          headCenter.dy - headR * 0.15,
        )
        ..close();
      canvas.drawPath(capPath, hairPaint);
    }

    // Bochechas suaves
    final blush = Paint()..color = LuminaTokens.ambar.withValues(alpha: 0.45);
    canvas.drawCircle(
      headCenter.translate(-headR * 0.48, headR * 0.18),
      headR * 0.16,
      blush,
    );
    canvas.drawCircle(
      headCenter.translate(headR * 0.48, headR * 0.18),
      headR * 0.16,
      blush,
    );

    // Olhos expressivos e sorriso
    final eyePaint = Paint()..color = LuminaTokens.azulPetroleo;
    final eyeR = (w * 0.032).clamp(1.1, 2.2);
    canvas.drawCircle(
      headCenter.translate(-headR * 0.34, -headR * 0.02),
      eyeR,
      eyePaint,
    );
    canvas.drawCircle(
      headCenter.translate(headR * 0.34, -headR * 0.02),
      eyeR,
      eyePaint,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: headCenter.translate(0, headR * 0.16),
        width: headR * 0.68,
        height: headR * 0.46,
      ),
      0.15 * math.pi,
      0.70 * math.pi,
      false,
      ink,
    );

    // Pequeno brilho em Ambar no canto superior para o proprietario
  }

  @override
  bool shouldRepaint(covariant _MemberAvatarPainter old) =>
      old.palette != palette;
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
    this.isDark,
  });

  final ZoneKind kind;
  final double size;
  final bool showBackdrop;

  /// Nulo segue o tema.
  final bool? isDark;

  @override
  Widget build(BuildContext context) {
    final isDark =
        this.isDark ?? Theme.of(context).brightness == Brightness.dark;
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
        color: isDark ? context.palette.surfaceSoft : context.palette.inset,
        borderRadius: BorderRadius.circular(LuminaRadius.sm),
        border: Border.all(color: context.palette.borderSoft),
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
        alpha: isDark ? 0.40 : 0.22,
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
    // Consola de entrada, encostada, com um vaso e uma taça para as chaves.
    final console = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.5),
        width: u * 0.92,
        height: u * 0.40,
      ),
      Radius.circular(u * 0.08),
    );
    canvas.drawRRect(console.shift(Offset(0, u * 0.04)), shadow);
    canvas.drawRRect(console, Paint()..color = LuminaTokens.marfim);
    canvas.drawRRect(console, stroke);
    final plant = Offset(w * 0.5 - u * 0.24, h * 0.5);
    canvas.drawCircle(
      plant,
      u * 0.13,
      Paint()..color = LuminaTokens.verdeProfundo,
    );
    canvas.drawCircle(plant, u * 0.05, Paint()..color = LuminaTokens.turquesa);
    final bowl = Offset(w * 0.5 + u * 0.22, h * 0.5);
    canvas.drawCircle(bowl, u * 0.11, Paint()..color = LuminaTokens.ambar);
    canvas.drawCircle(bowl, u * 0.11, stroke);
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
    // Duas estantes com caixas, com espaço para passar entre elas.
    const boxes = [
      [LuminaTokens.ambar, LuminaTokens.lavanda, LuminaTokens.ambar],
      [LuminaTokens.lavanda, LuminaTokens.ambar, LuminaTokens.turquesa],
    ];
    for (var row = 0; row < 2; row++) {
      final shelf = Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.5 + u * (row == 0 ? -0.24 : 0.24)),
        width: u * 0.90,
        height: u * 0.32,
      );
      final rr = RRect.fromRectAndRadius(shelf, Radius.circular(u * 0.05));
      canvas.drawRRect(rr.shift(Offset(0, u * 0.03)), shadow);
      canvas.drawRRect(rr, Paint()..color = LuminaTokens.marfim);
      canvas.drawRRect(rr, stroke);
      for (var i = 0; i < 3; i++) {
        final box = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: shelf.center.translate(u * 0.28 * (i - 1), 0),
            width: u * 0.21,
            height: u * 0.20,
          ),
          Radius.circular(u * 0.03),
        );
        canvas.drawRRect(box, Paint()..color = boxes[row][i]);
        canvas.drawRRect(box, stroke);
      }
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
    final c = color ?? Theme.of(context).colorScheme.primary;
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

/// Pequena ilustracao original de boas-vindas com a mascote Luma unificada
/// junto a uma planta domestica, assente sobre um tapete suave.
class LumaWelcomeIllustration extends StatelessWidget {
  const LumaWelcomeIllustration({super.key, this.height = 68});

  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final width = height * 2.3;
    return ExcludeSemantics(
      child: SizedBox(
        key: const Key('auth-luma-welcome-illustration'),
        width: width,
        height: height,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _LumaWelcomeBasePainter(isDark: isDark),
              ),
            ),
            Positioned(
              left: width * 0.18,
              bottom: height * 0.12,
              child: LuminaMascot(size: height * 0.80),
            ),
          ],
        ),
      ),
    );
  }
}

class _LumaWelcomeBasePainter extends CustomPainter {
  const _LumaWelcomeBasePainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final ink = isDark ? LuminaTokens.marfim : LuminaTokens.azulPetroleo;
    final stroke = Paint()
      ..color = ink.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Tapete suave de base com sombra leve para dar chao a ilustracao
    final rug = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.85),
      width: w * 0.86,
      height: h * 0.24,
    );
    canvas.drawOval(
      rug.shift(const Offset(0, 2)),
      Paint()
        ..color = LuminaTokens.azulPetroleo.withValues(
          alpha: isDark ? 0.35 : 0.10,
        ),
    );
    canvas.drawOval(
      rug,
      Paint()
        ..color = isDark
            ? LuminaTokens.escuroMentaSuave
            : LuminaTokens.mentaSuave,
    );
    canvas.drawOval(
      rug,
      Paint()
        ..color = (isDark ? LuminaTokens.escuroBorda : LuminaTokens.bordaSuave)
            .withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Sombra sob a mascote Luma a esquerda
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.35, h * 0.84),
        width: w * 0.24,
        height: h * 0.08,
      ),
      Paint()
        ..color = LuminaTokens.azulPetroleo.withValues(
          alpha: isDark ? 0.38 : 0.14,
        ),
    );

    // Vaso domestico a direita
    final potShadow = Rect.fromCenter(
      center: Offset(w * 0.69, h * 0.85),
      width: w * 0.18,
      height: h * 0.07,
    );
    canvas.drawOval(
      potShadow,
      Paint()
        ..color = LuminaTokens.azulPetroleo.withValues(
          alpha: isDark ? 0.38 : 0.14,
        ),
    );

    final potPath = Path()
      ..moveTo(w * 0.61, h * 0.56)
      ..lineTo(w * 0.77, h * 0.56)
      ..lineTo(w * 0.74, h * 0.83)
      ..lineTo(w * 0.64, h * 0.83)
      ..close();
    canvas.drawPath(potPath, Paint()..color = LuminaTokens.ambar);
    canvas.drawPath(potPath, stroke);

    // Folhas arredondadas da planta
    final leafLight = Paint()..color = LuminaTokens.turquesa;
    final leafDeep = Paint()..color = LuminaTokens.verdeProfundo;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.63, h * 0.42),
        width: w * 0.12,
        height: h * 0.26,
      ),
      leafLight,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.75, h * 0.41),
        width: w * 0.12,
        height: h * 0.28,
      ),
      leafDeep,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.69, h * 0.33),
        width: w * 0.11,
        height: h * 0.28,
      ),
      leafLight,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.69, h * 0.33),
        width: w * 0.11,
        height: h * 0.28,
      ),
      stroke,
    );

    // Pequeno brilho em Lavanda
    canvas.drawCircle(
      Offset(w * 0.15, h * 0.30),
      3.2,
      Paint()..color = LuminaTokens.lavanda,
    );
  }

  @override
  bool shouldRepaint(covariant _LumaWelcomeBasePainter old) =>
      old.isDark != isDark;
}
