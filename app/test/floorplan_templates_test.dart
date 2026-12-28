import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/floorplan.dart';
import 'package:lumina/features/floorplan/floorplan_screen.dart';
import 'package:lumina/features/floorplan/zone_floor.dart';

import 'hardening_support.dart';

/// Os modelos de planta tal como estão na base de dados, para o ecrã ser
/// testado com as divisões que as pessoas vão ver.
Map<String, List<Zone>> _templates() {
  final sql = File('../backend/supabase/seed/0002_floorplan_templates.sql')
      .readAsStringSync();
  final zones = <String, List<Zone>>{};
  final row = RegExp(
    r"\('[^']*?(\d)', '(zone\.\w+)',\s+'(\w+)',\s+(\d+), (\d+), (\d+), (\d+)\)",
  );
  for (final match in row.allMatches(sql)) {
    final list = zones.putIfAbsent(
      const {'1': 'T2', '2': 'garagem', '3': 'armazém'}[match[1]]!,
      () => [],
    );
    list.add(
      Zone(
        id: 'z${list.length}',
        floorplanId: 'fp1',
        spaceId: 's1',
        name: match[2]!,
        kind: fromDbEnum(ZoneKind.values, match[3]!),
        x: int.parse(match[4]!),
        y: int.parse(match[5]!),
        width: int.parse(match[6]!),
        height: int.parse(match[7]!),
        sortOrder: list.length,
      ),
    );
  }
  return zones;
}

void main() {
  setUpAll(loadLuminaFonts);

  final templates = _templates();

  test('lê os três modelos do ficheiro SQL', () {
    expect(templates.map((name, zones) => MapEntry(name, zones.length)), {
      'T2': 7,
      'garagem': 4,
      'armazém': 6,
    });
  });

  Future<void> open(
    WidgetTester tester,
    List<Zone> zones, {
    Size size = commonPhone,
    double textScale = 1,
  }) async {
    final home = AuditHousehold();
    home.floorplan.zones = zones;
    await openLumina(
      tester,
      home,
      size: size,
      textScale: textScale,
      route: AppRoutes.floorplan,
    );
  }

  for (final entry in templates.entries) {
    for (final (size, textScale) in [
      (commonPhone, 1.0),
      (commonPhone, 1.3),
      (commonPhone, 2.0),
      (narrowPhone, 1.0),
      (webDesktop, 1.0),
    ]) {
      testWidgets('${entry.key}: nomes inteiros em $size, letra $textScale', (
        tester,
      ) async {
        await open(tester, entry.value, size: size, textScale: textScale);
        final grid = find.byKey(const Key('floorplan-grid'));
        final names = find.descendant(of: grid, matching: find.byType(Text));
        expect(names, findsNWidgets(entry.value.length));
        expect(
          (await cutTextIssues(tester)).where(
            (issue) => names.evaluate().any(
              (e) => issue.contains('«${(e.widget as Text).data}»'),
            ),
          ),
          isEmpty,
        );
        for (final name in names.evaluate()) {
          final text = name.widget as Text;
          expect(
            text.textScaler!.scale(text.style!.fontSize!),
            greaterThanOrEqualTo(9.5),
            reason: 'letra pequena demais: ${text.data}',
          );
        }
      });
    }
  }

  testWidgets('numa divisão muito estreita nenhuma palavra se parte', (
    tester,
  ) async {
    // A lavandaria da casa de teste só tem duas colunas de largura.
    await openLumina(
      tester,
      AuditHousehold(),
      size: commonPhone,
      route: AppRoutes.floorplan,
    );
    expect(
      (await cutTextIssues(tester)).where((i) => i.contains('partida')),
      isEmpty,
    );
  });

  testWidgets('o selo «Em dia» não tapa nome nenhum', (tester) async {
    for (final zones in [
      ...templates.values,
      AuditHousehold().floorplan.zones,
    ]) {
      await open(tester, zones);
      for (final zone in zones) {
        final cell = find.byKey(Key('floorplan-zone-${zone.id}'));
        final badge = find.byKey(Key('floorplan-zone-ok-${zone.id}'));
        if (badge.evaluate().isEmpty) continue;
        final name = find.descendant(of: cell, matching: find.byType(Text));
        expect(
          tester.getRect(badge).overlaps(tester.getRect(name)),
          isFalse,
          reason: zone.name,
        );
      }
    }
  });

  test('cada tipo de divisão tem o chão que lhe serve', () {
    for (final kind in ZoneKind.values) {
      expect(
        zoneFloor(kind) == ZoneFloor.woodWithRug,
        kind == ZoneKind.livingRoom || kind == ZoneKind.bedroom,
        reason: 'tábuas com tapete em ${kind.name}',
      );
    }
    expect(zoneFloor(ZoneKind.garageBay), ZoneFloor.parkingBay);
    expect(zoneFloor(ZoneKind.storageArea), ZoneFloor.concrete);
    expect(zoneFloor(ZoneKind.hallway), ZoneFloor.slabs);
    expect(zoneFloor(ZoneKind.bathroom), ZoneFloor.tiles);
  });

  testWidgets('a planta desenha o chão de cada divisão', (tester) async {
    final zones = [...templates['garagem']!, ...templates['armazém']!.skip(1)];
    await open(tester, templates['garagem']!);
    final painters = tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(FloorplanScreen),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((paint) => paint.painter)
        .whereType<ZoneFloorPainter>()
        .map((painter) => painter.kind);
    expect(painters, unorderedEquals(zones.take(4).map((z) => z.kind)));
  });
}
