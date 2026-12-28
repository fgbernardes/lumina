import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'avatar_editor_strings.dart';
import 'avatar_palette.dart';
import 'avatar_recipe.dart';

/// Desenha a prévia quando o editor não recebe um [previewBuilder].
typedef AvatarPreviewBuilder = Widget Function(
  BuildContext context,
  AvatarRecipe recipe,
  AvatarView view,
  double size,
);

/// Prévia provisória, só com formas. Muda quando a receita muda.
class AvatarEditorProvisionalPreview extends StatelessWidget {
  const AvatarEditorProvisionalPreview({
    super.key,
    required this.recipe,
    required this.view,
    required this.size,
  });

  final AvatarRecipe recipe;
  final AvatarView view;
  final double size;

  @override
  Widget build(BuildContext context) {
    final height = view == AvatarView.corpoInteiro ? size * 1.35 : size;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: AvatarEditorStrings.of(context).previewLabel,
      image: true,
      child: SizedBox(
        width: size,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: scheme.outline, width: 1.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: CustomPaint(
              painter: _PreviewPainter(recipe: recipe, view: view),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewPainter extends CustomPainter {
  const _PreviewPainter({required this.recipe, required this.view});

  final AvatarRecipe recipe;
  final AvatarView view;

  @override
  void paint(Canvas canvas, Size size) {
    if (recipe is PersonAvatarRecipe) {
      _person(canvas, size, recipe as PersonAvatarRecipe);
    } else if (recipe is AnimalAvatarRecipe) {
      _animal(canvas, size, recipe as AnimalAvatarRecipe);
    }
  }

  void _person(Canvas canvas, Size size, PersonAvatarRecipe person) {
    final full = view == AvatarView.corpoInteiro;
    final w = size.width;
    final h = size.height;
    final skin = AvatarPalette.skinOf(person.colors.skin);
    final hair = AvatarPalette.hairOf(person.colors.hair);
    final cloth = AvatarPalette.clothesOf(
      person.layers.outfit != null ? person.colors.outfit : person.colors.top,
    );
    final legs = AvatarPalette.clothesOf(
      person.layers.outfit != null
          ? person.colors.outfit
          : person.colors.bottom,
    );
    final headCy = full ? h * 0.2 : h * 0.38;
    final headR = full ? w * 0.16 : w * 0.22;
    final bodyTop = headCy + headR * 0.7;

    if (person.supports.contains('avatar-apoio-cadeira-01')) {
      _wheelchair(canvas, size, behind: true);
    }

    _hairBack(canvas, person.layers.hair, hair, headCy, headR, w);

    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.5, full ? h * 0.58 : h * 0.78),
        width: w * (person.layers.body == 'avatar-corpo-02' ? 0.42 : 0.56),
        height: full ? h * 0.34 : h * 0.42,
      ),
      Radius.circular(w * 0.16),
    );
    canvas.drawRRect(body, Paint()..color = cloth);

    if (full) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(w * 0.38, h * 0.82),
            width: w * 0.14,
            height: h * 0.22,
          ),
          Radius.circular(w * 0.06),
        ),
        Paint()..color = legs,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(w * 0.62, h * 0.82),
            width: w * 0.14,
            height: h * 0.22,
          ),
          Radius.circular(w * 0.06),
        ),
        Paint()..color = legs,
      );
      _shoes(
        canvas,
        size,
        person.layers.shoes,
        AvatarPalette.clothesOf(person.colors.shoes),
      );
    }

    if (person.layers.outerwear != null) {
      canvas.drawRRect(
        body.deflate(w * 0.02),
        Paint()
          ..color = AvatarPalette.clothesOf(person.colors.outerwear)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.035,
      );
    }

    canvas.drawCircle(Offset(w * 0.5, headCy), headR, Paint()..color = skin);
    _face(canvas, person, Offset(w * 0.5, headCy), headR);
    _hairFront(canvas, person.layers.hair, hair, headCy, headR, w);
    _headwear(
      canvas,
      person.layers.headwear,
      headCy,
      headR,
      w,
      AvatarPalette.clothesOf(person.colors.headwear),
    );
    _beard(canvas, person, Offset(w * 0.5, headCy), headR);
    _glasses(
      canvas,
      person.layers.glasses,
      Offset(w * 0.5, headCy),
      headR,
      AvatarPalette.clothesOf(person.colors.glasses),
    );
    _extras(canvas, person, Offset(w * 0.5, headCy), headR, w);

    if (person.supports.contains('avatar-apoio-auditivo-01')) {
      _aid(canvas, Offset(w * 0.5 + headR, headCy), headR, true);
    }
    if (person.supports.contains('avatar-apoio-auditivo-02')) {
      _aid(canvas, Offset(w * 0.5 - headR, headCy), headR, false);
    }
    if (person.supports.contains('avatar-apoio-bengala-01')) {
      final cane = Paint()
        ..color = const Color(0xFF8D5524)
        ..strokeWidth = math.max(2, w * 0.02)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(w * 0.78, bodyTop),
        Offset(w * 0.78, h * 0.92),
        cane,
      );
    }
    if (person.supports.contains('avatar-apoio-cadeira-01')) {
      _wheelchair(canvas, size, behind: false);
    }
  }

  void _face(
    Canvas canvas,
    PersonAvatarRecipe person,
    Offset center,
    double radius,
  ) {
    final iris = AvatarPalette.irisOf(person.colors.eyes);
    final eyeY = center.dy - radius * 0.05;
    final spread = radius * 0.38;
    final eyeR = person.layers.eyes == 'avatar-olhos-03'
        ? radius * 0.16
        : radius * 0.12;
    for (final dx in [-spread, spread]) {
      canvas.drawCircle(
        Offset(center.dx + dx, eyeY),
        eyeR,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(center.dx + dx, eyeY),
        eyeR * 0.55,
        Paint()..color = iris,
      );
    }
    final brow = Paint()
      ..color = AvatarPalette.hairOf(person.colors.hair)
      ..strokeWidth = person.layers.eyebrows == 'avatar-sobrancelhas-03'
          ? 3.2
          : 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx - spread - eyeR, eyeY - eyeR * 1.8),
      Offset(center.dx - spread + eyeR, eyeY - eyeR * 1.5),
      brow,
    );
    canvas.drawLine(
      Offset(center.dx + spread - eyeR, eyeY - eyeR * 1.5),
      Offset(center.dx + spread + eyeR, eyeY - eyeR * 1.8),
      brow,
    );
    if (person.layers.skinMarks != null) {
      final mark = Paint()..color = const Color(0x668D5524);
      for (final spot in const [
        Offset(-0.2, 0.25),
        Offset(0.15, 0.32),
        Offset(-0.05, 0.38),
      ]) {
        canvas.drawCircle(
          Offset(center.dx + spot.dx * radius, center.dy + spot.dy * radius),
          person.layers.skinMarks == 'avatar-pele-marca-02' ? 2.4 : 1.5,
          mark,
        );
      }
    }
  }

  void _hairBack(
    Canvas canvas,
    String? id,
    Color color,
    double headCy,
    double headR,
    double width,
  ) {
    if (id == null || id == 'avatar-cabelo-08') return;
    final paint = Paint()..color = color;
    final center = Offset(width * 0.5, headCy);
    if (id == 'avatar-cabelo-05' || id == 'avatar-cabelo-06') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx, headCy + headR * 0.9),
            width: headR * 2.3,
            height: headR * 2.4,
          ),
          Radius.circular(headR),
        ),
        paint,
      );
      return;
    }
    canvas.drawCircle(center, headR * 1.12, paint);
  }

  void _hairFront(
    Canvas canvas,
    String? id,
    Color color,
    double headCy,
    double headR,
    double width,
  ) {
    if (id == null) return;
    final paint = Paint()..color = color;
    final center = Offset(width * 0.5, headCy);
    if (id == 'avatar-cabelo-08') {
      canvas.drawCircle(
        Offset(center.dx - headR * 0.75, headCy),
        headR * 0.28,
        paint,
      );
      canvas.drawCircle(
        Offset(center.dx + headR * 0.75, headCy),
        headR * 0.28,
        paint,
      );
      return;
    }
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: headR * 1.05),
      math.pi * 1.05,
      math.pi * 0.9,
      true,
      paint,
    );
    if (id == 'avatar-cabelo-07') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx, headCy - headR * 0.55),
            width: headR * 1.5,
            height: headR * 0.45,
          ),
          const Radius.circular(8),
        ),
        paint,
      );
    }
  }

  void _beard(
    Canvas canvas,
    PersonAvatarRecipe person,
    Offset center,
    double radius,
  ) {
    final id = person.layers.beard;
    if (id == null) return;
    final paint = Paint()..color = AvatarPalette.hairOf(person.colors.beard);
    if (id == 'avatar-barba-02') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx, center.dy + radius * 0.35),
            width: radius * 0.7,
            height: radius * 0.16,
          ),
          const Radius.circular(6),
        ),
        paint,
      );
      return;
    }
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + radius * 0.55),
        width: radius * (id == 'avatar-barba-03' ? 1.3 : 0.9),
        height: radius * (id == 'avatar-barba-03' ? 0.9 : 0.5),
      ),
      paint,
    );
  }

  void _glasses(
    Canvas canvas,
    String? id,
    Offset center,
    double radius,
    Color color,
  ) {
    if (id == null) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, radius * 0.08);
    final y = center.dy - radius * 0.05;
    final dx = radius * 0.38;
    final r = radius * 0.22;
    if (id == 'avatar-oculos-02') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx - dx, y),
            width: r * 2,
            height: r * 1.6,
          ),
          const Radius.circular(3),
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx + dx, y),
            width: r * 2,
            height: r * 1.6,
          ),
          const Radius.circular(3),
        ),
        paint,
      );
    } else {
      canvas.drawCircle(Offset(center.dx - dx, y), r, paint);
      canvas.drawCircle(Offset(center.dx + dx, y), r, paint);
    }
    canvas.drawLine(
      Offset(center.dx - dx + r, y),
      Offset(center.dx + dx - r, y),
      paint,
    );
  }

  void _headwear(
    Canvas canvas,
    String? id,
    double headCy,
    double headR,
    double width,
    Color color,
  ) {
    if (id == null) return;
    final center = Offset(width * 0.5, headCy);
    final paint = Paint()..color = color;
    if (id == 'avatar-cabeca-03') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx, headCy - headR * 0.85),
            width: headR * 1.3,
            height: headR * 0.7,
          ),
          Radius.circular(headR),
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx, headCy - headR * 0.5),
            width: headR * 2.2,
            height: headR * 0.22,
          ),
          const Radius.circular(8),
        ),
        paint,
      );
      return;
    }
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, headCy - headR * 0.35),
        width: headR * 2.2,
        height: headR * 1.3,
      ),
      paint,
    );
    if (id == 'avatar-cabeca-01') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx, headCy + headR * 0.85),
            width: headR * 2.1,
            height: headR * 0.9,
          ),
          Radius.circular(headR),
        ),
        paint,
      );
    }
  }

  void _shoes(Canvas canvas, Size size, String? id, Color color) {
    if (id == null) return;
    final paint = Paint()..color = color;
    for (final dx in [0.38, 0.62]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(size.width * dx, size.height * 0.93),
            width: size.width * 0.16,
            height: size.height * 0.06,
          ),
          const Radius.circular(8),
        ),
        paint,
      );
    }
  }

  void _aid(Canvas canvas, Offset ear, double radius, bool right) {
    final paint = Paint()..color = const Color(0xFFB9A5E8);
    canvas.drawCircle(
      Offset(ear.dx + (right ? 2 : -2), ear.dy),
      radius * 0.16,
      paint,
    );
  }

  void _wheelchair(Canvas canvas, Size size, {required bool behind}) {
    final paint = Paint()
      ..color = const Color(0xFF263D42)
      ..style = behind ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = 2;
    if (behind) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(size.width * 0.5, size.height * 0.62),
            width: size.width * 0.5,
            height: size.height * 0.18,
          ),
          const Radius.circular(8),
        ),
        Paint()..color = const Color(0xFF647A7B),
      );
      return;
    }
    canvas.drawCircle(
      Offset(size.width * 0.32, size.height * 0.78),
      size.width * 0.1,
      paint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.7, size.height * 0.78),
      size.width * 0.1,
      paint,
    );
  }

  void _animal(Canvas canvas, Size size, AnimalAvatarRecipe animal) {
    final w = size.width;
    final h = size.height;
    final full = view == AvatarView.corpoInteiro;
    final colors = animal.coat.colors;
    final base = AvatarPalette.coatOf(colors.isEmpty ? null : colors.first);
    final cat = animal.species == 'gato';
    final large = animal.layers.shape.endsWith('03');
    final bodyW = w * (large ? 0.72 : 0.58);
    final body = Offset(w * 0.5, full ? h * 0.62 : h * 0.68);
    canvas.drawOval(
      Rect.fromCenter(
        center: body,
        width: bodyW,
        height: h * (full ? 0.42 : 0.34),
      ),
      Paint()..color = base,
    );
    final head = Offset(w * 0.5, full ? h * 0.3 : h * 0.36);
    final headR = w * 0.2;
    canvas.drawCircle(head, headR, Paint()..color = base);
    _ears(canvas, animal, head, headR, cat);
    if (colors.length > 1) {
      _spots(canvas, body, bodyW, colors.sublist(1));
    }
    final iris = AvatarPalette.irisOf(animal.colors.eyes);
    final eyeR = animal.layers.eyes == 'animal-olhos-02'
        ? headR * 0.14
        : headR * 0.18;
    for (final dx in [-0.35, 0.35]) {
      canvas.drawCircle(
        Offset(head.dx + dx * headR, head.dy),
        eyeR,
        Paint()..color = iris,
      );
    }
    if (animal.layers.harness != null) {
      canvas.drawOval(
        Rect.fromCenter(center: body, width: bodyW * 0.55, height: h * 0.12),
        Paint()
          ..color = AvatarPalette.clothesOf(animal.colors.harness)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
    }
    if (animal.layers.collar != null) {
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(head.dx, head.dy + headR * 0.75),
          radius: headR * 0.7,
        ),
        0.2,
        math.pi - 0.4,
        false,
        Paint()
          ..color = AvatarPalette.clothesOf(animal.colors.collar)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(3, w * 0.03),
      );
    }
    if (animal.layers.medal != null) {
      canvas.drawCircle(
        Offset(head.dx, head.dy + headR * 1.25),
        headR * 0.22,
        Paint()..color = AvatarPalette.clothesOf(animal.colors.medal),
      );
    }
  }

  void _extras(
    Canvas canvas,
    PersonAvatarRecipe person,
    Offset head,
    double radius,
    double width,
  ) {
    for (final id in person.accessories) {
      final paint = Paint()
        ..color = AvatarPalette.clothesOf(person.colors.accessoryColors[id]);
      if (id == 'avatar-acessorio-01') {
        canvas.drawCircle(
          Offset(head.dx - radius, head.dy),
          radius * 0.08,
          paint,
        );
        canvas.drawCircle(
          Offset(head.dx + radius, head.dy),
          radius * 0.08,
          paint,
        );
      } else if (id == 'avatar-acessorio-03') {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(head.dx, head.dy + radius * 1.15),
              width: radius * 1.4,
              height: radius * 0.28,
            ),
            const Radius.circular(8),
          ),
          paint,
        );
      } else if (id == 'avatar-acessorio-04') {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(width * 0.72, head.dy + radius * 1.8),
              width: radius * 0.7,
              height: radius * 0.9,
            ),
            const Radius.circular(8),
          ),
          paint,
        );
      }
    }
  }

  void _ears(
    Canvas canvas,
    AnimalAvatarRecipe animal,
    Offset head,
    double radius,
    bool cat,
  ) {
    final droop = animal.layers.shape == 'animal-cao-forma-01';
    final paint = Paint()
      ..color = AvatarPalette.coatOf(animal.coat.colors.first);
    if (cat || !droop) {
      final path = Path()
        ..moveTo(head.dx - radius * 0.4, head.dy - radius * 0.4)
        ..lineTo(head.dx - radius * 0.85, head.dy - radius * 1.35)
        ..lineTo(head.dx - radius * 0.05, head.dy - radius * 0.7)
        ..close();
      canvas.drawPath(path, paint);
      final pathRight = Path()
        ..moveTo(head.dx + radius * 0.4, head.dy - radius * 0.4)
        ..lineTo(head.dx + radius * 0.85, head.dy - radius * 1.35)
        ..lineTo(head.dx + radius * 0.05, head.dy - radius * 0.7)
        ..close();
      canvas.drawPath(pathRight, paint);
      return;
    }
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(head.dx - radius * 0.85, head.dy + radius * 0.1),
        width: radius * 0.55,
        height: radius * 0.9,
      ),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(head.dx + radius * 0.85, head.dy + radius * 0.1),
        width: radius * 0.55,
        height: radius * 0.9,
      ),
      paint,
    );
  }

  void _spots(Canvas canvas, Offset body, double bodyW, List<String> extras) {
    var index = 0;
    for (final id in extras) {
      final paint = Paint()..color = AvatarPalette.coatOf(id);
      canvas.drawCircle(
        Offset(body.dx - bodyW * 0.18 + index * bodyW * 0.28, body.dy - 6),
        bodyW * 0.12,
        paint,
      );
      canvas.drawCircle(
        Offset(body.dx + bodyW * 0.05, body.dy + 14 + index * 4),
        bodyW * 0.08,
        paint,
      );
      index += 1;
    }
  }

  @override
  bool shouldRepaint(covariant _PreviewPainter oldDelegate) =>
      oldDelegate.recipe != recipe || oldDelegate.view != view;
}
