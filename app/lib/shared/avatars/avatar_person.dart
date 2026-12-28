part of 'avatar_painter.dart';

class _Person extends _Art<PersonAvatarRecipe> {
  _Person(Canvas canvas, PersonAvatarRecipe r)
    : super(canvas, r, r.layers.toJson());
  late final skin = AvatarPalette.skinOf(r.colors.skin);
  late final hair = AvatarPalette.hairOf(r.colors.hair);
  @override
  late final iris = AvatarPalette.irisOf(r.colors.eyes);
  late final top = part('outfit') == 0
      ? cloth(r.colors.top, _teal)
      : cloth(r.colors.outfit, _teal);
  late final bottom = part('outfit') == 0 ? cloth(r.colors.bottom, _ink) : top;
  late final coat = cloth(r.colors.outerwear, _ink);
  late final shoe = cloth(r.colors.shoes, _ink);
  late final frame = cloth(r.colors.glasses, _ink);
  late final headCloth = cloth(r.colors.headwear, _teal);
  Color accessory(String id, Color fallback) =>
      cloth(r.colors.accessoryColors[id], fallback);
  late final packColor = accessory('avatar-acessorio-04', _ink);
  late final scarf = accessory('avatar-acessorio-03', _teal);
  late final cap = part('headwear');
  late final style = cap == 1 || cap == 2 ? 0 : part('hair');
  late final seated = part('pose') == 2;
  late final chair = r.supports.contains('avatar-apoio-cadeira-01');
  late final cane = r.supports.contains('avatar-apoio-bengala-01');
  late final pack = r.accessories.contains('avatar-acessorio-04');
  late final width = [1.0, 1.0, .83, 1.21][part('body')];
  late final height = switch (r.ageBand) {
    AvatarAgeBand.crianca => .69,
    AvatarAgeBand.jovem => .91,
    AvatarAgeBand.adulto => 1.0,
    AvatarAgeBand.pessoaMaisVelha => .97,
  };
  late final foot = seated ? 196.0 : 214.0;
  void bodySpace(void Function() paint) {
    canvas.save();
    canvas.translate(0, 40);
    canvas.scale(width, height);
    canvas.translate(0, -40);
    paint();
    canvas.restore();
  }

  void draw(bool portrait) {
    if (!portrait) {
      canvas.translate(0, (214 - 40 - (foot - 40) * height) * .51);
      shadow(40 + (foot - 40) * height, 139 * width);
    }
    bodySpace(() {
      if (chair) {
        box(-54, 70, 108, 81, 12, _ink);
        sides((s) {
          oval(s * 56, 144, 21, 53, _dark);
          oval(s * 56, 144, 16, 46, LuminaTokens.bordaSuave);
          oval(s * 56, 144, 14, 43, _ink);
          for (var i = 0; i < 12; i++) {
            final a = i * math.pi / 6;
            stroke(
              s * 56,
              144,
              s * 56 + 14 * math.cos(a),
              144 + 43 * math.sin(a),
              LuminaTokens.borda,
              1.4,
            );
          }
          oval(s * 56, 144, 5, 8, LuminaTokens.bordaSuave);
        });
      }
      if (pack) box(-49, 56, 98, 70, 18, _shade(packColor));
    });
    if (cap == 1) oval(0, 6, 56, 67, _shade(headCloth));
    if ([2, 4, 5, 6, 7].contains(style)) {
      box(
        -50,
        -45,
        100,
        style == 7
            ? 97
            : style == 4
            ? 86
            : 135,
        39,
        hair,
      );
    }
    bodySpace(_limbs);
    box(-14, 28, 28, 39, 11, skin);
    _face();
    bodySpace(_clothes);
    _hair();
    _headwear();
    _glasses();
    bodySpace(_supports);
    _details();
  }

  void _limbs() {
    sides((s) {
      final x = s * 20;
      final knee = seated ? 144.0 : 156.0;
      stroke(x, knee - 21, x, foot - 9, _shade(skin), 24);
      stroke(x, knee - 21, x, foot - 9, skin, 22);
      oval(x + s * 3, foot - 6, 15, 7, skin);
      final end = cane && s > 0
          ? 61.0
          : seated
          ? 37.0
          : 46.0;
      final y = cane && s > 0
          ? 125.0
          : seated
          ? 129.0
          : 136.0;
      for (final (c, w) in [(_shade(skin), 19.0), (skin, 17.0)]) {
        arc(31 * s, 69, 55 * s, 101, end * s, y, c, w);
      }
      oval(end * s, y, 10, 13, skin);
      oval((end - 6) * s, y - 3, 5, 7, skin);
    });
  }

  void _clothes() {
    final long = part('bottom') == 1 || part('outfit') == 1;
    final skirt = part('bottom') == 2 || part('outfit') == 2;
    final hoodie = part('top') == 1;
    final shirt = part('top') == 3;
    final outer = part('outerwear');
    if (skirt) {
      shape(
        Path()
          ..moveTo(-32, 110)
          ..lineTo(32, 110)
          ..lineTo(44, 164)
          ..quadraticBezierTo(0, 174, -44, 164)
          ..close(),
        bottom,
      );
      for (final x in [-22.0, 0.0, 22.0]) {
        stroke(x, 129, x * 1.35, 162, _shade(bottom, .14), 2);
      }
    } else {
      box(-35, 108, 70, 32, 12, bottom);
      sides((s) {
        box(s * 19 - 16, 121, 32, (long ? foot - 12 : 159) - 121, 10, bottom);
        stroke(
          s * 29,
          136,
          s * 29,
          long ? foot - 21 : 151,
          _light(bottom, .18),
          1.6,
        );
        if (long) box(s * 19 - 16, foot - 22, 32, 10, 4, _light(bottom, .1));
        if (seated) {
          box(19 * s - 18, 115, 36, 35, 13, _light(bottom, .06));
          arc(
            19 * s - 12,
            146,
            19 * s,
            152,
            19 * s + 12,
            146,
            _shade(bottom),
            2,
          );
        }
      });
    }
    if (hoodie) oval(0, 58, 43, 16, _shade(top));
    final blouse = part('outfit') == 1 ? _white : top;
    sides((s) {
      final sleeve = outer == 1 ? coat : blouse;
      final full = outer == 1 || hoodie;
      final end = cane && s > 0
          ? 57.0
          : seated
          ? 42.0
          : 47.0;
      final path = Path()
        ..moveTo(s * 29, 68)
        ..quadraticBezierTo(s * 43, 83, s * 45, 94);
      if (full) path.lineTo(end * s, 115);
      line(path, _shade(sleeve, .4), 24);
      line(path, sleeve, 22);
      stroke(
        39 * s,
        full ? 113 : 92,
        (full ? end + 8 : 53) * s,
        full ? 111 : 87,
        _shade(sleeve, .19),
        6,
      );
    });
    shape(
      Path()
        ..moveTo(-14, 50)
        ..quadraticBezierTo(0, 68, 14, 50)
        ..quadraticBezierTo(40, 54, 36, 77)
        ..lineTo(35, 119)
        ..quadraticBezierTo(0, 126, -35, 119)
        ..lineTo(-36, 77)
        ..quadraticBezierTo(-40, 54, -14, 50)
        ..close(),
      blouse,
    );
    if (hoodie) {
      box(-23, 96, 46, 19, 7, _shade(top, .11));
      sides((s) {
        stroke(s * 10, 62, s * 12, 83, _white, 2);
        dot(s * 12, 83, 2, _gold);
      });
    }
    if (shirt) {
      stroke(0, 60, 0, 119, _shade(top), 1);
      for (var i = 0; i < 4; i++) {
        dot(0, 70 + i * 14, 2, _white);
      }
      sides(
        (s) => shape(
          Path()
            ..moveTo(0, 60)
            ..lineTo(s * 15, 49)
            ..lineTo(s * 23, 56)
            ..lineTo(s * 12, 70)
            ..close(),
          _light(top),
        ),
      );
    }
    if (part('outfit') == 1) {
      box(-26, 76, 52, 48, 5, top);
      sides((s) {
        stroke(s * 22, 55, s * 19, 81, top, 9);
        dot(s * 19, 81, 3, _gold);
      });
      box(-13, 89, 26, 18, 6, _shade(top, .15));
    }
    if (part('outfit') == 2) box(-35, 111, 70, 8, 3, _shade(top));
    sides((s) {
      if (outer > 0) {
        shape(
          Path()
            ..moveTo(s * 19, 51)
            ..quadraticBezierTo(s * 39, 54, s * 37, 76)
            ..lineTo(s * 38, 126)
            ..lineTo(s * 7, 127)
            ..lineTo(s * 9, 82)
            ..close(),
          coat,
        );
        stroke(s * 11, 84, s * 9, 122, _light(coat), 2);
      }
      if (pack) arc(s * 28, 57, s * 36, 79, s * 30, 102, _shade(packColor), 7);
      final kind = part('shoes');
      if (kind == 0) return;
      final x = s * 21;
      if (kind == 2) box(x - 14, foot - 31, 28, 29, 6, _shade(shoe, .12));
      if (kind == 3) {
        stroke(x - 9, foot - 7, x + 10, foot - 7, shoe, 6);
      } else {
        box(x - 17, foot - 16, 34, 17, 8, shoe);
        for (var i = 0; i < 2; i++) {
          stroke(
            x - 6,
            foot - 14 + 4 * i,
            x + 6,
            foot - 14 + 4 * i,
            _white,
            1.8,
          );
        }
      }
      box(x - 18, foot - 4, 36, 5, 2, kind == 1 ? _white : _dark);
    });
  }

  void _supports() {
    if (chair) {
      sides((s) {
        box(s * 47 - 10, 116, 20, 8, 4, _dark);
        stroke(s * 50, 126, s * 43, 188, LuminaTokens.borda, 5);
        oval(s * 43, 188, 7, 10, _dark);
        dot(s * 43, 188, 3, _gold);
        box(s * 21 - 18, 196, 36, 4, 2, _ink);
        arc(s * 60, 101, s * 89, 143, s * 60, 187, LuminaTokens.bordaSuave, 3);
      });
    }
    if (cane) {
      stroke(63, 126, 69, foot - 4, Color(0xFF955534), 6);
      arc(52, 127, 64, 116, 70, 127, _dark, 7);
      box(65, foot - 9, 9, 10, 3, _ink);
      oval(60, 124, 7, 5, skin);
    }
  }

  void _face() {
    final face = part('face');
    final w = face == 3
        ? 47.0
        : face == 2
        ? 39.0
        : 43.0;
    sides((s) {
      oval(s * 44, 6, 9, 13, skin);
      oval(s * 46, 7, 4, 7, _shade(skin, .21));
    });
    final chin = face == 2 ? 52.0 : 46.0;
    final contour = Path()
      ..moveTo(0, -49)
      ..cubicTo(w * .9, -49, w, -27, w, 4)
      ..cubicTo(w, 32, w * .56, chin, 0, chin)
      ..cubicTo(-w * .56, chin, -w, 32, -w, 4)
      ..cubicTo(-w, -27, -w * .9, -49, 0, -49)
      ..close();
    shape(contour, skin);
    canvas.save();
    canvas.clipPath(contour);
    sides((s) {
      oval(s * 29, 15, 12, 6, const Color(0x33DB4B42), flat: true, edge: 0);
      if (part('skinMarks') == 1) {
        for (var i = 0; i < 8; i++) {
          dot(
            s * (10 + 3.4 * i),
            11 + (i * 7 % 5) * 1.6,
            1.1,
            _shade(skin, .42),
          );
        }
      }
    });
    if (part('skinMarks') == 2) {
      for (final (x, y, d) in [
        (-38.0, 12.0, 10.0),
        (-30.0, 17.0, 8.0),
        (-26.0, 24.0, 6.0),
        (-29.0, 32.0, 7.0),
        (24.0, -29.0, 9.0),
        (20.0, -21.0, 5.0),
      ]) {
        dot(x, y, d, _light(skin, .56));
      }
    }
    final beard = part('beard');
    final facial = r.colors.beard == null
        ? hair
        : AvatarPalette.hairOf(r.colors.beard);
    if (beard == 1 || beard == 3) {
      final y = beard == 1 ? 40.0 : 36.0;
      shape(
        Path()
          ..moveTo(-w, 1)
          ..quadraticBezierTo(-25, y - 9, -10, y - 4)
          ..quadraticBezierTo(0, y - 1, 10, y - 4)
          ..quadraticBezierTo(25, y - 9, w, 1)
          ..lineTo(52, 57)
          ..lineTo(-52, 57)
          ..close(),
        facial,
      );
    }
    canvas.restore();
    sides((s) {
      final eyes = part('eyes');
      eye(
        s * 18,
        0,
        eyes == 3 ? 12 : 10,
        eyes == 3 ? 11 : 9,
        almond: eyes == 1,
      );
      final brows = part('eyebrows');
      arc(
        s * 8,
        -16,
        s * 17,
        brows == 2 ? -18 : -24,
        s * 29,
        -16,
        _shade(hair, .42),
        brows == 3 ? 6 : 4,
      );
      if (r.ageBand == AvatarAgeBand.pessoaMaisVelha) {
        arc(s * 27, 8, s * 31, 9, s * 34, 6, _shade(skin), 1.2);
        arc(s * 15, 18, s * 20, 20, s * 20, 26, _shade(skin), 1.2);
      }
    });
    oval(0, 11, 6, 4, _shade(skin, .12), edge: 0);
    arc(-4, 12, 0, 16, 4, 12, _shade(skin, .46), 1.4);
    shape(
      Path()
        ..moveTo(-13, 22)
        ..quadraticBezierTo(0, 27, 14, 21)
        ..quadraticBezierTo(1, 38, -13, 22)
        ..close(),
      _shade(skin, .81),
      edge: 0,
    );
    arc(-8, 24, 0, 27, 9, 23, _white, 1.8);
    arc(-5, 32, 0, 34, 5, 31, _light(skin, .21), 1.5);
    if (beard == 2 || beard == 3) {
      sides(
        (s) => shape(
          Path()
            ..moveTo(0, 17)
            ..cubicTo(8 * s, 10, 12 * s, 24, 21 * s, 17)
            ..quadraticBezierTo(15 * s, 28, 0, 20)
            ..close(),
          facial,
        ),
      );
    }
  }

  void _hair() {
    if (style == 0) return;
    sides((s) {
      if (style == 8) {
        shape(
          Path()
            ..moveTo(43 * s, -4)
            ..cubicTo(53 * s, -13, 42 * s, -33, 32 * s, -34)
            ..quadraticBezierTo(35 * s, -12, 43 * s, -4)
            ..close(),
          hair,
        );
      } else {
        oval(40 * s, -18, 7, 16, hair);
      }
      if (style == 2 || style == 6) {
        for (var j = 0; j < 2; j++) {
          final x = s * (40 + 8 * j);
          final y = 39.0 + 5 * j;
          arc(x, -25, x + s * 10, 8, x, y, _shade(hair), 11);
          for (var i = 0; i < 10; i++) {
            final t = i / 10;
            oval(
              x + s * 18 * t * (1 - t) + (style == 6 ? (i.isEven ? 2 : -2) : 0),
              -25 + t * (y + 25),
              5,
              style == 6 ? 5 : 7,
              hair,
              edge: .3,
            );
          }
          oval(x, y, 5, 6, hair);
          stroke(x - 4, y - 8, x + 4, y - 8, style == 2 ? _gold : _teal, 4);
        }
      }
    });
    if (style == 8) return;
    shape(
      Path()
        ..moveTo(-43, -9)
        ..cubicTo(-57, -76, 53, -70, 43, -9)
        ..quadraticBezierTo(33, -24, 24, -34)
        ..quadraticBezierTo(-26, -19, -43, -9)
        ..close(),
      hair,
    );
    if (style == 4 || style == 1 || style == 2) {
      final count = style == 4 ? 13 : 7;
      for (var i = 0; i < count; i++) {
        final t = math.pi * i / (count - 1);
        oval(
          -40 * math.cos(t),
          -28 - 21 * math.sin(t),
          style == 4 ? 11 : 12,
          style == 1 ? 13 : 10,
          hair,
          edge: .4,
        );
      }
      if (style == 4) {
        for (var i = 0; i < 9; i++) {
          final t = math.pi * (i + .5) / 9;
          oval(
            -36 * math.cos(t),
            -22 - 17 * math.sin(t),
            8,
            8,
            hair,
            edge: .25,
          );
        }
      }
      if (style == 1) arc(-30, -44, -13, -22, 14, -49, _light(hair, .18), 5);
    } else if (style == 7) {
      for (var i = -2; i <= 2; i++) {
        oval(i * 13, -37 + i.abs() * 1.5, 10, 14, hair, edge: .3);
      }
    } else {
      arc(-35, -29, -12, -53, 18, -47, _light(hair, .18), 3);
    }
  }

  void _headwear() {
    if (cap == 1) {
      shape(
        Path()
          ..moveTo(0, -62)
          ..cubicTo(-72, -61, -50, 13, -63, 57)
          ..quadraticBezierTo(0, 88, 60, 55)
          ..cubicTo(53, 5, 67, -59, 0, -62)
          ..close()
          ..addOval(const Rect.fromLTRB(-42, -39, 42, 49))
          ..fillType = PathFillType.evenOdd,
        headCloth,
      );
      arc(-46, 23, -12, 70, 48, 52, _shade(headCloth, .35), 4);
      arc(-42, 45, -7, 68, 31, 61, _light(headCloth), 2);
    } else if (cap == 2) {
      shape(
        Path()
          ..moveTo(-45, -6)
          ..cubicTo(-79, -80, 75, -86, 45, -6)
          ..quadraticBezierTo(22, -33, 0, -27)
          ..quadraticBezierTo(-28, -39, -45, -6)
          ..close(),
        headCloth,
      );
      arc(-45, -22, -17, -52, 17, -59, _light(headCloth), 5);
      arc(45, -25, 19, -52, -10, -54, _shade(headCloth), 5);
      arc(-6, -32, 7, -46, 25, -49, _light(headCloth), 3);
    } else if (cap == 3) {
      box(-39, -58, 78, 33, 16, headCloth);
      box(-40, -39, 80, 10, 3, _shade(headCloth, .45));
      oval(0, -29, 56, 6, headCloth);
    }
  }

  void _glasses() {
    if (part('glasses') == 0) return;
    sides((s) {
      final rect = Rect.fromCenter(
        center: Offset(19 * s, 0),
        width: 33,
        height: part('glasses') == 1 ? 32 : 25,
      );
      line(
        Path()..addRRect(
          RRect.fromRectAndRadius(
            rect,
            Radius.circular(part('glasses') == 1 ? 17 : 6),
          ),
        ),
        frame,
        3.3,
      );
      stroke(s * 36, -4, s * 43, -7, frame, 3);
    });
    arc(-3, 0, 0, -3, 3, 0, frame, 3);
  }

  void _details() {
    sides((s) {
      if (r.supports.contains('avatar-apoio-auditivo-0${s < 0 ? 1 : 2}')) {
        arc(s * 43, 0, s * 55, -11, s * 53, 10, _ink, 7);
        arc(s * 43, 0, s * 55, -11, s * 53, 10, LuminaTokens.turquesa, 5);
        dot(s * 45, 6, 3, _teal);
      }
      if (r.accessories.contains('avatar-acessorio-01')) {
        oval(s * 46, 19, 4, 5, accessory('avatar-acessorio-01', _gold));
      }
    });
    if (r.accessories.contains('avatar-acessorio-03')) {
      box(14, 56, 15, 42, 6, scarf);
      arc(-30, 49, 0, 69, 30, 49, scarf, 14);
      arc(-30, 45, 0, 65, 30, 45, _light(scarf), 2);
    }
  }
}
