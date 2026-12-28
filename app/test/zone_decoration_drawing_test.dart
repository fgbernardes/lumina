import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/core/theme/lumina_palette.dart';
import 'package:lumina/core/theme/lumina_tokens.dart';
import 'package:lumina/domain/models/decor_parts.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/floorplan.dart';
import 'package:lumina/domain/models/plant.dart';
import 'package:lumina/domain/models/zone_decoration.dart';
import 'package:lumina/features/floorplan/decoration/decor_items_paint.dart';
import 'package:lumina/features/floorplan/decoration/decor_objects.dart';
import 'package:lumina/features/floorplan/decoration/decor_surfaces.dart';
import 'package:lumina/features/floorplan/floorplan_grid.dart';
import 'package:lumina/features/floorplan/floorplan_walls.dart';
import 'package:lumina/features/floorplan/zone_floor.dart';
import 'package:lumina/shared/widgets/lumina_illustrations.dart';

import 'hardening_support.dart';

/// Desenha numa tela transparente e devolve a cor de cada ponto.
Future<Color Function(int x, int y)> _render(
  Size size,
  void Function(Canvas canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final image = await recorder.endRecording().toImage(
    size.width.toInt(),
    size.height.toInt(),
  );
  final ByteData data = (await image.toByteData())!;
  image.dispose();
  return (x, y) {
    final rgba = data.getUint32((y * size.width.toInt() + x) * 4);
    return Color((rgba & 0xff) << 24 | rgba >> 8);
  };
}

/// Pontos de um objeto desenhado sozinho, com uma margem à volta.
Future<List<Color>> _pixels(
  DecorItem item, {
  Map<DecorPart, DecorColor> colors = const {},
  PlantState plant = PlantState.best,
  bool pebbles = false,
}) async {
  final width = item.width * 40 + 12, height = item.height * 40 + 12;
  final at = await _render(Size(width * 1.0, height * 1.0), (canvas) {
    canvas.translate(6, 6);
    paintDecorItem(
      canvas,
      item,
      cell: 40,
      ink: LuminaTokens.azulPetroleo,
      colors: colors,
      plant: plant,
      pebbles: pebbles,
    );
  });
  return [
    for (var y = 0; y < height; y++)
      for (var x = 0; x < width; x++) at(x, y),
  ];
}

int _differences(List<Color> a, List<Color> b) => [
  for (var i = 0; i < a.length; i++)
    if (a[i] != b[i]) i,
].length;

Zone _zone(String id, int x, int y, int width, int height) => Zone(
  id: id,
  floorplanId: 'fp1',
  spaceId: 's1',
  name: id,
  kind: ZoneKind.other,
  x: x,
  y: y,
  width: width,
  height: height,
);

final _furnished = ZoneDecoration(
  floorKey: DecorFloor.grass.key,
  wallColorKey: DecorWall.ink.key,
  objects: const [
    DecorObject(id: 'o1', catalogKey: 'sofa_2', x: 500, y: 500),
    DecorObject(id: 'o2', catalogKey: 'rug_round', x: 429, y: 600),
  ],
  version: 'v0',
);

Finder _inZone(String id, Type type) => find.descendant(
  of: find.byKey(Key('floorplan-zone-$id')),
  matching: find.byType(type),
);

bool _paints<T extends CustomPainter>(String id) => _inZone(
  id,
  CustomPaint,
).evaluate().any((e) => (e.widget as CustomPaint).painter is T);

void main() {
  setUpAll(loadLuminaFonts);

  test('todos os objetos se desenham dentro da caixa deles', () async {
    const cell = 40.0;
    const margin = 6;
    for (final item in DecorItem.values) {
      final width = item.width * cell.toInt() + 2 * margin;
      final height = item.height * cell.toInt() + 2 * margin;
      final at = await _render(Size(width * 1.0, height * 1.0), (canvas) {
        canvas.translate(margin * 1.0, margin * 1.0);
        paintDecorItem(
          canvas,
          item,
          cell: cell,
          ink: LuminaTokens.azulPetroleo,
        );
      });
      var painted = 0;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          if (at(x, y).a == 0) continue;
          painted++;
          expect(
            x >= margin - 1 &&
                y >= margin - 1 &&
                x <= width - margin &&
                y <= height - margin,
            isTrue,
            reason: '${item.key} sai da caixa em $x, $y',
          );
        }
      }
      expect(
        painted,
        greaterThan(item.width * item.height * cell * cell * 0.15),
        reason: '${item.key} quase não se vê',
      );
    }
  });

  group('cor por partes', () {
    test('cada parte de cada objeto muda mesmo de cor', () async {
      for (final item in DecorItem.values) {
        for (final part in item.parts) {
          final before = await _pixels(item, colors: {part: DecorColor.petrol});
          final after = await _pixels(item, colors: {part: DecorColor.ivory});
          expect(
            _differences(before, after),
            greaterThan(20),
            reason: '${item.key}: ${part.name}',
          );
        }
      }
    });

    test('a folhagem não muda de cor com o vaso', () async {
      for (final item in DecorItem.values.where((i) => i.isPlant)) {
        for (final wilted in [false, true]) {
          final plant = PlantState(size: PlantSize.large, wilted: wilted);
          final before = await _pixels(item, plant: plant);
          final after = await _pixels(
            item,
            plant: plant,
            colors: {DecorPart.pot: DecorColor.lavender},
          );
          var leaves = 0;
          for (var i = 0; i < before.length; i++) {
            // Verde, vivo ou seco, e mais claro do que os contornos.
            final old = before[i];
            if (old.a < 1 || old.g < 0.4 || old.g - old.r < 0.05) continue;
            leaves++;
            // Na orla do vaso os pontos misturam-se muito pouco.
            for (final (a, b) in [
              (old.r, after[i].r),
              (old.g, after[i].g),
              (old.b, after[i].b),
            ]) {
              expect(b, closeTo(a, 0.03), reason: '${item.key} em $i');
            }
          }
          // Um cato murcho fica todo cor de palha.
          if (!wilted) {
            expect(leaves, greaterThan(10), reason: '${item.key} sem folhas');
          }
        }
      }
    });

    test('as pedras brancas clareiam a terra de cada planta', () async {
      for (final item in DecorItem.values.where((i) => i.isPlant)) {
        final plain = await _pixels(item);
        final white = await _pixels(item, pebbles: true);
        final changed = [
          for (var i = 0; i < plain.length; i++)
            if (plain[i] != white[i]) i,
        ];
        expect(changed, isNotEmpty, reason: item.key);
        double light(List<Color> all) =>
            [for (final i in changed) all[i].computeLuminance()]
                .fold(0, (a, b) => a + b);
        expect(light(white), greaterThan(light(plain)), reason: item.key);
      }
    });

    test('uma planta murcha e cada tamanho têm desenho próprio', () async {
      for (final item in DecorItem.values.where((i) => i.isPlant)) {
        final looks = [
          for (final size in PlantSize.values)
            for (final wilted in [false, true])
              await _pixels(
                item,
                plant: PlantState(size: size, wilted: wilted),
              ),
        ];
        for (var i = 0; i < looks.length; i++) {
          for (var j = i + 1; j < looks.length; j++) {
            expect(
              _differences(looks[i], looks[j]),
              greaterThan(20),
              reason: '${item.key}: $i e $j',
            );
          }
        }
      }
    });
  });

  group('paredes', () {
    const size = Size(120, 120);
    const plan = Floorplan(id: 'fp1', spaceId: 's1');
    const current = Color(0xFF999999);
    const red = Color(0xFFFF0000);
    const blue = Color(0xFF0000FF);

    Future<Color Function(int, int)> paint(
      List<Zone> zones,
      Map<String, Color> colors,
    ) => _render(size * 4, (canvas) {
      canvas.scale(4);
      FloorplanWallsPainter(
        plan: plan,
        zones: zones,
        cell: 10,
        wallColor: current,
        colors: colors,
      ).paint(canvas, size);
    });

    test('cada divisão pinta só o seu lado da divisória', () async {
      final zones = [_zone('a', 0, 0, 6, 6), _zone('b', 6, 0, 6, 6)];
      // A divisória está em x = 60: a esquerda é de «a», a direita de «b».
      var at = await paint(zones, {'a': red});
      expect(at(238, 60), red);
      expect(at(242, 60), current);
      at = await paint(zones, {'b': blue});
      expect(at(238, 60), current);
      expect(at(242, 60), blue);
      at = await paint(zones, {'a': red, 'b': blue});
      expect(at(238, 60), red);
      expect(at(242, 60), blue);
      // Cores iguais deixam a parede inteira dessa cor.
      at = await paint(zones, {'a': red, 'b': red});
      expect(at(238, 60), red);
      expect(at(242, 60), red);
    });

    test('a porta fica no mesmo sítio dos dois lados', () async {
      final zones = [_zone('a', 0, 0, 6, 6), _zone('b', 6, 0, 6, 6)];
      final before = await paint(zones, const {});
      final after = await paint(zones, {'a': red, 'b': blue});
      expect(before(238, 120).a, 0);
      expect(after(238, 120).a, 0);
      expect(after(242, 120).a, 0);
    });

    test(
      'uma parede com duas vizinhas só muda ao lado da que tem cor',
      () async {
        final zones = [
          _zone('a', 0, 0, 6, 12),
          _zone('b', 6, 0, 6, 6),
          _zone('c', 6, 6, 6, 6),
        ];
        final at = await paint(zones, {'b': blue});
        expect(at(242, 80), blue);
        expect(at(242, 400), current);
        expect(at(238, 80), current);
      },
    );

    test('na parede exterior só a metade de dentro ganha cor', () async {
      final at = await _render(const Size(512, 512), (canvas) {
        canvas
          ..scale(4)
          ..translate(4, 4);
        FloorplanWallsPainter(
          plan: plan,
          zones: [_zone('a', 0, 0, 6, 6)],
          cell: 10,
          wallColor: current,
          colors: const {'a': red},
        ).paint(canvas, size);
      });
      // A parede vai de 0 a 4 dp: a metade de dentro é de 2 a 4.
      expect(at(4, 120).a, 0);
      expect(at(12, 120), red);
      expect(at(120, 12), red);
      // Fora do troço da divisão não muda nada.
      expect(at(12, 400).a, 0);
    });

    test('sem cores escolhidas a planta não ganha paredes', () async {
      final at = await paint([_zone('a', 3, 3, 4, 4)], const {});
      // Só há divisória à direita e em baixo, como sempre.
      expect(at(120, 140).a, 0);
      expect(at(280, 130), current);
    });
  });

  for (final theme in LuminaColorTheme.values) {
    test('os contrastes cumprem as WCAG 2.2 AA em ${theme.name}', () {
      void check(LuminaPalette ground, Color floor, bool onDark, String where) {
        final c = ground.scheme;
        for (final (what, color, min) in [
          ('nome', c.onSurface, 4.5),
          ('traço', decorInk(onDark: onDark), 4.5),
          ('seleção', c.primary, 3),
          ('erro', c.error, 3),
          for (final wall in DecorWall.values)
            (wall.key, decorWallColor(wall, onDark: onDark), 3),
        ]) {
          expect(
            contrastRatio(color, floor),
            greaterThan(min),
            reason: '$what sobre $where, chão escuro: $onDark',
          );
        }
        // O foco vê-se contra o chão ou contra a risca que o acompanha.
        expect(
          math.max(
            contrastRatio(ground.focus, floor),
            contrastRatio(ground.focus, ground.focusHalo),
          ),
          greaterThan(3),
          reason: 'foco sobre $where',
        );
      }

      for (final floor in DecorFloor.values) {
        check(theme.light, decorFloorColor(floor), false, floor.key);
      }
      for (final palette in [theme.light, theme.dark]) {
        final onDark = palette.darkZones;
        final ground = onDark ? theme.dark : theme.light;
        for (final kind in ZoneKind.values) {
          final floor = palette.zones.of(kind);
          check(ground, floor, onDark, kind.name);
        }
      }
    });
  }

  for (final theme in LuminaColorTheme.values) {
    test('o nome lê-se por cima de qualquer móvel em ${theme.name}', () {
      // Por baixo do fundo do nome pode estar a imagem mais clara ou a mais
      // escura.
      void check(Color name, Color floor, String where) {
        for (final under in const [Colors.black, Colors.white]) {
          final plate = Color.alphaBlend(namePlateColor(floor), under);
          expect(
            contrastRatio(name, plate),
            greaterThanOrEqualTo(4.5),
            reason: '$where sobre $under',
          );
        }
      }

      for (final floor in DecorFloor.values) {
        check(theme.light.scheme.onSurface, decorFloorColor(floor), floor.key);
      }
      for (final palette in [theme.light, theme.dark]) {
        final ground = palette.darkZones ? theme.dark : theme.light;
        for (final kind in ZoneKind.values) {
          check(ground.scheme.onSurface, palette.zones.of(kind), kind.name);
        }
      }
    });
  }

  group('planta', () {
    Future<AuditHousehold> open(
      WidgetTester tester, {
      Map<String, ZoneDecoration> decorations = const {},
      SpaceRole role = SpaceRole.admin,
      ThemeMode mode = ThemeMode.light,
      LuminaColorTheme colorTheme = LuminaColorTheme.standard,
      Object? error,
    }) async {
      final home = AuditHousehold(role: role);
      home.decorations
        ..byZone.addAll(decorations)
        ..listError = error;
      await openLumina(
        tester,
        home,
        size: commonPhone,
        mode: mode,
        colorTheme: colorTheme,
        route: AppRoutes.floorplan,
      );
      return home;
    }

    testWidgets('divisão sem decoração mantém o desenho atual', (tester) async {
      await open(tester, decorations: {'z-s': _furnished});
      expect(_paints<ZoneFloorPainter>('z-k'), isTrue);
      expect(_paints<DecorObjectsPainter>('z-k'), isFalse);
      expect(_paints<DecorFloorPainter>('z-k'), isFalse);
      expect(_inZone('z-k', LuminaZoneFurniture), findsOneWidget);
    });

    testWidgets('membro comum vê a decoração guardada', (tester) async {
      await open(
        tester,
        role: SpaceRole.member,
        decorations: {'z-s': _furnished},
      );
      expect(_paints<DecorObjectsPainter>('z-s'), isTrue);
      expect(_paints<DecorFloorPainter>('z-s'), isTrue);
      expect(_paints<ZoneFloorPainter>('z-s'), isFalse);
    });

    testWidgets('divisão com objetos colocados não mostra o móvel automático', (
      tester,
    ) async {
      await open(
        tester,
        decorations: {
          'z-s': _furnished,
          'z-k': ZoneDecoration(floorKey: DecorFloor.stone.key),
        },
      );
      expect(_inZone('z-s', LuminaZoneFurniture), findsNothing);
      // Só com o chão mudado, o móvel continua.
      expect(_inZone('z-k', LuminaZoneFurniture), findsOneWidget);
    });

    testWidgets('chave desconhecida usa o aspeto por defeito', (tester) async {
      await open(
        tester,
        decorations: {
          'z-s': ZoneDecoration(
            floorKey: 'floor_do_futuro',
            wallColorKey: 'wall_do_futuro',
            objects: const [
              DecorObject(id: 'o1', catalogKey: 'robot', x: 500, y: 500),
            ],
          ),
        },
      );
      expect(_paints<ZoneFloorPainter>('z-s'), isTrue);
      expect(_paints<DecorObjectsPainter>('z-s'), isFalse);
      expect(_inZone('z-s', LuminaZoneFurniture), findsOneWidget);
    });

    for (final theme in LuminaColorTheme.values) {
      testWidgets('no modo escuro cada chão tem as cores certas por cima '
          '(${theme.name})', (tester) async {
        await open(
          tester,
          mode: ThemeMode.dark,
          colorTheme: theme,
          decorations: {
            'z-s': _furnished,
            'z-k': ZoneDecoration(
              objects: const [
                DecorObject(id: 'o9', catalogKey: 'stove', x: 500, y: 500),
              ],
            ),
          },
        );
        DecorObjectsPainter painter(String id) => _inZone(id, CustomPaint)
            .evaluate()
            .map((e) => (e.widget as CustomPaint).painter)
            .whereType<DecorObjectsPainter>()
            .single;
        Color nameColor(String id) =>
            tester.widget<Text>(_inZone(id, Text).first).style!.color!;
        // Um chão escolhido é sempre claro.
        expect(painter('z-s').onDark, isFalse);
        expect(nameColor('z-s'), theme.light.scheme.onSurface);
        // O chão de origem só é escuro no Verde-água.
        final dark = theme == LuminaColorTheme.verdeAgua;
        expect(painter('z-k').onDark, dark);
        expect(
          nameColor('z-k'),
          (dark ? theme.dark : theme.light).scheme.onSurface,
        );
      });
    }

    testWidgets(
      'se a decoração falhar a planta abre e deixa tentar outra vez',
      (tester) async {
        final home = await open(tester, error: StateError('falha de teste'));
        expect(find.byKey(const Key('floorplan-grid')), findsOneWidget);
        expect(
          find.text('Não foi possível carregar a decoração das divisões.'),
          findsOneWidget,
        );
        home.decorations
          ..listError = null
          ..byZone['z-s'] = _furnished;
        await tester.tap(find.text('Tentar outra vez'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('floorplan-decor-error')), findsNothing);
        expect(_paints<DecorObjectsPainter>('z-s'), isTrue);
      },
    );

    testWidgets('puxar para atualizar volta a ler a decoração', (tester) async {
      final home = await open(tester);
      final before = home.decorations.reads;
      await tester.fling(
        find.byKey(const Key('floorplan-legend')),
        const Offset(0, 400),
        1200,
      );
      await tester.pumpAndSettle();
      expect(home.decorations.reads, before + 1);
    });

    testWidgets('vista em lista mostra a decoração de forma acessível', (
      tester,
    ) async {
      await open(
        tester,
        decorations: {
          'z-s': _furnished,
          'z-k': ZoneDecoration(
            objects: const [
              DecorObject(id: 'o9', catalogKey: 'stove', x: 500, y: 500),
            ],
          ),
        },
      );
      expect(find.bySemanticsLabel(RegExp('^Sala,.*, 2 objetos')), findsOne);
      await tapKey(tester, 'floorplan-view-toggle');
      expect(find.textContaining('· 2 objetos'), findsOneWidget);
      expect(find.textContaining('· 1 objeto'), findsOneWidget);
    });
  });
}
