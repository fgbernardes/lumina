import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/domain/models/plant.dart';
import 'package:lumina/domain/models/zone_decoration.dart';
import 'package:lumina/features/floorplan/decoration/decor_art.dart';
import 'package:lumina/features/floorplan/decoration/decor_pebbles.dart';

const _sofa = 'assets/decor/sofa_2.png';
const _plant = 'assets/decor/plant_fern.green.png';
const _soil = 'assets/decor/plant_fern.green.mask.soil.png';

class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);
  final Map<String, ByteData> files;
  Future<ByteData?> Function(String key)? hook;
  final loads = <String>[];

  @override
  Future<ByteData> load(String key) async {
    loads.add(key);
    if (hook case final h?) {
      final result = await h(key);
      if (result != null) return result;
    }
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage({
        for (final file in files.keys)
          file: [
            {'asset': file},
          ],
      })!;
    }
    return files[key] ?? (throw StateError('falta $key'));
  }
}

Future<ByteData> _png({
  int side = 8,
  ui.Color color = const ui.Color(0xFF00BFA6),
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()),
    ui.Paint()..color = color,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(side, side);
  picture.dispose();
  final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
  image.dispose();
  return data;
}

/// Conta as imagens criadas e libertadas durante um teste.
class _Memory {
  _Memory() {
    FlutterMemoryAllocations.instance.addListener(_onEvent);
  }

  final images = <ui.Image>[];
  final pictures = <ui.Picture>[];
  final disposed = Map<Object, int>.identity();

  void _onEvent(ObjectEvent event) {
    final object = event.object;
    if (event is ObjectCreated) {
      if (object is ui.Image) images.add(object);
      if (object is ui.Picture) pictures.add(object);
    } else if (event is ObjectDisposed) {
      disposed[object] = (disposed[object] ?? 0) + 1;
    }
  }

  List<ui.Image> get alive => [
    for (final image in images)
      if ((disposed[image] ?? 0) == 0) image,
  ];

  void stop() => FlutterMemoryAllocations.instance.removeListener(_onEvent);
}

class _CountingCanvas implements ui.Canvas {
  int draws = 0;

  @override
  void drawOval(ui.Rect rect, ui.Paint paint) {
    draws++;
    if (draws > 2000) throw StateError('Desenho sem fim.');
  }

  @override
  void save() {}

  @override
  void restore() {}

  @override
  void translate(double dx, double dy) {}

  @override
  void rotate(double radians) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _settle() async {
  await Future<void>.delayed(const Duration(milliseconds: 80));
  await pumpEventQueue();
}

Future<void> _until(bool Function() condition) async {
  final end = DateTime.now().add(const Duration(seconds: 5));
  while (!condition()) {
    if (DateTime.now().isAfter(end)) {
      fail('A imagem não ficou pronta a tempo.');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DecorArt art;
  late ByteData small;
  late ByteData large;
  late ByteData white;
  late _Memory memory;
  late int notifications;

  setUpAll(() async {
    small = await _png();
    large = await _png(side: 16);
    white = await _png(color: const ui.Color(0xFFFFFFFF));
  });

  setUp(() {
    art = DecorArt();
    notifications = 0;
    art.addListener(() => notifications++);
    memory = _Memory();
  });

  tearDown(() {
    memory.stop();
    art.dispose();
  });

  Future<ui.Image> ready(DecorItem item, {bool pebbles = false}) async {
    art.imageFor(item, pebbles: pebbles);
    await _until(() => art.imageFor(item, pebbles: pebbles) != null);
    return art.imageFor(item, pebbles: pebbles)!;
  }

  List<(DecorItem, PlantState, String, bool)> fillers() {
    final result = <(DecorItem, PlantState, String, bool)>[];
    for (final item in DecorItem.values) {
      if (item == DecorItem.sofa) continue;
      if (!item.isPlant) {
        result.add((
          item,
          PlantState.best,
          'assets/decor/${item.key}.png',
          false,
        ));
      } else {
        for (final wilted in [false, true]) {
          for (final pebbles in [false, true]) {
            result.add((
              item,
              PlantState(size: PlantSize.large, wilted: wilted),
              'assets/decor/${item.key}${wilted ? '.wilted.png' : '.green.png'}',
              pebbles,
            ));
          }
        }
      }
    }
    expect(result.length, greaterThanOrEqualTo(80));
    return result.take(80).toList();
  }

  void evict() {
    for (final (item, plant, _, pebbles) in fillers()) {
      art.imageFor(item, plant: plant, pebbles: pebbles);
    }
  }

  int fillerImages() =>
      fillers().fold(0, (total, filler) => total + (filler.$4 ? 3 : 1));

  Map<String, ByteData> allFiles() => {
    _sofa: small,
    for (final (_, _, file, pebbles) in fillers()) ...{
      file: large,
      if (pebbles) file.replaceFirst('.png', '.mask.soil.png'): white,
    },
  };

  test('só o carregamento mais recente publica', () async {
    final delay = Completer<void>();
    final old = _Bundle({_sofa: small, _plant: small, _soil: white})
      ..hook = (key) async {
        if (key == 'AssetManifest.bin') await delay.future;
        return null;
      };

    final fOld = art.load(old);
    await art.load(_Bundle({_sofa: large}));
    expect(notifications, 1);
    final image = await ready(DecorItem.sofa);
    expect(image.width, 16);

    delay.complete();
    await fOld;
    expect(notifications, 2);
    expect(art.imageFor(DecorItem.sofa), same(image));
    expect(art.imageFor(DecorItem.fern), isNull);
    await _settle();
    expect(old.loads, ['AssetManifest.bin']);
  });

  test('falha de um carregamento antigo é ignorada', () async {
    final delay = Completer<void>();
    final old = _Bundle({_sofa: small})
      ..hook = (key) async {
        await delay.future;
        throw StateError('falha antiga');
      };
    final fOld = art.load(old);
    final result = expectLater(fOld, completes);
    await art.load(_Bundle({_sofa: large}));
    delay.complete();
    await result;
    expect((await ready(DecorItem.sofa)).width, 16);
  });

  test('enquanto carrega, usa o pacote que estava ativo', () async {
    await art.load(_Bundle({_sofa: small}));
    final delay = Completer<void>();
    final pending = _Bundle({_sofa: large})
      ..hook = (key) async {
        if (key == 'AssetManifest.bin') await delay.future;
        return null;
      };
    final f = art.load(pending);
    expect((await ready(DecorItem.sofa)).width, 8);
    expect(pending.loads, ['AssetManifest.bin']);
    delay.complete();
    await f;
    expect((await ready(DecorItem.sofa)).width, 16);
  });

  test('falha do mais recente mantém o estado anterior', () async {
    final initial = _Bundle({_sofa: small, _plant: small, _soil: white});
    await art.load(initial);
    final sofa = await ready(DecorItem.sofa);
    final before = notifications;
    final error = StateError('falha manifesto');
    final failing = _Bundle({_sofa: large})
      ..hook = (key) async {
        if (key == 'AssetManifest.bin') throw error;
        return null;
      };
    await expectLater(art.load(failing), throwsA(same(error)));
    expect(notifications, before);
    expect(art.imageFor(DecorItem.sofa), same(sofa));
    expect(sofa.debugDisposed, isFalse);

    await ready(DecorItem.fern);
    expect(initial.loads, contains(_plant));
    expect(failing.loads, ['AssetManifest.bin']);
  });

  test('imagem de uma geração anterior é libertada e não é guardada', () async {
    final delay = Completer<void>();
    final old = _Bundle({_sofa: small})
      ..hook = (key) async {
        if (key == _sofa) await delay.future;
        return null;
      };
    await art.load(old);
    art.imageFor(DecorItem.sofa);

    final newDelay = Completer<void>();
    final newer = _Bundle({_sofa: large})
      ..hook = (key) async {
        if (key == _sofa) await newDelay.future;
        return null;
      };
    await art.load(newer);
    art.imageFor(DecorItem.sofa);
    final before = notifications;

    delay.complete();
    await _settle();
    expect(notifications, before);
    expect(memory.images, hasLength(1));
    expect(memory.alive, isEmpty);

    newDelay.complete();
    expect((await ready(DecorItem.sofa)).width, 16);
  });

  test('planta usa a máscara do pacote em que começou', () async {
    final delay = Completer<void>();
    final old = _Bundle({_plant: small, _soil: white})
      ..hook = (key) async {
        if (key == _plant) await delay.future;
        return null;
      };
    await art.load(old);
    art.imageFor(DecorItem.fern, pebbles: true);

    final newer = _Bundle({_plant: large, _soil: white})
      ..hook = (key) async {
        if (key == _soil) throw StateError('máscara de outro pacote');
        return null;
      };
    await art.load(newer);
    final before = notifications;
    delay.complete();
    await _settle();

    expect(old.loads, contains(_soil));
    expect(newer.loads, isNot(contains(_soil)));
    expect(notifications, before);
    expect(memory.images, hasLength(3));
    expect(memory.alive, isEmpty);
  });

  test('falha antiga não altera o pedido novo', () async {
    final delay = Completer<void>();
    final old = _Bundle({_sofa: small})
      ..hook = (key) async {
        if (key == _sofa) {
          await delay.future;
          throw StateError('falha antiga');
        }
        return null;
      };
    await art.load(old);
    art.imageFor(DecorItem.sofa);
    await art.load(_Bundle({_sofa: large}));
    final image = await ready(DecorItem.sofa);
    delay.complete();
    await _settle();
    expect(art.imageFor(DecorItem.sofa), same(image));
    expect(image.debugDisposed, isFalse);
  });

  test('preparação retirada da memória liberta a imagem', () async {
    final delay = Completer<void>();
    final bundle = _Bundle(allFiles())
      ..hook = (key) async {
        if (key == _sofa) await delay.future;
        return null;
      };
    await art.load(bundle);
    art.imageFor(DecorItem.sofa);
    evict();
    await _until(() => memory.images.length >= fillerImages());
    delay.complete();
    await _until(() => memory.images.length >= fillerImages() + 1);
    await _settle();
    expect(memory.images.last.debugDisposed, isTrue);
    // As imagens já prontas que saíram da memória continuam disponíveis.
    expect(memory.images.first.debugDisposed, isFalse);
  });

  test('preparação retirada não substitui um pedido novo', () async {
    final oldDelay = Completer<void>();
    final newDelay = Completer<void>();
    var requests = 0;
    final bundle = _Bundle(allFiles())
      ..hook = (key) async {
        if (key != _sofa) return null;
        requests++;
        if (requests == 1) {
          await oldDelay.future;
          return small;
        }
        await newDelay.future;
        return large;
      };
    await art.load(bundle);
    art.imageFor(DecorItem.sofa);
    evict();
    await _until(() => memory.images.length >= fillerImages());
    art.imageFor(DecorItem.sofa);
    expect(requests, 2);

    newDelay.complete();
    final newer = await ready(DecorItem.sofa);
    expect(newer.width, 16);
    final before = notifications;

    oldDelay.complete();
    await _settle();
    expect(art.imageFor(DecorItem.sofa), same(newer));
    expect(notifications, before);
    expect(memory.images.last.debugDisposed, isTrue);
    expect(newer.debugDisposed, isFalse);
  });

  test('falha da máscara liberta a imagem da planta', () async {
    final bundle = _Bundle({_plant: small, _soil: white})
      ..hook = (key) async {
        if (key == _soil) throw StateError('máscara falhou');
        return null;
      };
    await art.load(bundle);
    art.imageFor(DecorItem.fern, pebbles: true);
    await _settle();
    expect(art.imageFor(DecorItem.fern, pebbles: true), isNull);
    expect(memory.images, hasLength(1));
    expect(memory.alive, isEmpty);

    final plain = await ready(DecorItem.fern);
    expect(plain.debugDisposed, isFalse);
  });

  test('pedras libertam imagens intermédias e mantêm a final', () async {
    await art.load(_Bundle({_plant: small, _soil: white}));
    final image = await ready(DecorItem.fern, pebbles: true);
    expect(memory.images, hasLength(3));
    expect(memory.alive, [same(image)]);
    expect(memory.pictures, hasLength(1));
    expect(memory.disposed[memory.pictures.single], 1);

    await art.load(_Bundle({_sofa: small}));
    expect(image.debugDisposed, isFalse);
    expect(memory.disposed.values, everyElement(1));
  });

  test('pedras com tamanhos ou áreas inválidas não desenham', () {
    const area = ui.Rect.fromLTWH(0, 0, 32, 32);
    for (final size in [
      0.0,
      -5.0,
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      final canvas = _CountingCanvas();
      paintPebbles(canvas, area, size);
      expect(canvas.draws, 0, reason: 'tamanho $size');
    }
    for (final invalid in [
      const ui.Rect.fromLTRB(24, 24, 20, 20),
      const ui.Rect.fromLTWH(0, 0, 32, 0),
      const ui.Rect.fromLTWH(0, 0, 0, 32),
      const ui.Rect.fromLTRB(double.nan, 0, 32, 32),
      const ui.Rect.fromLTRB(0, double.nan, 32, 32),
      const ui.Rect.fromLTRB(0, 0, double.infinity, 32),
      const ui.Rect.fromLTRB(0, 0, 32, double.infinity),
    ]) {
      final canvas = _CountingCanvas();
      paintPebbles(canvas, invalid, 10);
      expect(canvas.draws, 0, reason: 'área $invalid');
    }

    final normal = _CountingCanvas();
    paintPebbles(normal, area, 10);
    expect(normal.draws, greaterThan(0));
  });
}
