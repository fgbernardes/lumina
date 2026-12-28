import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/plant.dart';
import 'package:lumina/domain/models/zone_decoration.dart';

import 'hardening_support.dart';

DecorObject _plant(
  String id,
  PlantState plant, [
  DecorItem item = DecorItem.monstera,
]) => DecorObject(id: id, catalogKey: item.key, x: 500, y: 500, plant: plant);

AuditHousehold _home(
  List<DecorObject> objects, {
  SpaceRole role = SpaceRole.member,
}) => AuditHousehold(role: role)
  ..decorations.byZone['z-k'] = ZoneDecoration(objects: objects, version: 'v0');

Future<void> _open(WidgetTester tester, AuditHousehold home) async {
  await openLumina(tester, home, route: AppRoutes.floorplan);
  await tapKey(tester, 'floorplan-item-z-k');
}

bool _enabled(WidgetTester tester, String key) =>
    tester.widget<ButtonStyleButton>(find.byKey(Key(key))).enabled;

const _dry = PlantState(size: PlantSize.medium, wilted: true);

void main() {
  setUpAll(loadLuminaFonts);

  for (final role in [SpaceRole.member, SpaceRole.admin]) {
    testWidgets('${role.name} rega uma planta murcha e ela recupera', (
      tester,
    ) async {
      final home = _home([_plant('p1', _dry)], role: role);
      await openLumina(tester, home, route: AppRoutes.floorplan);
      expect(find.textContaining('1 planta murcha'), findsOneWidget);
      await tapKey(tester, 'floorplan-item-z-k');
      expect(find.text('Monstera'), findsOneWidget);
      expect(find.text('Murcha, precisa de água · Média'), findsOneWidget);
      final water = await reveal(tester, 'plant-water-p1');
      expect(tester.getSize(water).height, greaterThanOrEqualTo(48));
      await tapKey(tester, 'plant-water-p1');
      expect(home.decorations.cared, [('p1', PlantAction.water)]);
      expect(find.text('Regaste: Monstera.'), findsOneWidget);
      expect(find.text('Verde e esplendorosa · Média'), findsOneWidget);
      // Regar não grava a decoração, que é só dos admins.
      expect(home.decorations.saved, isEmpty);
      expect(find.textContaining('planta murcha'), findsNothing);
    });
  }

  testWidgets('podar baixa um tamanho e uma planta jovem não se poda', (
    tester,
  ) async {
    final home = _home([
      _plant('p1', const PlantState(size: PlantSize.medium)),
    ]);
    await _open(tester, home);
    await tapKey(tester, 'plant-prune-p1');
    expect(home.decorations.cared, [('p1', PlantAction.prune)]);
    expect(find.text('Podaste: Monstera.'), findsOneWidget);
    expect(
      find.text('Verde e esplendorosa · Pequena, ainda jovem'),
      findsOneWidget,
    );
    expect(_enabled(tester, 'plant-prune-p1'), isFalse);
    expect(_enabled(tester, 'plant-water-p1'), isTrue);
  });

  testWidgets('dois toques seguidos contam como um', (tester) async {
    final home = _home([_plant('p1', _dry), _plant('p2', _dry)]);
    await _open(tester, home);
    await reveal(tester, 'plant-water-p1');
    final gate = home.decorations.gate = Completer<void>();
    await tester.tap(find.byKey(const Key('plant-water-p1')));
    await tester.tap(find.byKey(const Key('plant-water-p1')));
    await tester.pump();
    expect(_enabled(tester, 'plant-water-p2'), isFalse);
    expect(_enabled(tester, 'plant-prune-p1'), isFalse);
    gate.complete();
    await tester.pumpAndSettle();
    expect(home.decorations.cared, hasLength(1));
    expect(_enabled(tester, 'plant-water-p2'), isTrue);
  });

  testWidgets('quando falha diz porquê e deixa tentar outra vez', (
    tester,
  ) async {
    final home = _home([_plant('p1', _dry)]);
    home.decorations.careError = StateError('falha');
    await _open(tester, home);
    await tapKey(tester, 'plant-water-p1');
    expect(
      find.text('Não foi possível tratar da planta. Tenta outra vez.'),
      findsOneWidget,
    );
    expect(find.text('Murcha, precisa de água · Média'), findsOneWidget);
    home.decorations.careError = null;
    await tapKey(tester, 'plant-water-p1');
    expect(find.byKey(const Key('plant-care-error')), findsNothing);
    expect(find.text('Verde e esplendorosa · Média'), findsOneWidget);
  });

  testWidgets('duas plantas iguais têm número e botões com nomes diferentes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(
      tester,
      _home([
        _plant('p1', _dry),
        _plant('p2', _dry),
        _plant('p3', _dry, DecorItem.fern),
      ]),
    );
    for (final name in ['Monstera 1', 'Monstera 2', 'Feto']) {
      expect(find.text(name), findsOneWidget);
      expect(find.bySemanticsLabel('Regar: $name'), findsOneWidget);
      expect(find.bySemanticsLabel('Podar: $name'), findsOneWidget);
    }
    semantics.dispose();
  });

  testWidgets('uma divisão sem plantas não fala delas', (tester) async {
    await _open(
      tester,
      _home([const DecorObject(id: 'o1', catalogKey: 'stove', x: 500, y: 500)]),
    );
    expect(find.byKey(const Key('plant-care')), findsNothing);
    expect(find.text('Plantas'), findsNothing);
  });

  test('uma planta murcha ao fim de sete dias certos', () {
    final watered = DateTime.utc(2026, 12, 20, 12);
    PlantState at(Duration later) => PlantState.at(
      watered.add(later),
      size: PlantSize.small,
      wateredAt: watered,
    );
    expect(at(const Duration(days: 7, seconds: -1)).wilted, isFalse);
    expect(at(const Duration(days: 7)).wilted, isTrue);
    // Um relógio atrasado não a põe murcha.
    expect(at(const Duration(hours: -3)).wilted, isFalse);
  });
}
