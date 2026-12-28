part of 'avatar_painter.dart';

class _Animal extends _Art<AnimalAvatarRecipe> {
  _Animal(Canvas canvas, AnimalAvatarRecipe r)
    : super(canvas, r, r.layers.toJson());
  @override
  late final iris = AvatarPalette.irisOf(r.colors.eyes);
  late final cat = r.species == AvatarCatalog.cat;
  late final fluffy = cat && part('shape') == 1;
  late final upright = cat || part('shape') == 2;
  late final fur = r.coat.colors.map(AvatarPalette.coatOf).toList();
  late final harness = cloth(r.colors.harness, _teal);
  late final base = fur.first;
  late final patch = fur.length > 1 ? fur[1] : base;
  late final other = fur.last;
  void draw(bool portrait) {
    if (!portrait) {
      final scale = cat
          ? 0.86
          : part('shape') == 2
          ? 0.74
          : part('shape') == 3
          ? 1.09
          : .94;
      canvas.translate(0, 20 * (1 - scale));
      canvas.scale(scale);
      shadow(127, 146);
    }
    arc(
      26,
      107,
      cat ? 103 : 82,
      111,
      cat ? 72 : 85,
      cat ? 42 : 68,
      _shade(patch),
      19,
    );
    arc(26, 105, cat ? 103 : 82, 109, cat ? 72 : 85, cat ? 42 : 68, patch, 15);
    sides((s) {
      oval(s * 37, 103, 23, 23, other);
      oval(s * 42, 119, 19, 9, base);
    });
    oval(0, 77, 46, 53, base);
    oval(-25, 79, 18, 23, patch);
    if (fluffy) {
      sides(
        (s) => shape(
          Path()
            ..moveTo(s * 40, 44)
            ..lineTo(s * 50, 70)
            ..lineTo(s * 37, 65)
            ..lineTo(s * 35, 87)
            ..lineTo(0, 64)
            ..close(),
          base,
        ),
      );
    }
    sides((s) {
      box(s * 19 - 12, 80, 24, 46, 12, base);
      oval(s * 19, 121, 15, 10, base);
      for (final dx in [-4.0, 4.0]) {
        stroke(s * 19 + dx, 124, s * 19 + dx, 129, _shade(base, .29), 1.5);
      }
      final ear = s < 0 ? patch : other;
      if (upright) {
        shape(
          Path()
            ..moveTo(s * 12, -37)
            ..quadraticBezierTo(s * 34, -68, s * 49, -70)
            ..quadraticBezierTo(s * 62, -46, s * 49, -6)
            ..close(),
          ear,
        );
        shape(
          Path()
            ..moveTo(s * 24, -35)
            ..lineTo(s * 46, -60)
            ..quadraticBezierTo(s * 52, -42, s * 45, -20)
            ..close(),
          const Color(0xFFF39A8B),
        );
      } else {
        shape(
          Path()
            ..moveTo(s * 25, -39)
            ..cubicTo(s * 58, -51, s * 81, 0, s * 68, 21)
            ..quadraticBezierTo(s * 53, 51, s * 39, 11)
            ..close(),
          _shade(ear, .14),
        );
      }
    });
    if (fluffy) {
      sides((s) {
        for (var i = 0; i < 3; i++) {
          shape(
            Path()
              ..moveTo(s * 41, -23 + 16.0 * i)
              ..quadraticBezierTo(s * 56, -9 + 16.0 * i, s * 63, -6 + 16.0 * i)
              ..quadraticBezierTo(s * 42, 12 + 16.0 * i, s * 32, 12 + 16.0 * i)
              ..close(),
            s < 0 ? patch : other,
          );
        }
      });
    }
    final head = Path()..addOval(const Rect.fromLTRB(-52, -49, 52, 48));
    shape(head, base);
    if (fur.length > 1) {
      canvas.save();
      canvas.clipPath(head);
      sides((s) {
        shape(
          Path()
            ..moveTo(s * 3, -50)
            ..cubicTo(s * 17, -20, s * 2, 24, s * 44, 18)
            ..lineTo(s * 65, 9)
            ..lineTo(s * 65, -53)
            ..close(),
          s < 0 ? patch : other,
        );
      });
      canvas.restore();
    }
    sides((s) {
      eye(s * 21, -4, 12, 13, almond: part('eyes') == 2);
      arc(
        s * 11,
        -23,
        s * 20,
        -32,
        s * 31,
        -23,
        _shade(s < 0 ? patch : other, .68),
        3.7,
      );
    });
    oval(0, 26, 14, 13, _dark);
    oval(0, 33, 9, 7, const Color(0xFFEB8079));
    sides((s) {
      oval(s * 10, 19, 16, 11, _light(base, .25));
      if (cat) {
        for (var i = 0; i < 3; i++) {
          stroke(
            18 * s,
            16.0 + i * 4,
            s * 55,
            10.0 + i * 10,
            _shade(base, .42),
            1.2,
          );
        }
      }
    });
    shape(
      Path()
        ..moveTo(-9, 11)
        ..cubicTo(-10, 5, 10, 5, 9, 11)
        ..quadraticBezierTo(0, 25, -9, 11)
        ..close(),
      cat ? const Color(0xFFEA847F) : _dark,
    );
    if (part('collar') != 0) {
      arc(-37, 40, 0, 56, 37, 40, cloth(r.colors.collar, _teal), 9);
    }
    if (part('harness') != 0) {
      sides((s) => stroke(s * 36, 55, 0, 84, _shade(harness), 10));
      arc(-40, 84, 0, 94, 40, 84, harness, 8);
    }
    if (part('medal') != 0) {
      final y = part('collar') != 0 ? 60.0 : 89.0;
      final medal = cloth(r.colors.medal, _gold);
      stroke(0, y - 11, 0, y, medal, 4);
      oval(0, y, 9, 9, medal);
      dot(-2, y - 3, 2, _white);
    }
  }
}
