import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../../domain/models/avatar_recipe.dart';
import '../recolor/recolor_image.dart';
import 'avatar_palette.dart';
import 'avatar_pieces.dart';

/// Tela em que as peças foram desenhadas. Todas têm o mesmo enquadramento.
const _center = 416.0;
const _neck = 290.0;
const _shoulders = 336.0;
const _ground = 1185.0;

/// O que se vê de cada vista, nas medidas da tela.
const avatarPortraitBox = Rect.fromLTRB(225, 22, 607, 404);
const avatarBodyBox = Rect.fromLTRB(158, 22, 674, 1205);

/// Os avatares ilustrados, já com as cores e a silhueta de cada receita
/// (ADR-066).
///
/// As peças estão em `assets/avatars/`, e `pecas.json` diz onde cada uma assenta
/// e que partes mudam de cor. Cada avatar é montado uma vez numa só imagem, que
/// fica guardada: um ecrã com muitas pessoas não volta a pintar as peças.
class AvatarArt extends ChangeNotifier {
  AvatarArt();

  /// A que a app usa. Fica vazia até [load].
  static final instance = AvatarArt();

  static const folder = 'assets/avatars/';
  static const _list = 'assets/avatars/pecas.json';

  /// Avatares montados e peças pintadas que ficam em memória.
  static const _maxAvatars = 40, _maxPieces = 40;

  AssetBundle _bundle = rootBundle;
  Map<String, _Piece> _pieces = const {};
  int _skin = 0;
  final _avatars = <(PersonAvatarRecipe, bool, bool), Future<ui.Image?>>{};
  final _painted = <(String, bool), Future<ui.Image>>{};

  /// Lê a lista de peças que vem com a app.
  Future<void> load([AssetBundle? bundle]) async {
    _bundle = bundle ?? rootBundle;
    _avatars.clear();
    _painted.clear();
    try {
      final json =
          jsonDecode(await _bundle.loadString(_list)) as Map<String, dynamic>;
      _skin = 0xff000000 | int.parse(json['pele'] as String, radix: 16);
      _pieces = (json['pecas'] as Map<String, dynamic>).map(
        (name, piece) => MapEntry(name, _Piece.fromJson(piece)),
      );
    } catch (_) {
      // Sem peças, os avatares são os desenhados em código.
      _pieces = const {};
    }
    notifyListeners();
  }

  /// Verdade se [recipe] se pode mostrar com as peças ilustradas.
  bool canDraw(AvatarRecipe recipe) =>
      recipe is PersonAvatarRecipe &&
      isIllustrated(recipe) &&
      _pieces.isNotEmpty &&
      avatarLayers(recipe).every((l) => _pieces.containsKey(l.piece));

  /// O avatar montado, ou nulo se alguma peça não se conseguiu ler. Com [small]
  /// sai com menos pontos, para os círculos das listas.
  Future<ui.Image?> draw(
    PersonAvatarRecipe recipe, {
    required bool portrait,
    required bool small,
  }) => _remember(_avatars, _maxAvatars, (recipe, portrait, small), () async {
    try {
      return await _compose(recipe, portrait, small);
    } catch (_) {
      // Um ficheiro estragado: vê-se o desenho em código.
      return null;
    }
  });

  /// Guarda o resultado de [make]. O que se usou há mais tempo é o que sai.
  static Future<V> _remember<K, V>(
    Map<K, Future<V>> cache,
    int max,
    K key,
    Future<V> Function() make,
  ) {
    final value = cache.remove(key) ?? make();
    cache[key] = value;
    if (cache.length > max) cache.remove(cache.keys.first);
    return value;
  }

  Future<ui.Image> _paint(AvatarLayer layer, bool small) =>
      _remember(_painted, _maxPieces, (layer.id, small), () {
        final piece = _pieces[layer.piece]!;
        String mask(String part) => '$folder${layer.piece}.mask.$part.png';
        final masks = <String, int>{};
        int? whole;
        for (final MapEntry(key: part, value: argb) in layer.colors.entries) {
          if (piece.masks.contains(part)) {
            masks[mask(part)] = argb;
          } else {
            whole = argb;
          }
        }
        final longest = piece.box.longestSide;
        return loadRecolored(
          _bundle,
          '$folder${layer.piece}.png',
          parts: masks,
          whole: whole,
          // A pele da cara e a das pálpebras partem do mesmo tom.
          origins: {mask('skin'): _skin},
          maxSide: math.max(8, (longest * _scale(small)).round()),
        );
      });

  static double _scale(bool small) => small ? 0.4 : 1;

  Future<ui.Image> _compose(
    PersonAvatarRecipe recipe,
    bool portrait,
    bool small,
  ) async {
    final figure = _Figure(recipe);
    final view = portrait ? avatarPortraitBox : avatarBodyBox;
    final layers = [
      for (final layer in avatarLayers(recipe))
        if (figure.reaches(_pieces[layer.piece]!.box, view)) layer,
    ];
    final images = await Future.wait([
      for (final layer in layers) _paint(layer, small),
    ]);
    final scale = _scale(small);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..scale(scale)
      ..translate(-view.left, -view.top);
    if (!portrait) figure.paintShadow(canvas);
    final coat = layers.any((l) => l.piece == 'casaco-1');
    for (final (i, layer) in layers.indexed) {
      final box = _pieces[layer.piece]!.box;
      // Por baixo do casaco só se vê o peito, e nunca as mangas.
      final chest = coat && layer.colors.containsKey('top');
      canvas.save();
      if (chest) canvas.clipRect(figure.chest);
      figure.paint(canvas, images[i], box);
      canvas.restore();
      if (layer.piece == 'base') figure.paintMarks(canvas, images[i], box);
      if (layer.piece.startsWith('olhos')) figure.paintAge(canvas);
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (view.width * scale).round(),
      (view.height * scale).round(),
    );
    picture.dispose();
    return image;
  }
}

class _Piece {
  _Piece.fromJson(Map<String, dynamic> json)
    : box = Rect.fromLTWH(
        (json['x'] as num).toDouble(),
        (json['y'] as num).toDouble(),
        (json['w'] as num).toDouble(),
        (json['h'] as num).toDouble(),
      ),
      masks = {
        for (final MapEntry(:key, :value)
            in (json['partes'] as Map<String, dynamic>).entries)
          if (value == 'mascara') key,
      };

  final Rect box;

  /// Partes com máscara. Numa peça sem máscara, a cor é a da peça toda.
  final Set<String> masks;
}

/// A silhueta de uma pessoa. As peças são as mesmas para todas: o que muda é a
/// largura do rosto e do corpo e a altura do corpo. Todas as peças passam pela
/// mesma conta, e por isso a roupa acompanha sempre o corpo.
class _Figure {
  _Figure(this.recipe)
    : _face = switch (recipe.layers.face) {
        'avatar-rosto-02' => 0.94,
        'avatar-rosto-03' => 1.06,
        _ => 1,
      },
      _width =
          switch (recipe.layers.body) {
            'avatar-corpo-02' => 0.9,
            'avatar-corpo-03' => 1.15,
            _ => 1.0,
          } *
          (recipe.ageBand == AvatarAgeBand.crianca ? 0.88 : 1),
      _height = switch (recipe.ageBand) {
        AvatarAgeBand.crianca => 0.72,
        AvatarAgeBand.jovem => 0.92,
        AvatarAgeBand.adulto => 1,
        AvatarAgeBand.pessoaMaisVelha => 0.97,
      };

  final PersonAvatarRecipe recipe;
  final double _face, _width, _height;

  Color get _skin => AvatarPalette.skinOf(recipe.colors.skin);

  double _x(double x, double y) {
    final t = ((y - _neck) / (_shoulders - _neck)).clamp(0.0, 1.0);
    final smooth = t * t * (3 - 2 * t);
    return _center + (x - _center) * (_face + (_width - _face) * smooth);
  }

  double _y(double y) => y <= _neck ? y : _neck + (y - _neck) * _height;

  /// Quanto o corpo inteiro desce para os pés assentarem no chão.
  double get _drop => _ground - _y(_ground);

  Rect get chest =>
      Rect.fromLTRB(_x(327, _shoulders), 0, _x(505, _shoulders), _ground);

  bool reaches(Rect piece, Rect view) =>
      view != avatarPortraitBox || _y(piece.top) < view.bottom;

  void paintShadow(Canvas canvas) {
    canvas
      ..translate(0, _drop)
      ..drawOval(
        Rect.fromCenter(
          center: Offset(_center, _y(_ground) - 8),
          width: 330 * _width,
          height: 34,
        ),
        Paint()
          ..color = const Color(0x33263D42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
  }

  /// Desenha a peça numa rede de quadrados pequenos, cada um no seu lugar.
  void paint(Canvas canvas, ui.Image image, Rect box) {
    const step = 14.0;
    final columns = math.max(1, (box.width / step).ceil());
    final rows = math.max(1, (box.height / step).ceil());
    final places = <Offset>[];
    final texture = <Offset>[];
    for (var r = 0; r <= rows; r++) {
      final y = box.top + box.height * r / rows;
      for (var c = 0; c <= columns; c++) {
        final x = box.left + box.width * c / columns;
        places.add(Offset(_x(x, y), _y(y)));
        texture.add(Offset(image.width * c / columns, image.height * r / rows));
      }
    }
    final corners = <int>[
      for (var r = 0; r < rows; r++)
        for (var c = 0; c < columns; c++)
          for (final (down, right) in const [
            (0, 0),
            (0, 1),
            (1, 0),
            (0, 1),
            (1, 1),
            (1, 0),
          ])
            (r + down) * (columns + 1) + c + right,
    ];
    canvas.drawVertices(
      ui.Vertices(
        ui.VertexMode.triangles,
        places,
        textureCoordinates: texture,
        indices: corners,
      ),
      BlendMode.srcOver,
      Paint()
        ..shader = ui.ImageShader(
          image,
          TileMode.clamp,
          TileMode.clamp,
          Matrix4.identity().storage,
          filterQuality: FilterQuality.medium,
        ),
    );
  }

  /// Sardas e manchas de vitiligo, só por cima da pele.
  void paintMarks(Canvas canvas, ui.Image base, Rect box) {
    final marks = recipe.layers.skinMarks;
    if (marks == null) return;
    canvas.saveLayer(null, Paint());
    if (marks == 'avatar-pele-marca-01') {
      final freckle = Paint()
        ..color = Color.lerp(_skin, const Color(0xFF281929), .42)!;
      for (final side in const [-1.0, 1.0]) {
        for (var i = 0; i < 9; i++) {
          canvas.drawCircle(
            Offset(
              _x(_center + side * (14 + 5.2 * i), 230),
              226 + (i * 7 % 5) * 3.0,
            ),
            1.7,
            freckle,
          );
        }
      }
    } else {
      final patch = Paint()
        ..color = Color.lerp(_skin, const Color(0xFFFFF8F0), .6)!;
      for (final (x, y, w, h) in const [
        (349.0, 232.0, 17.0, 14.0),
        (360.0, 248.0, 15.0, 13.0),
        (370.0, 262.0, 11.0, 10.0),
        (452.0, 130.0, 17.0, 13.0),
        (441.0, 141.0, 11.0, 9.0),
        (244.0, 620.0, 14.0, 26.0),
        (585.0, 560.0, 12.0, 22.0),
      ]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(_x(x, y), _y(y)),
            width: w * 2,
            height: h * 2,
          ),
          patch,
        );
      }
    }
    canvas.saveLayer(null, Paint()..blendMode = BlendMode.dstIn);
    paint(canvas, base, box);
    canvas
      ..restore()
      ..restore();
  }

  /// Rugas leves de quem é mais velho.
  void paintAge(Canvas canvas) {
    if (recipe.ageBand != AvatarAgeBand.pessoaMaisVelha) return;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2
      ..color = Color.lerp(_skin, const Color(0xFF281929), .34)!;
    for (final side in const [-1.0, 1.0]) {
      for (final (a, b, c) in const [
        (Offset(66, 196), Offset(70, 198), Offset(74, 194)),
        (Offset(65, 202), Offset(69, 206), Offset(73, 205)),
        (Offset(25, 230), Offset(33, 237), Offset(33, 248)),
        (Offset(4, 120), Offset(14, 117), Offset(26, 121)),
      ]) {
        Offset at(Offset p) => Offset(_x(_center + side * p.dx, p.dy), p.dy);
        final (from, bend, to) = (at(a), at(b), at(c));
        canvas.drawPath(
          Path()
            ..moveTo(from.dx, from.dy)
            ..quadraticBezierTo(bend.dx, bend.dy, to.dx, to.dy),
          line,
        );
      }
    }
  }
}
