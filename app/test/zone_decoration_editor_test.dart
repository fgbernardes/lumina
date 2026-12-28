import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/domain/models/decor_parts.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/zone_decoration.dart';
import 'package:lumina/features/floorplan/decoration/decor_objects.dart';
import 'package:lumina/features/floorplan/decoration/decoration_draft.dart';
import 'package:lumina/features/floorplan/decoration/decoration_stage.dart';
import 'package:lumina/shared/widgets/lumina_illustrations.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'hardening_support.dart';

/// A cozinha da casa de teste: 5 por 5 células, sem decoração.
const _room = DecorRoom(5, 5);

DecorObject _at(
  String id,
  DecorItem item,
  int column,
  int row, [
  int turn = 0,
]) => _room.moveTo(
  DecorObject(id: id, catalogKey: item.key, x: 0, y: 0, rotation: turn),
  column,
  row,
);

ZoneDecoration _saved(List<DecorObject> objects) =>
    ZoneDecoration(objects: objects, version: 'v0');

Future<ProviderContainer> _openEditor(
  WidgetTester tester,
  AuditHousehold home, {
  Size size = commonPhone,
  String zone = 'z-k',
}) =>
    openLumina(tester, home, size: size, route: AppRoutes.customizeZone(zone));

DecorationDraft _draft(WidgetTester tester) =>
    tester.widget<DecorationStage>(find.byType(DecorationStage)).draft;

(int, int) _spot(WidgetTester tester, [int index = 0]) {
  final spot = _room.spotOf(_draft(tester).current.objects[index]);
  return (spot.column, spot.row);
}

/// Centro da célula, em coordenadas do ecrã.
Offset _cell(WidgetTester tester, int column, int row) {
  final stage = tester.getRect(find.byKey(const Key('decor-stage')));
  final cell = stage.width / _room.width;
  return stage.topLeft + Offset((column + 0.5) * cell, (row + 0.5) * cell);
}

bool _enabled(WidgetTester tester, String key) =>
    tester.widget<ButtonStyleButton>(find.byKey(Key(key))).enabled;

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(const Key('decor-tabs')),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _place(WidgetTester tester, DecorItem item) async {
  await tapKey(tester, 'decor-item-${item.key}');
  await tapKey(tester, 'decor-add');
}

Finder get _editor => find.byType(DecorationStage);

void main() {
  setUpAll(loadLuminaFonts);

  group('entrada', () {
    testWidgets('admin vê «Personalizar divisão» no diálogo da divisão', (
      tester,
    ) async {
      await openLumina(tester, AuditHousehold(), route: AppRoutes.floorplan);
      await tapKey(tester, 'floorplan-item-z-k');
      final customize = await reveal(tester, 'floorplan-zone-customize');
      expect(tester.getSize(customize).height, greaterThanOrEqualTo(48));
      // Por cima de apagar.
      expect(
        tester.getTopLeft(customize).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const Key('floorplan-zone-delete'))).dy,
        ),
      );
      await tapKey(tester, 'floorplan-zone-customize');
      expect(_editor, findsOneWidget);
      expect(find.text('A personalizar: Cozinha'), findsOneWidget);
    });

    testWidgets('uma divisão por criar ainda não se personaliza', (
      tester,
    ) async {
      await openLumina(tester, AuditHousehold(), route: AppRoutes.floorplan);
      await tapKey(tester, 'floorplan-add');
      expect(find.text('Personalizar divisão'), findsNothing);
    });

    testWidgets(
      'membro comum não vê «Personalizar divisão» e vê a decoração guardada',
      (tester) async {
        final home = AuditHousehold(role: SpaceRole.member);
        home.decorations.byZone['z-k'] = _saved([
          _at('a', DecorItem.stove, 1, 1),
        ]);
        final container = await openLumina(
          tester,
          home,
          route: AppRoutes.floorplan,
        );
        expect(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is DecorObjectsPainter,
          ),
          findsOneWidget,
        );
        await tapKey(tester, 'floorplan-item-z-k');
        expect(find.text('Personalizar divisão'), findsNothing);
        await tester.tap(find.text('Fechar'));
        await tester.pumpAndSettle();

        // Nem com o endereço escrito à mão.
        container.read(routerProvider).go(AppRoutes.customizeZone('z-k'));
        await tester.pumpAndSettle();
        expect(_editor, findsNothing);
        expect(
          find.text(
            'Só os admins deste espaço podem personalizar as divisões.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Voltar à planta'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('floorplan-item-z-k')), findsOneWidget);
      },
    );

    testWidgets('divisão que já não existe leva de volta à planta', (
      tester,
    ) async {
      await _openEditor(tester, AuditHousehold(), zone: 'outra');
      expect(find.text('Esta divisão já não existe.'), findsOneWidget);
    });

    testWidgets('falha a ler deixa tentar outra vez', (tester) async {
      final home = AuditHousehold();
      home.decorations.listError = StateError('falha');
      await _openEditor(tester, home);
      expect(_editor, findsNothing);
      home.decorations.listError = null;
      await tester.tap(find.text('Tentar outra vez'));
      await tester.pumpAndSettle();
      expect(_editor, findsOneWidget);
    });
  });

  group('prévia', () {
    testWidgets('mudar o chão mostra a prévia sem gravar', (tester) async {
      final home = AuditHousehold();
      await _openEditor(tester, home);
      expect(_enabled(tester, 'decor-save'), isFalse);
      expect(find.text('Pré-visualização, ainda não guardado'), findsNothing);
      await _tab(tester, 'Chão');
      await tapKey(tester, 'floor_stone');
      expect(_draft(tester).current.floor, DecorFloor.stone);
      expect(find.text('Pré-visualização, ainda não guardado'), findsOneWidget);
      expect(_enabled(tester, 'decor-save'), isTrue);
      expect(home.decorations.saved, isEmpty);
    });

    testWidgets('«Chão» tem 9 opções e «Paredes» tem 7, todas com nome', (
      tester,
    ) async {
      await _openEditor(tester, AuditHousehold(), size: webDesktop);
      Finder options(String prefix) => find.byWidgetPredicate((w) {
        final key = w.key;
        return key is ValueKey<String> && key.value.startsWith(prefix);
      });
      await _tab(tester, 'Chão');
      expect(options('floor_'), findsNWidgets(9));
      for (final name in ['Chão atual', 'Madeira clara', 'Alcatifa lavanda']) {
        expect(find.text(name), findsOneWidget);
      }
      await _tab(tester, 'Paredes');
      expect(options('wall_'), findsNWidgets(7));
      for (final name in ['Cor atual', 'Petróleo', 'Âmbar noite']) {
        expect(find.text(name), findsOneWidget);
      }
    });

    testWidgets('adicionar objeto do catálogo coloca-o na divisão sem gravar', (
      tester,
    ) async {
      final home = AuditHousehold();
      await _openEditor(tester, home);
      expect(_enabled(tester, 'decor-add'), isFalse);
      await tapKey(tester, 'decor-item-chair');
      expect(_draft(tester).ghost!.placing, DecorPlacing.ready);
      expect(_draft(tester).current.objects, isEmpty);
      await tapKey(tester, 'decor-add');
      // Ao meio da divisão, já selecionado.
      expect(_spot(tester), (2, 2));
      expect(_draft(tester).selected!.item, DecorItem.chair);
      expect(find.byKey(const Key('decor-object-bar')), findsOneWidget);
      expect(find.text('1 de 20 objetos'), findsOneWidget);
      expect(home.decorations.saved, isEmpty);
    });

    testWidgets('desfazer volta ao passo anterior e refazer repõe', (
      tester,
    ) async {
      await _openEditor(tester, AuditHousehold());
      await _place(tester, DecorItem.chair);
      await tapKey(tester, 'decor-undo');
      expect(_draft(tester).current.objects, isEmpty);
      expect(_enabled(tester, 'decor-save'), isFalse);
      await tapKey(tester, 'decor-redo');
      expect(_draft(tester).current.objects, hasLength(1));
    });

    testWidgets('o móvel automático sai com objetos e volta sem eles', (
      tester,
    ) async {
      await _openEditor(tester, AuditHousehold());
      final furniture = find.byType(LuminaZoneFurniture);
      final before = furniture.evaluate().length;
      await tapKey(tester, 'decor-item-chair');
      // Só sai o da divisão que se está a personalizar.
      expect(furniture, findsNWidgets(before - 1));
      await tapKey(tester, 'decor-add');
      expect(furniture, findsNWidgets(before - 1));
      await tapKey(tester, 'decor-remove');
      expect(furniture, findsNWidgets(before));
    });
  });

  group('cor', () {
    testWidgets('muda a cor de uma parte, desfaz e guarda', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = AuditHousehold();
      await _openEditor(tester, home);
      await _place(tester, DecorItem.sofa);
      await tapKey(tester, 'decor-color');
      expect(find.text('Tecido: Cor de origem'), findsOneWidget);
      expect(find.text('Almofadas: Cor de origem'), findsOneWidget);
      final dot = await reveal(tester, 'decor-paint-fabric-color_lavender');
      expect(tester.getSize(dot), const Size(48, 48));
      await tapKey(tester, 'decor-paint-fabric-color_lavender');
      expect(find.text('Tecido: Lavanda'), findsOneWidget);
      expect(
        tester.getSemantics(dot),
        isSemantics(
          label: 'Tecido: Lavanda',
          isButton: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
      Map<DecorPart, DecorColor> paint() =>
          _draft(tester).current.objects.single.paint;
      expect(paint(), {DecorPart.fabric: DecorColor.lavender});
      await tester.tap(find.text('Fechar'));
      await tester.pumpAndSettle();
      await tapKey(tester, 'decor-undo');
      expect(paint(), isEmpty);
      await tapKey(tester, 'decor-redo');
      await tapKey(tester, 'decor-save');
      expect(home.decorations.saved.single.$2.objects.single.colors, {
        'fabric': 'color_lavender',
      });
      semantics.dispose();
    });

    testWidgets('numa planta só o vaso muda de cor', (tester) async {
      await _openEditor(tester, AuditHousehold());
      await _place(tester, DecorItem.fern);
      await tapKey(tester, 'decor-color');
      expect(find.text('Vaso: Cor de origem'), findsOneWidget);
      expect(find.textContaining(': Cor de origem'), findsOneWidget);
      expect(
        find.text('O vaso muda de cor. A folhagem fica como é.'),
        findsOneWidget,
      );
    });

    testWidgets('põe e tira pedras brancas numa planta, e só nela', (
      tester,
    ) async {
      final home = AuditHousehold();
      await _openEditor(tester, home);
      final pebbles = find.byKey(const Key('decor-pebbles'));
      Future<void> close() async {
        await tester.tap(find.text('Fechar'));
        await tester.pumpAndSettle();
      }

      await _place(tester, DecorItem.sofa);
      await tapKey(tester, 'decor-color');
      expect(pebbles, findsNothing);
      await close();
      await _place(tester, DecorItem.fern);
      await tapKey(tester, 'decor-color');
      expect(tester.widget<SwitchListTile>(pebbles).value, isFalse);
      await tapKey(tester, 'decor-pebbles');
      expect(tester.widget<SwitchListTile>(pebbles).value, isTrue);
      await close();
      await tapKey(tester, 'decor-save');
      expect(
        [for (final o in home.decorations.saved.single.$2.objects) o.pebbles],
        [false, true],
      );
    });

    testWidgets('a barra do objeto tem os cinco botões numa fila a 360', (
      tester,
    ) async {
      await _openEditor(tester, AuditHousehold());
      await _place(tester, DecorItem.chair);
      final tops = {
        for (final key in ['move', 'rotate', 'color', 'remove', 'done'])
          tester.getTopLeft(find.byKey(Key('decor-$key'))).dy,
      };
      expect(tops, hasLength(1));
    });

    testWidgets('com letra um pouco maior a barra cabe em duas filas', (
      tester,
    ) async {
      for (final height in [640.0, 720.0, 780.0, 850.0]) {
        await openLumina(
          tester,
          AuditHousehold(),
          size: Size(360, height),
          textScale: 1.25,
          route: AppRoutes.customizeZone('z-k'),
        );
        await _place(tester, DecorItem.chair);
        await tapKey(tester, 'decor-move');
        await tapKey(tester, 'decor-move-up');
        expect(tester.takeException(), isNull, reason: '$height');
        expect(await reveal(tester, 'decor-color'), findsOneWidget);
      }
    });
  });

  group('objetos', () {
    testWidgets('mover por botões mantém o objeto dentro da divisão', (
      tester,
    ) async {
      await _openEditor(tester, AuditHousehold());
      await _place(tester, DecorItem.chair);
      await tapKey(tester, 'decor-move');
      for (var i = 0; i < 4; i++) {
        await tapKey(tester, 'decor-move-left');
      }
      expect(_spot(tester), (0, 2));
      expect(
        find.text('O objeto tem de ficar dentro da divisão.'),
        findsOneWidget,
      );
      await tapKey(tester, 'decor-move-up');
      expect(_spot(tester), (0, 1));
      expect(
        find.text('O objeto tem de ficar dentro da divisão.'),
        findsNothing,
      );
      // Tudo isto foi um passo só.
      await tapKey(tester, 'decor-done');
      await tapKey(tester, 'decor-undo');
      expect(_spot(tester), (2, 2));
    });

    testWidgets('rodar anda de 90 em 90 graus e mantém o centro', (
      tester,
    ) async {
      final home = AuditHousehold();
      home.decorations.byZone['z-k'] = _saved([_at('a', DecorItem.sofa, 1, 2)]);
      await _openEditor(tester, home);
      final start = _draft(tester).current.objects.single;
      await tester.tapAt(_cell(tester, 2, 2));
      await tester.pumpAndSettle();
      for (final turn in [90, 180, 270, 0]) {
        await tapKey(tester, 'decor-rotate');
        final now = _draft(tester).current.objects.single;
        expect(now.rotation, turn);
        expect((now.x, now.y), (start.x, start.y));
      }
    });

    testWidgets('rodar sem espaço mantém a rotação e diz porquê', (
      tester,
    ) async {
      final home = AuditHousehold();
      home.decorations.byZone['z-k'] = _saved([_at('a', DecorItem.sofa, 1, 0)]);
      await _openEditor(tester, home);
      await tester.tapAt(_cell(tester, 2, 0));
      await tester.pumpAndSettle();
      await tapKey(tester, 'decor-rotate');
      expect(_draft(tester).current.objects.single.rotation, 0);
      expect(find.text('Não há espaço para rodar aqui.'), findsOneWidget);
    });

    testWidgets('objeto não fica por cima de outro objeto', (tester) async {
      final home = AuditHousehold();
      home.decorations.byZone['z-k'] = _saved([
        _at('a', DecorItem.sofa, 1, 1),
        _at('b', DecorItem.sofa, 1, 2),
      ]);
      await _openEditor(tester, home);
      await tester.tapAt(_cell(tester, 2, 2));
      await tester.pumpAndSettle();
      expect(_draft(tester).selected!.id, 'b');
      await tapKey(tester, 'decor-move');
      await tapKey(tester, 'decor-move-up');
      expect(_spot(tester, 1), (1, 2));
      expect(find.text('Já há um objeto nesse lugar.'), findsOneWidget);
    });

    testWidgets('tapete pode ficar por baixo de outro objeto', (tester) async {
      await _openEditor(tester, AuditHousehold());
      await _place(tester, DecorItem.sofa);
      await _place(tester, DecorItem.rugRound);
      final objects = _draft(tester).current.objects;
      expect(
        [for (final o in objects) o.item],
        [DecorItem.rugRound, DecorItem.sofa],
      );
      expect(
        _room.spotOf(objects.first).overlaps(_room.spotOf(objects.last)),
        isTrue,
      );
    });

    testWidgets('retirar objeto não apaga a divisão', (tester) async {
      final home = AuditHousehold();
      await _openEditor(tester, home);
      await _place(tester, DecorItem.chair);
      await tapKey(tester, 'decor-remove');
      expect(find.text('Objeto retirado.'), findsOneWidget);
      expect(_draft(tester).current.objects, isEmpty);
      expect(home.floorplan.calls, ['get:s1', 'zones:s1']);
      expect(home.floorplan.zones.map((z) => z.id), contains('z-k'));
      await tapKey(tester, 'decor-undo');
      expect(_draft(tester).current.objects, hasLength(1));
    });

    testWidgets('arrastar um objeto move-o; arrastar o resto desloca o ecrã', (
      tester,
    ) async {
      final home = AuditHousehold();
      home.decorations.byZone['z-k'] = _saved([
        _at('a', DecorItem.chair, 0, 1),
      ]);
      // Baixo o suficiente para a planta se deslocar com a página.
      await _openEditor(tester, home, size: const Size(360, 560));
      final before = tester.getTopLeft(find.byKey(const Key('decor-stage')));
      final cell = _cell(tester, 1, 0) - _cell(tester, 0, 0);
      await tester.timedDragFrom(
        _cell(tester, 0, 1),
        Offset(cell.dx * 2, cell.dx * 2),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(_spot(tester), (2, 3));
      expect(tester.getTopLeft(find.byKey(const Key('decor-stage'))), before);
      await tester.dragFrom(_cell(tester, 4, 1), const Offset(0, -60));
      await tester.pumpAndSettle();
      expect(_spot(tester), (2, 3));
      expect(
        tester.getTopLeft(find.byKey(const Key('decor-stage'))).dy,
        lessThan(before.dy),
      );
    });

    testWidgets('toque ao lado, a menos de 24 dp, ainda seleciona o objeto', (
      tester,
    ) async {
      final home = AuditHousehold();
      home.decorations.byZone['z-k'] = _saved([
        _at('a', DecorItem.chair, 1, 1),
        _at('b', DecorItem.chair, 3, 1),
      ]);
      await _openEditor(tester, home);
      await tester.tapAt(_cell(tester, 1, 1) + const Offset(-20, 20));
      await tester.pumpAndSettle();
      expect(_draft(tester).selected!.id, 'a');
      // Entre os dois ganha o centro mais perto.
      await tester.tapAt(_cell(tester, 2, 1) + const Offset(8, 0));
      await tester.pumpAndSettle();
      expect(_draft(tester).selected!.id, 'b');
      await tester.tapAt(_cell(tester, 1, 4));
      await tester.pumpAndSettle();
      expect(_draft(tester).selected, isNull);
    });

    testWidgets('teclado: setas movem, R roda e Escape tira a seleção', (
      tester,
    ) async {
      await _openEditor(tester, AuditHousehold(), size: webDesktop);
      await _place(tester, DecorItem.chair);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.pumpAndSettle();
      expect(_spot(tester), (3, 3));
      expect(_draft(tester).selected!.rotation, 90);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_draft(tester).selected, isNull);
      expect(_editor, findsOneWidget);
    });

    testWidgets('com o foco na pesquisa, as teclas escrevem', (tester) async {
      await _openEditor(tester, AuditHousehold(), size: webDesktop);
      await _place(tester, DecorItem.chair);
      await tapKey(tester, 'decor-search');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(_draft(tester).selected!.rotation, 0);
      expect(_spot(tester), (2, 2));
    });

    testWidgets('a lista do telemóvel escolhe o objeto', (tester) async {
      final home = AuditHousehold();
      home.decorations.byZone['z-k'] = _saved([
        _at('a', DecorItem.sofa, 1, 2, 90),
      ]);
      await _openEditor(tester, home);
      await tapKey(tester, 'decor-open-list');
      expect(find.text('Objetos nesta divisão'), findsOneWidget);
      expect(find.textContaining('rodado 90 graus'), findsOneWidget);
      await tapKey(tester, 'decor-object-a');
      expect(find.text('Objetos nesta divisão'), findsNothing);
      expect(_draft(tester).selected!.id, 'a');
    });

    testWidgets('a lista vazia diz o que fazer', (tester) async {
      await _openEditor(tester, AuditHousehold(), size: webDesktop);
      expect(
        find.text(
          'Ainda não há objetos nesta divisão. Escolhe um objeto do catálogo.',
        ),
        findsOneWidget,
      );
    });
  });

  group('limites', () {
    testWidgets('objeto maior do que a divisão avisa no cartão e ao escolher', (
      tester,
    ) async {
      // O corredor tem 4 por 1.
      await _openEditor(tester, AuditHousehold(), zone: 'z-cor');
      expect(
        find.descendant(
          of: await reveal(tester, 'decor-item-car'),
          matching: find.text('Não cabe nesta divisão'),
        ),
        findsOneWidget,
      );
      await tapKey(tester, 'decor-item-car');
      expect(find.text('Este objeto não cabe nesta divisão.'), findsOneWidget);
      expect(_enabled(tester, 'decor-add'), isFalse);
    });

    testWidgets('sem espaço livre diz que não há lugar', (tester) async {
      final home = AuditHousehold();
      home.decorations.byZone['z-cor'] = _saved(const [
        DecorObject(id: 'a', catalogKey: 'counter', x: 250, y: 500),
        DecorObject(id: 'b', catalogKey: 'counter', x: 750, y: 500),
      ]);
      await _openEditor(tester, home, zone: 'z-cor');
      await tapKey(tester, 'decor-item-chair');
      expect(
        find.text('Não há espaço livre nesta divisão para este objeto.'),
        findsOneWidget,
      );
      expect(_enabled(tester, 'decor-add'), isFalse);
    });

    List<DecorObject> chairs(int count) => [
      for (var i = 0; i < count; i++)
        _at('c$i', DecorItem.chair, i % 5, i ~/ 5),
    ];

    testWidgets('com 20 objetos na divisão não se adiciona mais nenhum', (
      tester,
    ) async {
      final home = AuditHousehold();
      home.decorations.byZone['z-k'] = _saved(chairs(20));
      await _openEditor(tester, home);
      expect(
        find.text(
          'Esta divisão já tem 20 objetos. Retira um para adicionares outro.',
        ),
        findsOneWidget,
      );
      await tapKey(tester, 'decor-item-chair');
      expect(_enabled(tester, 'decor-add'), isFalse);
    });

    testWidgets('com 200 no espaço vale a mensagem do espaço', (tester) async {
      final home = AuditHousehold();
      for (var i = 0; i < 10; i++) {
        home.decorations.byZone[i == 0 ? 'z-k' : 'outra$i'] = _saved(
          chairs(20),
        );
      }
      await _openEditor(tester, home);
      expect(
        find.text(
          'Este espaço já tem 200 objetos. '
          'Retira um objeto para adicionares outro.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Esta divisão já tem'), findsNothing);
    });

    testWidgets('objetos que já não cabem ficam guardados e avisam', (
      tester,
    ) async {
      final home = AuditHousehold();
      home.decorations.byZone['z-k'] = _saved(const [
        DecorObject(id: 'a', catalogKey: 'sofa_2', x: 500, y: 500),
        DecorObject(id: 'b', catalogKey: 'fridge', x: 500, y: 500),
      ]);
      await _openEditor(tester, home);
      expect(
        find.text(
          'Há objetos que já não cabem nesta divisão. Move-os ou retira-os.',
        ),
        findsOneWidget,
      );
      // Mudar o chão guarda na mesma, com o objeto lá.
      await _tab(tester, 'Chão');
      await tapKey(tester, 'floor_stone');
      await tapKey(tester, 'decor-save');
      expect(home.decorations.saved.single.$2.objects, hasLength(2));
    });
  });

  group('catálogo', () {
    testWidgets('tem os 52 objetos, com 3 colunas a 360 e a 1280', (
      tester,
    ) async {
      for (final size in [commonPhone, webDesktop]) {
        await _openEditor(tester, AuditHousehold(), size: size);
        final cards = [
          for (final item in DecorItem.values.where((i) => !i.isReward))
            tester.getRect(
              find.byKey(Key('decor-item-${item.key}'), skipOffstage: false),
            ),
        ];
        expect(cards, hasLength(52));
        expect({for (final card in cards) card.left}, hasLength(3));
      }
    });

    testWidgets('a categoria sugerida vem a seguir a «Tudo»', (tester) async {
      await _openEditor(tester, AuditHousehold());
      final chips = tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .toList();
      expect((chips.first.label as Text).data, 'Tudo');
      expect(chips.first.selected, isTrue);
      expect((chips[1].label as Text).data, 'Cozinha');
      await tapKey(tester, 'decor-category-kitchen');
      expect(find.byKey(const Key('decor-item-stove')), findsOneWidget);
      expect(find.byKey(const Key('decor-item-sofa_2')), findsNothing);
    });

    testWidgets('a pesquisa não liga a acentos nem a maiúsculas', (
      tester,
    ) async {
      await _openEditor(tester, AuditHousehold());
      await tester.enterText(
        find.byKey(const Key('decor-search')),
        'FRIGORIFICO',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('decor-item-fridge')), findsOneWidget);
      expect(find.byKey(const Key('decor-item-stove')), findsNothing);
      // Ir ver os chãos não perde o que se procurou.
      await _tab(tester, 'Chão');
      await _tab(tester, 'Objetos');
      expect(find.byKey(const Key('decor-item-stove')), findsNothing);
      await tapKey(tester, 'decor-search-clear');
      expect(find.byKey(const Key('decor-item-stove')), findsOneWidget);
    });

    testWidgets('sem resultados na categoria, procura em todas', (
      tester,
    ) async {
      await _openEditor(tester, AuditHousehold());
      await tapKey(tester, 'decor-category-kitchen');
      await tester.enterText(find.byKey(const Key('decor-search')), 'carro');
      await tester.pumpAndSettle();
      expect(
        find.text('Não encontrámos objetos. Experimenta outro nome.'),
        findsOneWidget,
      );
      await tapKey(tester, 'decor-search-everywhere');
      expect(find.byKey(const Key('decor-item-car')), findsOneWidget);
    });
  });

  group('guardar', () {
    testWidgets('guardar envia o estado final uma só vez', (tester) async {
      final home = AuditHousehold();
      final gate = Completer<void>();
      home.decorations.gate = gate;
      await _openEditor(tester, home);
      await _place(tester, DecorItem.chair);
      await tapKey(tester, 'decor-rotate');
      final save = find.byKey(const Key('decor-save'));
      await tester.tap(save);
      await tester.tap(save, warnIfMissed: false);
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('A guardar')), findsOneWidget);
      await tester.tap(save, warnIfMissed: false);
      gate.complete();
      await tester.pumpAndSettle();
      final (zone, decoration) = home.decorations.saved.single;
      expect(zone, 'z-k');
      expect(decoration.objects.single.item, DecorItem.chair);
      expect(decoration.objects.single.rotation, 90);
      // Fecha e volta à planta, que já mostra o que ficou guardado.
      expect(find.text('Divisão guardada.'), findsOneWidget);
      expect(_editor, findsNothing);
      expect(find.textContaining('1 objeto'), findsOneWidget);
    });

    testWidgets(
      'falha ao guardar mantém as escolhas e mostra «Tentar novamente»',
      (tester) async {
        final home = AuditHousehold();
        home.decorations.saveError = StateError('sem rede');
        await _openEditor(tester, home);
        await _place(tester, DecorItem.chair);
        await tapKey(tester, 'decor-save');
        expect(find.text('Não foi possível guardar.'), findsOneWidget);
        expect(_draft(tester).current.objects, hasLength(1));
        // As mensagens das ações continuam a aparecer.
        await _place(tester, DecorItem.chair);
        await tapKey(tester, 'decor-remove');
        expect(find.text('Objeto retirado.'), findsOneWidget);
        expect(find.text('Não foi possível guardar.'), findsOneWidget);
        home.decorations.saveError = null;
        await tester.tap(find.text('Tentar outra vez'));
        await tester.pumpAndSettle();
        expect(home.decorations.saved, hasLength(2));
        expect(find.text('Divisão guardada.'), findsOneWidget);
      },
    );

    testWidgets('conflito ao guardar pede para recarregar', (tester) async {
      final home = AuditHousehold();
      await _openEditor(tester, home);
      await _place(tester, DecorItem.chair);
      // Entretanto outra pessoa guardou um sofá.
      home.decorations.byZone['z-k'] = _saved([
        _at('dela', DecorItem.sofa, 0, 0),
      ]);
      await tapKey(tester, 'decor-save');
      expect(
        find.text(
          'Outra pessoa alterou esta divisão. '
          'Recarrega para veres as alterações.',
        ),
        findsOneWidget,
      );
      await tapKey(tester, 'decor-reload');
      expect(
        find.text('Recarregar e perder as tuas alterações?'),
        findsOneWidget,
      );
      await tapKey(tester, 'decor-keep-editing');
      expect(_draft(tester).current.objects.single.item, DecorItem.chair);
      await tapKey(tester, 'decor-reload');
      await tapKey(tester, 'decor-reload-confirm');
      expect(_draft(tester).current.objects.single.id, 'dela');
      expect(find.textContaining('Outra pessoa alterou'), findsNothing);
      // E agora já se guarda por cima da versão nova.
      await _place(tester, DecorItem.chair);
      await tapKey(tester, 'decor-save');
      expect(home.decorations.byZone['z-k']!.objects, hasLength(2));
    });

    testWidgets('sem permissão volta à planta guardada sem anunciar sucesso', (
      tester,
    ) async {
      final home = AuditHousehold();
      home.decorations.saveError = const PostgrestException(
        message: 'sem acesso',
        code: '42501',
      );
      await _openEditor(tester, home);
      await _place(tester, DecorItem.chair);
      home.members.members = const [
        SpaceMember(userId: 'u1', role: SpaceRole.member, displayName: 'Ana'),
      ];
      await tapKey(tester, 'decor-save');
      expect(
        find.text('Já não tens permissão para personalizar este espaço.'),
        findsOneWidget,
      );
      expect(find.text('Divisão guardada.'), findsNothing);
      expect(_editor, findsNothing);
      expect(find.textContaining('1 objeto'), findsNothing);
      expect(find.text('Sair sem guardar?'), findsNothing);
    });
  });

  group('sair', () {
    testWidgets('sair com alterações por guardar pede confirmação', (
      tester,
    ) async {
      final home = AuditHousehold();
      await _openEditor(tester, home);
      await _place(tester, DecorItem.chair);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Sair sem guardar?'), findsOneWidget);
      expect(
        find.text('As alterações desta divisão ainda não foram guardadas.'),
        findsOneWidget,
      );
      await tapKey(tester, 'decor-keep-editing');
      expect(_draft(tester).current.objects, hasLength(1));

      // O botão de voltar do Android faz o mesmo.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapKey(tester, 'decor-leave');
      expect(_editor, findsNothing);
      expect(find.byKey(const Key('floorplan-item-z-k')), findsOneWidget);
      expect(home.decorations.saved, isEmpty);
    });

    testWidgets('sem alterações sai logo, com a divisão selecionada', (
      tester,
    ) async {
      await openLumina(tester, AuditHousehold(), route: AppRoutes.floorplan);
      await tapKey(tester, 'floorplan-item-z-k');
      await tapKey(tester, 'floorplan-zone-customize');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Sair sem guardar?'), findsNothing);
      expect(
        tester.getSemantics(find.byKey(const Key('floorplan-zone-z-k'))),
        isSemantics(isSelected: true),
      );
    });

    testWidgets('o menu lateral também pergunta antes de sair', (tester) async {
      await _openEditor(tester, AuditHousehold(), size: webDesktop);
      await _place(tester, DecorItem.chair);
      await tester.tap(find.text('Tarefas'));
      await tester.pumpAndSettle();
      expect(find.text('Sair sem guardar?'), findsOneWidget);
      await tapKey(tester, 'decor-keep-editing');
      expect(_editor, findsOneWidget);
      await tester.tap(find.text('Tarefas'));
      await tester.pumpAndSettle();
      await tapKey(tester, 'decor-leave');
      expect(_editor, findsNothing);
      expect(find.byKey(const Key('tasks-refresh')), findsOneWidget);
    });
  });

  group('leitor de ecrã', () {
    testWidgets('diz o objeto, a posição, a rotação e o que está escolhido', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final home = AuditHousehold();
      home.decorations.byZone['z-k'] = _saved([
        _at('a', DecorItem.sofa, 1, 2, 90),
      ]);
      await _openEditor(tester, home, size: webDesktop);
      expect(
        tester.getSemantics(find.byKey(const Key('decor-object-a'))),
        isSemantics(
          label: 'Sofá, coluna 2, linha 3, rodado 90 graus',
          isButton: true,
          isSelected: false,
          hasTapAction: true,
        ),
      );
      final card = tester.getSemantics(
        await reveal(tester, 'decor-item-sofa_2'),
      );
      expect(card, isSemantics(label: 'Sofá, 3 por 1 células'));
      tester.semantics.performAction(
        find.semantics.byLabel('Sofá, coluna 2, linha 3, rodado 90 graus'),
        SemanticsAction.tap,
      );
      await tester.pumpAndSettle();
      expect(_draft(tester).selected!.id, 'a');
      await _tab(tester, 'Chão');
      expect(
        tester.getSemantics(find.byKey(const Key('floor_default'))),
        isSemantics(label: 'Chão atual', isSelected: true),
      );
      handle.dispose();
    });
  });

  group('letra a 200%', () {
    for (final size in [narrowPhone, commonPhone, webDesktop]) {
      testWidgets(
        'nada transborda nem fica cortado a ${size.width.toInt()} px',
        (tester) async {
          Future<void> check(String where) async {
            expect(tester.takeException(), isNull, reason: where);
            // As divisões da planta não crescem: o nome inteiro está na lista.
            final plan = {'Varanda das plantas', 'Lavandaria'};
            final issues = await cutTextIssues(tester);
            expect(
              issues.where((i) => !plan.any(i.contains)),
              isEmpty,
              reason: where,
            );
          }

          await openLumina(
            tester,
            AuditHousehold(),
            size: size,
            textScale: 2,
            route: AppRoutes.customizeZone('z-k'),
          );
          await check('ao abrir');
          await _place(tester, DecorItem.dishwasher);
          await tapKey(tester, 'decor-move');
          await check('a mover');
          for (final label in ['Chão', 'Paredes']) {
            await tester.ensureVisible(find.text(label).first);
            await tester.pumpAndSettle();
            await _tab(tester, label);
            await check(label);
          }
        },
      );
    }
  });

  group('perder a decoração', () {
    AuditHousehold decorated() => AuditHousehold()
      ..decorations.byZone['z-k'] = _saved([_at('a', DecorItem.stove, 0, 0)]);

    testWidgets('apagar uma divisão decorada diz tudo o que se perde', (
      tester,
    ) async {
      await openLumina(tester, decorated(), route: AppRoutes.floorplan);
      await tapKey(tester, 'floorplan-item-z-k');
      await tapKey(tester, 'floorplan-zone-delete');
      expect(
        find.text(
          'As tarefas e as regras da Luma ligadas a esta divisão ficam sem '
          'divisão. O chão, a cor e os objetos desta divisão também são '
          'apagados. Esta ação não pode ser anulada.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('aplicar um modelo avisa só se houver decoração', (
      tester,
    ) async {
      final warning = find.textContaining(
        'A decoração das divisões atuais também é apagada.',
      );
      for (final home in [AuditHousehold(), decorated()]) {
        await openLumina(tester, home, route: AppRoutes.floorplan);
        await tapKey(tester, 'floorplan-templates');
        await tester.tap(
          find.byWidgetPredicate((w) {
            final key = w.key;
            return key is ValueKey<String> &&
                key.value.startsWith('floorplan-template-');
          }).first,
        );
        await tester.pumpAndSettle();
        expect(
          warning,
          home.decorations.byZone.isEmpty ? findsNothing : findsOneWidget,
        );
        await tester.tap(find.text('Cancelar').last);
        await tester.pumpAndSettle();
      }
    });
  });
}
