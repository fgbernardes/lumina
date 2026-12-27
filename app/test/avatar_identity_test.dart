import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/shared/widgets/lumina_illustrations.dart';

import 'hardening_support.dart';

/// A mesma pessoa tem o mesmo avatar em todos os ecrãs.
void main() {
  setUpAll(loadLuminaFonts);

  Map<String, Set<String?>> idsByName(WidgetTester tester) {
    final ids = <String, Set<String?>>{};
    for (final avatar in tester.widgetList<LuminaMemberAvatar>(
      find.byType(LuminaMemberAvatar, skipOffstage: false),
    )) {
      ids.putIfAbsent(avatar.name, () => {}).add(avatar.userId);
    }
    return ids;
  }

  testWidgets('Membros, Luma, regras, formulário e tarefa usam o userId', (
    tester,
  ) async {
    final home = AuditHousehold();
    final userIds = {
      for (final m in home.members.members) m.displayName: m.userId,
    };
    final seen = <String, Set<String>>{};

    void check(String screen) {
      final ids = idsByName(tester);
      expect(ids, isNotEmpty, reason: 'sem avatares em $screen');
      ids.forEach((name, found) {
        final expected = userIds[name];
        if (expected == null) return;
        expect(found, {expected}, reason: '$name em $screen');
        seen.putIfAbsent(name, () => {}).add(screen);
      });
    }

    Future<void> open(String route) => openLumina(tester, home, route: route);

    await open(AppRoutes.members);
    check('Membros');
    await open(AppRoutes.luma);
    check('Luma');
    await tester.tap(find.text('Regras'));
    await tester.pumpAndSettle();
    check('Regras');
    await tapKey(tester, 'luma-rule-r1');
    check('Formulário da regra');
    await open(AppRoutes.tasks);
    await tapKey(tester, 'task-tile-t1');
    await reveal(tester, 'task-cpe-section');
    check('Tarefa');

    expect(
      seen.values.any((screens) => screens.length >= 4),
      isTrue,
      reason: 'ninguém apareceu em quatro ecrãs: $seen',
    );
  });

  testWidgets('o desenho segue a pessoa, não o nome', (tester) async {
    Future<CustomPainter> drawing(String name, String? userId) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: LuminaMemberAvatar(name: name, userId: userId),
          ),
        ),
      );
      return tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(LuminaMemberAvatar),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!;
    }

    final before = await drawing('Constança', 'u1');
    final renamed = await drawing('Constança Figueiredo', 'u1');
    final namesake = await drawing('Constança', 'u2');
    expect(renamed.shouldRepaint(before), isFalse);
    expect(namesake.shouldRepaint(before), isTrue);
  });
}
