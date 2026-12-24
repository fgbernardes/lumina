import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:lumina/domain/models/space.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/features/dashboard/dashboard_screen.dart';
import 'package:lumina/features/expenses/expenses_screen.dart';
import 'package:lumina/features/luma/luma_screen.dart';
import 'package:lumina/features/members/members_screen.dart';
import 'package:lumina/features/shopping/shopping_screen.dart';
import 'package:lumina/features/spaces/spaces_screen.dart';
import 'package:lumina/features/tasks/tasks_screen.dart';

import 'fakes.dart';

Future<void> _pumpScaled(
  WidgetTester tester,
  Widget screen, {
  required double textScale,
  ThemeMode themeMode = ThemeMode.light,
  bool selectSpace = true,
}) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final members = [
    const SpaceMember(
      userId: 'u1',
      role: SpaceRole.admin,
      displayName: 'Filipe Bernardes',
    ),
    const SpaceMember(
      userId: 'u2',
      role: SpaceRole.member,
      displayName: 'Ana Martins',
    ),
  ];
  final spaces = [
    const SpaceSummary(
      id: 's1',
      name: 'Casa da Graça',
      kind: SpaceKind.house,
      role: SpaceRole.admin,
    ),
  ];
  final tasks = [
    Task(
      id: 't1',
      spaceId: 's1',
      title: 'Limpar a cozinha e o fogão',
      status: TaskStatus.todo,
      createdBy: 'u1',
      createdAt: DateTime.utc(2026, 12, 20),
    ),
  ];
  final shopping = [
    ShoppingItem(
      id: 'sh1',
      spaceId: 's1',
      name: 'Detergente ecológico da loiça',
      status: ShoppingStatus.needed,
      addedBy: 'u1',
      createdAt: DateTime.utc(2026, 12, 20),
    ),
  ];
  final expenses = [
    Expense(
      id: 'e1',
      spaceId: 's1',
      title: 'Eletricidade e gás de dezembro',
      amountCents: 8450,
      currency: 'EUR',
      paidBy: 'u1',
      split: SplitMethod.equal,
      spentAt: DateTime(2026, 12, 20),
      createdBy: 'u1',
      createdAt: DateTime.utc(2026, 12, 20),
    ),
  ];

  final errors = <FlutterErrorDetails>[];
  final prevOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    errors.add(details);
  };
  try {
    await tester.pumpWidget(
      scoped(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(360, 780),
            textScaler: TextScaler.linear(textScale),
          ),
          child: localized(
            child: Builder(
              builder: (context) => Theme(
                data: themeMode == ThemeMode.dark
                    ? LuminaTheme.dark()
                    : LuminaTheme.light(),
                child: screen,
              ),
            ),
          ),
        ),
        auth: FakeAuth(signedIn: true),
        spaces: FakeSpaces(spaces),
        members: FakeSpaceMembers(members),
        tasks: FakeTasks(tasks),
        shopping: FakeShopping(shopping),
        expenses: FakeExpenseStore(items: expenses, balance: 4225),
      ),
    );
    if (selectSpace) {
      final c = ProviderScope.containerOf(
        tester.element(find.byWidget(screen)),
      );
      await c.read(currentSpaceProvider.notifier).select('s1');
      await tester.pump();
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
  } finally {
    FlutterError.onError = prevOnError;
  }

  final overflows = errors
      .where((e) => e.exceptionAsString().contains('overflowed'))
      .toList();
  expect(
    overflows,
    isEmpty,
    reason:
        'Overflow em ${screen.runtimeType} a 360dp com scale $textScale: $overflows',
  );
}

void main() {
  group(
    'R-41: escala de texto (1.5x e 2.0x a 360dp) e contraste nos dois temas',
    () {
      testWidgets(
        'Dashboard sem overflow a 360dp com TextScaler 1.5x (claro e escuro)',
        (tester) async {
          await _pumpScaled(
            tester,
            const DashboardScreen(),
            textScale: 1.5,
            themeMode: ThemeMode.light,
          );
          await _pumpScaled(
            tester,
            const DashboardScreen(),
            textScale: 1.5,
            themeMode: ThemeMode.dark,
          );
        },
      );

      testWidgets('Tarefas sem overflow a 360dp com TextScaler 1.5x e 2.0x', (
        tester,
      ) async {
        await _pumpScaled(tester, const TasksScreen(), textScale: 1.5);
        await _pumpScaled(tester, const TasksScreen(), textScale: 2.0);
      });

      testWidgets('Compras sem overflow a 360dp com TextScaler 1.5x e 2.0x', (
        tester,
      ) async {
        await _pumpScaled(tester, const ShoppingScreen(), textScale: 1.5);
        await _pumpScaled(tester, const ShoppingScreen(), textScale: 2.0);
      });

      testWidgets('Despesas sem overflow a 360dp com TextScaler 1.5x', (
        tester,
      ) async {
        await _pumpScaled(tester, const ExpensesScreen(), textScale: 1.5);
      });

      testWidgets('Despesas sem overflow a 360dp com TextScaler 2.0x', (
        tester,
      ) async {
        await _pumpScaled(tester, const ExpensesScreen(), textScale: 2.0);
      });

      testWidgets(
        'Membros e Espaços sem overflow a 360dp com TextScaler 1.5x',
        (tester) async {
          await _pumpScaled(tester, const MembersScreen(), textScale: 1.5);
          await _pumpScaled(
            tester,
            const SpacesScreen(),
            textScale: 1.5,
            selectSpace: false,
          );
        },
      );

      testWidgets('Luma sem overflow a 360dp com TextScaler 1.5x', (
        tester,
      ) async {
        await _pumpScaled(tester, const LumaScreen(), textScale: 1.5);
      });

      testWidgets(
        'Contraste WCAG (textContrastGuideline) em Tarefas (claro e escuro)',
        (tester) async {
          final handle = tester.ensureSemantics();
          try {
            await _pumpScaled(
              tester,
              const TasksScreen(),
              textScale: 1.0,
              themeMode: ThemeMode.light,
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            await _pumpScaled(
              tester,
              const TasksScreen(),
              textScale: 1.0,
              themeMode: ThemeMode.dark,
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
          } finally {
            handle.dispose();
          }
        },
      );
    },
  );
}
