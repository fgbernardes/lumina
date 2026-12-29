import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/dynamic_decor_catalog_repository.dart';
import 'package:lumina/data/repositories/zone_decoration_repository.dart';
import 'package:lumina/domain/models/decor_access.dart';
import 'package:lumina/features/floorplan/decoration/decor_objects.dart';
import 'package:lumina/features/floorplan/decoration/decoration_stage.dart';
import 'package:lumina/shared/widgets/premium_badge.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'hardening_support.dart';

const row = {
  'key': 'banco',
  'category': 'kitchen',
  'width': 2,
  'height': 1,
  'is_premium': false,
  'is_reward': false,
  'name_pt': 'Bancada móvel',
};

class House extends AuditHousehold {
  House(this.catalog);
  final Catalog catalog;

  @override
  Widget app() {
    final scope = super.app() as ProviderScope;
    return ProviderScope(
      overrides: [
        ...scope.overrides,
        dynamicCatalogProvider.overrideWith((ref) async => catalog),
      ],
      child: scope.child,
    );
  }
}

Future<void> search(WidgetTester tester, House home) async {
  await openLumina(
    tester,
    home,
    route: AppRoutes.customizeZone('z-k'),
    size: const Size(320, 800),
    textScale: 2,
  );
  await tester.enterText(find.byKey(const Key('decor-search')), 'movel');
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadLuminaFonts);
  testWidgets('procura, roda, move e guarda a chave nova', (tester) async {
    final home = House(await loadCatalog((_) async => [row]));
    await search(tester, home);
    expect(find.text('Bancada móvel'), findsOneWidget);
    await tapKey(tester, 'decor-item-banco');
    await tapKey(tester, 'decor-add');
    await tapKey(tester, 'decor-rotate');
    final draft = tester
        .widget<DecorationStage>(find.byType(DecorationStage))
        .draft;
    final x = draft.selected!.x;
    draft.nudge(1, 0);
    await tester.pumpAndSettle();
    draft.remove();
    expect(draft.current.objects, isEmpty);
    draft.undo();
    await tester.pumpAndSettle();
    await tapKey(tester, 'decor-save');
    final saved = home.decorations.saved.single.$2.objects.single;
    expect(saved.catalogKey, 'banco');
    expect(saved.rotation, 90);
    expect(saved.x, greaterThan(x));
    expect(saved.pebbles, isFalse);
  });

  testWidgets('a planta desenha a única peça mesmo fora do enum', (
    tester,
  ) async {
    final catalog = await loadCatalog((_) async => [row]);
    final zone = decorationsFromRows([
      {
        'id': 'z-k',
        'zone_objects': [
          {
            'id': 'a',
            'catalog_key': 'banco',
            'x': 500,
            'y': 500,
            'updated_at': '2026-01-01T00:00:00Z',
          },
        ],
      },
    ], catalog: catalog).values.single;
    expect(zone.known, isEmpty);
    final home = House(catalog);
    home.decorations.byZone['z-k'] = zone;
    await openLumina(tester, home, route: AppRoutes.floorplan);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is DecorObjectsPainter,
      ),
      findsOneWidget,
    );
  });

  for (final (premium, edition, earned, visible, allowed) in [
    (true, false, false, true, false),
    (true, false, true, true, true),
    (true, true, false, true, true),
    (false, true, false, false, false),
    (false, false, true, true, true),
  ]) {
    testWidgets('premium $premium, edição $edition, ganha $earned', (
      tester,
    ) async {
      final home = House(
        await loadCatalog(
          (_) async => [
            {...row, 'is_premium': premium, 'is_reward': !premium},
          ],
        ),
      );
      home.decorAccess.access = DecorAccess(
        editionAccess: edition,
        unlocked: {if (earned) 'banco'},
      );
      await search(tester, home);
      expect(
        find.text('Bancada móvel'),
        visible ? findsOneWidget : findsNothing,
      );
      if (!visible) return;
      expect(
        find.byType(PremiumBadge),
        premium ? findsOneWidget : findsNothing,
      );
      await tapKey(tester, 'decor-item-banco');
      final draft = tester
          .widget<DecorationStage>(find.byType(DecorationStage))
          .draft;
      expect(draft.add(), allowed);
      if (!allowed) {
        expect(find.textContaining('premium por desbloquear'), findsOneWidget);
      }
    });
  }

  test(
    'sem nome, ignora linhas inválidas e preserva o catálogo local',
    () async {
      final catalog = await loadCatalog((columns) async {
        if (columns.contains('name_pt')) {
          throw const PostgrestException(message: 'name_pt', code: '42703');
        }
        return [
          {...row, 'width': 0, 'key': 'invalida'},
          {...row, 'key': 'chair'},
          {...row}..remove('name_pt'),
        ];
      });
      expect(catalog.keys, ['banco']);
      expect(catalog.values.single.name, isNull);
      expect(
        await loadCatalog(
          (_) async => throw const PostgrestException(
            message: 'decor_catalog',
            code: '42P01',
          ),
        ),
        isEmpty,
      );
    },
  );
}
