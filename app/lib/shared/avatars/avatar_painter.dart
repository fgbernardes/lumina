import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/lumina_tokens.dart';
import '../../domain/models/avatar_catalog.dart';
import '../../domain/models/avatar_recipe.dart';
import 'avatar_palette.dart';

part 'avatar_person.dart';
part 'avatar_animal.dart';

/// Desenho em código de um avatar. Serve para o que ainda não tem peças
/// ilustradas: os animais, quem está sentado e quem usa cadeira de rodas.
class AvatarPainter extends CustomPainter {
  const AvatarPainter({required this.recipe, required this.portrait});
  final AvatarRecipe recipe;
  final bool portrait;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final animal = recipe is AnimalAvatarRecipe;
    final radius = portrait ? (animal ? 94.0 : 78.0) : (animal ? 130.0 : 155.0);
    // De corpo inteiro o desenho é mais alto do que largo.
    final reach = portrait ? radius : radius * 0.74;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(math.min(size.height / (2 * radius), size.width / (2 * reach)))
      ..translate(
        0,
        portrait
            ? -3
            : animal
            ? -26
            : -78,
      );
    switch (recipe) {
      case final PersonAvatarRecipe person:
        _Person(canvas, person).draw(portrait);
      case final AnimalAvatarRecipe pet:
        _Animal(canvas, pet).draw(portrait);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(AvatarPainter old) =>
      old.recipe != recipe || old.portrait != portrait;
}

const _ink = LuminaTokens.azulPetroleo;
const _white = LuminaTokens.superficie;
const _gold = LuminaTokens.ambarBrilho;
const _dark = Color(0xFF281929);
const _teal = LuminaTokens.verdeProfundo;
Color _shade(Color c, [double t = .25]) => Color.lerp(c, _dark, t)!;
Color _light(Color c, [double t = .28]) => Color.lerp(c, _white, t)!;

abstract class _Art<T extends AvatarRecipe> {
  _Art(this.canvas, this.r, this._layers);
  final Canvas canvas;
  final T r;
  final Map<String, Object?> _layers;

  /// Cor dos olhos.
  Color get iris;

  /// Número da peça escolhida numa camada, ou zero se não há nenhuma.
  int part(String key) => int.tryParse('${_layers[key]}'.split('-').last) ?? 0;

  /// Cor de roupa ou acessório, ou [fallback] se não se escolheu nenhuma.
  Color cloth(String? id, Color fallback) =>
      id == null ? fallback : AvatarPalette.clothesOf(id);
  void sides(void Function(double s) draw) {
    for (final s in [-1.0, 1.0]) {
      draw(s);
    }
  }

  void shape(Path path, Color c, {bool flat = false, double edge = .85}) {
    final paint = Paint()..color = c;
    if (!flat) {
      paint.shader = RadialGradient(
        center: const Alignment(-.28, -.48),
        radius: .86,
        colors: [_light(c, .17), c, _shade(c, .36)],
        stops: const [0, .54, 1],
      ).createShader(path.getBounds());
    }
    canvas.drawPath(path, paint);
    if (edge > 0) line(path, _ink.withValues(alpha: .48), edge);
  }

  void oval(
    double x,
    double y,
    double w,
    double h,
    Color c, {
    bool flat = false,
    double edge = .75,
  }) => shape(
    Path()..addOval(
      Rect.fromCenter(center: Offset(x, y), width: 2 * w, height: 2 * h),
    ),
    c,
    flat: flat,
    edge: edge,
  );
  void dot(double x, double y, double radius, Color c) =>
      canvas.drawCircle(Offset(x, y), radius, Paint()..color = c);
  void box(double x, double y, double w, double h, double radius, Color c) =>
      shape(
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(radius),
          ),
        ),
        c,
      );
  void line(Path p, Color c, double width) => canvas.drawPath(
    p,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = c
      ..strokeWidth = width,
  );
  void stroke(double x, double y, double a, double b, Color c, double w) =>
      line(
        Path()
          ..moveTo(x, y)
          ..lineTo(a, b),
        c,
        w,
      );
  void arc(
    double x,
    double y,
    double a,
    double b,
    double u,
    double v,
    Color c,
    double w,
  ) => line(
    Path()
      ..moveTo(x, y)
      ..quadraticBezierTo(a, b, u, v),
    c,
    w,
  );
  void shadow(double y, double width) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, y), width: width, height: 10),
      Paint()
        ..color = _ink.withValues(alpha: .24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }

  void eye(double x, double y, double w, double h, {bool almond = false}) {
    final path = almond
        ? (Path()
            ..moveTo(x - w, y)
            ..cubicTo(
              x - w * .5,
              y - h * 1.5,
              x + w * .7,
              y - h * 1.35,
              x + w,
              y,
            )
            ..cubicTo(
              x + w * .6,
              y + h * 1.2,
              x - w * .6,
              y + h * 1.2,
              x - w,
              y,
            )
            ..close())
        : (Path()..addOval(
            Rect.fromCenter(center: Offset(x, y), width: w * 2, height: h * 2),
          ));
    shape(path, _white);
    canvas.save();
    canvas.clipPath(path);
    final radius = math.min(w * .8, h * .94);
    final cx = x - x.sign * 1.2;
    dot(cx, y, radius, _dark);
    dot(cx, y, radius * .87, iris);
    dot(cx, y - .75, radius * .63, _dark);
    dot(cx - radius * .32, y - radius * .48, radius * .24, _white);
    dot(cx + radius * .42, y + radius * .28, radius * .11, _white);
    canvas.restore();
    arc(x - w, y - 1, x, y - h * (almond ? 2 : 1.88), x + w, y - 1, _dark, 1.9);
  }
}
