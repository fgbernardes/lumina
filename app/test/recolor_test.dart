import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/domain/models/decor_parts.dart';
import 'package:lumina/domain/models/plant.dart';
import 'package:lumina/domain/models/zone_decoration.dart';
import 'package:lumina/features/floorplan/decoration/decor_art.dart';
import 'package:lumina/shared/recolor/recolor.dart';
import 'package:lumina/shared/recolor/recolor_image.dart';

import 'source_scan.dart';

const _teal = 0xFF00BFA6;
const _shade = 0xFF008F7C;
const _shine = 0xFF7FE0D3;
const _lavender = 0xFFB9A5E8;
const _amber = 0xFFFFB86B;
const _white = 0xFFFFFFFF;
const _black = 0xFF000000;

Uint8List _rgba(List<int> argb) => Uint8List.fromList([
  for (final c in argb) ...[c >> 16 & 0xff, c >> 8 & 0xff, c & 0xff, c >> 24],
]);

List<int> _argb(Uint8List rgba) => [
  for (var i = 0; i < rgba.length; i += 4)
    rgba[i + 3] << 24 | rgba[i] << 16 | rgba[i + 1] << 8 | rgba[i + 2],
];

double _light(int argb) => Lab.fromArgb(argb).l;

double _hue(int argb) {
  final lab = Lab.fromArgb(argb);
  return math.atan2(lab.b, lab.a);
}

Matcher _near(int argb, [int step = 2]) => predicate<int>(
  (c) => [
    24,
    16,
    8,
    0,
  ].every((s) => ((c >> s & 0xff) - (argb >> s & 0xff)).abs() <= step),
  'perto de ${argb.toRadixString(16)}',
);

/// Uma imagem PNG de [side] por [side], a metade da esquerda de [left].
Future<ByteData> _png(int left, int right, {int side = 8}) async {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    _rgba([
      for (var y = 0; y < side; y++)
        for (var x = 0; x < side; x++) x < side ~/ 2 ? left : right,
    ]),
    side,
    side,
    ui.PixelFormat.rgba8888,
    done.complete,
  );
  final image = await done.future;
  return (await image.toByteData(format: ui.ImageByteFormat.png))!;
}

/// Os primeiros e os últimos pontos da primeira linha.
Future<(int, int)> _ends(ui.Image image) async {
  final all = _argb(
    Uint8List.sublistView(
      (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!,
    ),
  );
  return (all.first, all[image.width - 1]);
}

class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);
  final Map<String, ByteData> files;

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin' || key == 'AssetManifest.bin.json') {
      final data = const StandardMessageCodec().encodeMessage({
        for (final file in files.keys)
          file: [
            {'asset': file},
          ],
      })!;
      if (key == 'AssetManifest.bin') return data;
      final text = json.encode(base64.encode(Uint8List.sublistView(data)));
      return ByteData.sublistView(utf8.encode(text));
    }
    return files[key] ?? (throw StateError('falta $key'));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('motor de cor', () {
    test('a cor de origem passa a ser a cor escolhida', () {
      for (final color in DecorColor.values) {
        final recolor = Recolor.argb(from: _teal, to: color.argb);
        expect(recolor.apply(_teal), _near(color.argb), reason: color.key);
      }
    });

    test('mantém a sombra e o brilho', () {
      for (final color in DecorColor.values) {
        final recolor = Recolor.argb(from: _teal, to: color.argb);
        final shade = _light(recolor.apply(_shade));
        final base = _light(recolor.apply(_teal));
        final shine = _light(recolor.apply(_shine));
        expect(shade, lessThan(base), reason: color.key);
        expect(shine, greaterThan(base), reason: color.key);
        // A sombra é a mesma fração da luz.
        expect(
          shade / base,
          closeTo(_light(_shade) / _light(_teal), 0.02),
          reason: color.key,
        );
      }
      final recolor = Recolor.argb(from: _teal, to: _lavender);
      expect(_hue(recolor.apply(_shade)), closeTo(_hue(_lavender), 0.1));
      expect(recolor.apply(_white), _near(_white));
      expect(recolor.apply(_black), _near(_black));
    });

    test(
      'uma parte escura fica mesmo clara, o que a multiplicação não faz',
      () {
        final recolor = Recolor.argb(from: 0xFF263D42, to: 0xFFF7F5EF);
        expect(_light(recolor.apply(0xFF263D42)), greaterThan(0.9));
      },
    );

    test('uma parte sem cor, como loiça branca, também se pinta', () {
      final recolor = Recolor.argb(from: 0xFFDDDDDD, to: _amber);
      expect(recolor.apply(0xFFDDDDDD), _near(_amber));
      expect(_light(recolor.apply(0xFFAAAAAA)), lessThan(_light(_amber)));
    });

    test('mantém a transparência', () {
      final recolor = Recolor.argb(from: _teal, to: _amber);
      expect(recolor.apply(0x4000BFA6) >>> 24, 0x40);
    });
  });

  group('máscaras', () {
    final image = _rgba([_teal, _teal, _shade, _amber, _teal, 0x00000000]);

    test('o que fica fora da máscara não muda nem um ponto', () {
      final mask = _rgba([_white, _white, _white, _black, _black, _white]);
      final before = Uint8List.fromList(image);
      final out = _argb(
        recolorPixels(image, [RecolorLayer(mask: mask, to: _lavender)]),
      );
      expect(out[0], _near(_lavender));
      expect(_light(out[2]), lessThan(_light(out[0])));
      expect(out.sublist(3), [_amber, _teal, 0]);
      expect(image, before, reason: 'a imagem de origem não se estraga');
    });

    test('o ruído de um JPEG não conta e a orla mistura', () {
      final mask = _rgba([_white, _white, _white, 0xFF0A0A0A, 0xFF808080, 0]);
      final out = _argb(
        recolorPixels(image, [RecolorLayer(mask: mask, to: _lavender)]),
      );
      expect(out[3], _amber);
      expect(out[4], isNot(_teal));
      expect(out[4], isNot(out[0]));
    });

    test('duas partes não se misturam', () {
      final out = _argb(
        recolorPixels(_rgba([_teal, _amber]), [
          RecolorLayer(mask: _rgba([_white, _black]), to: _amber),
          RecolorLayer(mask: _rgba([_black, _white]), to: _teal),
        ]),
      );
      expect(out[0], _near(_amber));
      expect(out[1], _near(_teal));
    });

    test('uma máscara vazia não muda nada', () {
      final mask = _rgba(List.filled(6, _black));
      expect(partColor(image, mask), isNull);
      expect(
        recolorPixels(image, [RecolorLayer(mask: mask, to: _lavender)]),
        image,
      );
    });

    test('uma máscara de outro tamanho é um erro', () {
      expect(
        () => recolorPixels(image, [
          RecolorLayer(mask: _rgba([_white]), to: _lavender),
        ]),
        throwsArgumentError,
      );
    });

    test('contornos e sombras não escurecem a cor da parte', () {
      final rgba = _rgba([
        ...List.filled(60, _teal),
        ...List.filled(25, _shade),
        ...List.filled(15, 0xFF102020),
      ]);
      final mask = _rgba(List.filled(100, _white));
      expect(partColor(rgba, mask)!.l, closeTo(_light(_teal), 0.02));
    });
  });

  group('imagens', () {
    test('pinta uma imagem com uma máscara de outro tamanho', () async {
      final bundle = _Bundle({
        'a.png': await _png(_teal, _amber, side: 16),
        'm.png': await _png(_white, _black, side: 32),
      });
      final (left, right) = await _ends(
        await loadRecolored(bundle, 'a.png', parts: {'m.png': _lavender}),
      );
      expect(left, _near(_lavender, 3));
      expect(right, _near(_amber));
    });

    test('não usa o que a Web não tem', () {
      // `ImageDescriptor.width` falha só na Web, onde estes testes não correm.
      for (final (:path, :source) in libSources()) {
        expect(
          scanDart(source).code,
          isNot(contains('ImageDescriptor')),
          reason: path,
        );
      }
    });

    test('sem máscara pinta a imagem toda', () async {
      final bundle = _Bundle({'a.png': await _png(_teal, _teal)});
      final image = await loadRecolored(bundle, 'a.png', whole: _lavender);
      final (left, right) = await _ends(image);
      expect(left, _near(_lavender, 3));
      expect(right, _near(_lavender, 3));
    });

    test('uma imagem grande encolhe, para poupar memória', () async {
      final bundle = _Bundle({'a.png': await _png(_teal, _amber, side: 64)});
      final image = await loadRecolored(bundle, 'a.png', maxSide: 32);
      expect((image.width, image.height), (32, 32));
    });
  });

  group('imagens dos objetos', () {
    Future<ui.Image?> ready(
      DecorArt art,
      DecorItem item, {
      Map<DecorPart, DecorColor> colors = const {},
      PlantState plant = PlantState.best,
      bool pebbles = false,
    }) async {
      final changed = Completer<void>();
      art.addListener(changed.complete);
      ui.Image? image() =>
          art.imageFor(item, colors: colors, plant: plant, pebbles: pebbles);
      final now = image();
      expect(now, isNull, reason: 'ainda se está a preparar');
      await changed.future.timeout(const Duration(seconds: 10));
      art.removeListener(changed.complete);
      return image();
    }

    test('usa a imagem que houver e pinta-a com a máscara da parte', () async {
      final art = DecorArt();
      await art.load(
        _Bundle({
          'assets/decor/sofa_2.png': await _png(_teal, _amber),
          'assets/decor/sofa_2.mask.fabric.png': await _png(_white, _black),
        }),
      );
      expect(await _ends((await ready(art, DecorItem.sofa))!), (_teal, _amber));
      final painted = await ready(
        art,
        DecorItem.sofa,
        colors: {DecorPart.fabric: DecorColor.lavender},
      );
      final (left, right) = await _ends(painted!);
      expect(left, _near(_lavender, 3));
      expect(right, _amber);
      // Sem máscara das almofadas, ou sem imagem, fica o desenho em código.
      expect(
        art.imageFor(
          DecorItem.sofa,
          colors: {DecorPart.cushions: DecorColor.teal},
        ),
        isNull,
      );
      expect(art.imageFor(DecorItem.chair), isNull);
    });

    test('uma planta tem uma imagem verde e outra murcha', () async {
      final art = DecorArt();
      await art.load(
        _Bundle({
          'assets/decor/plant_fern.green.png': await _png(_teal, _teal),
          'assets/decor/plant_fern.wilted.png': await _png(_amber, _amber),
        }),
      );
      final green = await ready(art, DecorItem.fern);
      final wilted = await ready(
        art,
        DecorItem.fern,
        plant: const PlantState(size: PlantSize.small, wilted: true),
      );
      expect((await _ends(green!)).$1, _teal);
      expect((await _ends(wilted!)).$1, _amber);
    });

    test('as pedras só ficam onde a máscara mostra terra', () async {
      final art = DecorArt();
      await art.load(
        _Bundle({
          'assets/decor/plant_fern.green.png': await _png(_teal, _teal),
          'assets/decor/plant_fern.green.mask.soil.png': await _png(
            _white,
            _black,
          ),
          'assets/decor/plant_cactus.green.png': await _png(_teal, _teal),
        }),
      );
      final (soil, leaves) = await _ends(
        (await ready(art, DecorItem.fern, pebbles: true))!,
      );
      expect(soil, isNot(_teal));
      expect(leaves, _teal);
      // Sem máscara da terra, as pedras são as do desenho em código.
      expect(art.imageFor(DecorItem.cactus, pebbles: true), isNull);
    });
  });
}
