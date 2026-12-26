import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/floorplan.dart';
import 'package:lumina/features/account/account_screen.dart';
import 'package:lumina/features/auth/auth_screen.dart';
import 'package:lumina/features/auth/reset_password_screen.dart';
import 'package:lumina/features/floorplan/floorplan_screen.dart';
import 'package:lumina/features/luma/luma_screen.dart';
import 'package:lumina/features/points/points_screen.dart';
import 'package:lumina/features/privacy/privacy_screen.dart';
import 'package:lumina/features/spaces/invite_screen.dart';
import 'package:lumina/features/dashboard/dashboard_screen.dart';
import 'package:lumina/features/expenses/expenses_screen.dart';
import 'package:lumina/features/members/members_screen.dart';
import 'package:lumina/features/shopping/shopping_screen.dart';
import 'package:lumina/features/spaces/spaces_screen.dart';
import 'package:lumina/features/tasks/tasks_screen.dart';

import 'fakes.dart';
import 'source_scan.dart';

Future<void> _checkScreen(
  WidgetTester tester,
  Widget screen, {
  bool selectSpace = true,
  bool signedIn = true,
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
        auth: FakeAuth(signedIn: signedIn),
        spaces: FakeSpaces(spaces),
        members: FakeSpaceMembers(members),
        floorplan: FakeFloorplan(
          plan: const Floorplan(id: 'fp1', spaceId: 's1'),
          zones: [kitchenZone, livingZone],
        ),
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
      final missing = [
        for (final (:path, :source) in libSources())
          for (final line in iconButtonsWithoutTooltip(source)) '$path:$line',
      ];
      expect(missing, isEmpty, reason: 'IconButton sem tooltip: $missing');
    });

    test('o tooltip de outro widget não conta', () {
      expect(
        iconButtonsWithoutTooltip(
          "IconButton(onPressed: f, icon: a),\nIconButton(tooltip: 'x', icon: a)",
        ),
        [1],
      );
      expect(
        iconButtonsWithoutTooltip("IconButton.filled(icon: Tip(tooltip: 'x'))"),
        [1],
      );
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

    testWidgets('Entrada cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(
        tester,
        const AuthScreen(isConfiguredOverride: true),
        selectSpace: false,
        signedIn: false,
      );
    });

    testWidgets('Nova palavra-passe cumpre alvos >= 48dp e etiquetas', (
      tester,
    ) async {
      await _checkScreen(
        tester,
        const ResetPasswordScreen(),
        selectSpace: false,
      );
    });

    testWidgets('Convite cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(
        tester,
        const InviteScreen(token: 'tok-xyz'),
        selectSpace: false,
      );
    });

    testWidgets('Conta cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(tester, const AccountScreen(), selectSpace: false);
    });

    testWidgets('Privacidade cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(tester, const PrivacyScreen(), selectSpace: false);
    });

    testWidgets('Luma cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(tester, const LumaScreen());
    });

    testWidgets('Planta cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(tester, const FloorplanScreen());
    });

    testWidgets('Pontos cumpre alvos >= 48dp e etiquetas', (tester) async {
      await _checkScreen(tester, const PointsScreen());
    });
  });
}
