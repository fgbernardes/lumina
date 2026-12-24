import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/features/dashboard/dashboard_screen.dart';
import 'package:lumina/features/expenses/expenses_screen.dart';
import 'package:lumina/features/members/members_screen.dart';
import 'package:lumina/features/shopping/shopping_screen.dart';
import 'package:lumina/features/spaces/spaces_screen.dart';
import 'package:lumina/features/tasks/tasks_screen.dart';

import 'fakes.dart';

Future<void> _checkScreen(
  WidgetTester tester,
  Widget screen, {
  bool selectSpace = true,
}) async {
  final handle = tester.ensureSemantics();
  try {
    final members = [
      const SpaceMember(
        userId: 'u1',
        role: SpaceRole.admin,
        displayName: 'Filipe',
      ),
    ];
    final spaces = [
      const SpaceSummary(
        id: 's1',
        name: 'Casa Graça',
        kind: SpaceKind.house,
        role: SpaceRole.admin,
      ),
    ];
    await tester.pumpWidget(
      scoped(
        localized(child: screen),
        auth: FakeAuth(signedIn: true),
        spaces: FakeSpaces(spaces),
        members: FakeSpaceMembers(members),
      ),
    );
    if (selectSpace) {
      final c = ProviderScope.containerOf(
        tester.element(find.byWidget(screen)),
      );
      await c.read(currentSpaceProvider.notifier).select('s1');
      await tester.pump();
    }
    await tester.pumpAndSettle();

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  } finally {
    handle.dispose();
  }
}

void main() {
  group('R-40: acessibilidade de etiquetas e alvos de toque', () {
    test('todos os IconButton em lib/ têm tooltip', () {
      final libDir = Directory('lib');
      final missing = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final norm = entity.path.replaceAll('\\', '/');
        if (norm.contains('lib/core/i18n/gen/')) continue;
        final content = entity.readAsStringSync();
        var idx = 0;
        while ((idx = content.indexOf('IconButton(', idx)) != -1) {
          final end = (idx + 450) > content.length ? content.length : idx + 450;
          final snippet = content.substring(idx, end);
          if (!snippet.contains('tooltip:')) {
            final line = content.substring(0, idx).split('\n').length;
            missing.add('$norm:$line');
          }
          idx += 11;
        }
      }
      expect(missing, isEmpty, reason: 'IconButton sem tooltip: $missing');
    });

    testWidgets('Dashboard cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(tester, const DashboardScreen());
    });

    testWidgets('Tarefas cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(tester, const TasksScreen());
    });

    testWidgets('Compras cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(tester, const ShoppingScreen());
    });

    testWidgets('Despesas cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(tester, const ExpensesScreen());
    });

    testWidgets('Membros cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(tester, const MembersScreen());
    });

    testWidgets('Espaços cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(tester, const SpacesScreen(), selectSpace: false);
    });
  });
}
