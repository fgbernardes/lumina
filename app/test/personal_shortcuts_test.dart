import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:lumina/domain/models/task.dart';

import 'fakes.dart';

final _now = DateTime(2026, 12, 24, 15);

Task _task(String id, String title, {String? assigneeId, DateTime? dueAt}) =>
    Task(
      id: id,
      spaceId: 's1',
      title: title,
      status: TaskStatus.todo,
      createdAt: DateTime.utc(2026, 12, 1),
      assigneeId: assigneeId,
      dueAt: dueAt,
    );

ShoppingItem _item(String id, String name, {String? addedBy}) => ShoppingItem(
  id: id,
  spaceId: 's1',
  name: name,
  status: ShoppingStatus.needed,
  createdAt: DateTime.utc(2026, 12, 1),
  addedBy: addedBy,
);

/// Abre o painel com sessão iniciada (u1) e um espaço escolhido.
Future<void> _openDashboard(
  WidgetTester tester, {
  FakeTasks? tasks,
  FakeShopping? shopping,
}) async {
  final rpc = FakeDashRpc()
    ..responses['my_dashboard'] = {
      'open_tasks': 1,
      'due_soon': 0,
      'overdue': 1,
      'balance_cents': 0,
      'points': 0,
      'my_shopping_needed': 1,
    }
    ..responses['space_dashboard'] = {
      'zones': <Map<String, dynamic>>[],
      'shopping_needed': 2,
      'points_total': null,
      'ranking': <Map<String, dynamic>>[],
      'balances': null,
    };
  await tester.pumpWidget(
    scoped(
      MaterialApp.router(
        locale: const Locale('pt', 'PT'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: buildRouter(
          isLoggedIn: () => true,
          initial: AppRoutes.dashboard,
        ),
      ),
      auth: FakeAuth(signedIn: true),
      rpc: rpc,
      tasks: tasks,
      shopping: shopping,
      clock: () => _now,
    ),
  );
  final c = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  await c.read(currentSpaceProvider.notifier).select('s1');
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('O atalho Em atraso só mostra as minhas tarefas', (tester) async {
    final tasks = FakeTasks([
      _task(
        't1',
        'Minha atrasada',
        assigneeId: 'u1',
        dueAt: DateTime(2026, 12, 20, 10),
      ),
      _task(
        't2',
        'Da Ana atrasada',
        assigneeId: 'u2',
        dueAt: DateTime(2026, 12, 20, 10),
      ),
      _task('t3', 'Minha sem prazo', assigneeId: 'u1'),
    ]);
    await _openDashboard(tester, tasks: tasks);
    await tester.ensureVisible(find.byKey(const Key('my-overdue')));
    await tester.tap(find.byKey(const Key('my-overdue')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tasks-active-filter')), findsOneWidget);
    expect(find.text('As minhas, em atraso'), findsOneWidget);
    expect(find.text('Minha atrasada'), findsOneWidget);
    expect(find.text('Da Ana atrasada'), findsNothing);
    expect(find.text('Minha sem prazo'), findsNothing);
  });

  testWidgets('O atalho Compras só mostra as que eu pus', (tester) async {
    final shopping = FakeShopping([
      _item('i1', 'Leite meu', addedBy: 'u1'),
      _item('i2', 'Pão da Ana', addedBy: 'u2'),
    ]);
    await _openDashboard(tester, shopping: shopping);
    await tester.scrollUntilVisible(
      find.byKey(const Key('my-shopping')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('my-shopping')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('shopping-active-filter')), findsOneWidget);
    expect(find.text('As minhas compras'), findsOneWidget);
    expect(find.text('Leite meu'), findsOneWidget);
    expect(find.text('Pão da Ana'), findsNothing);
  });

  testWidgets('Limpar o filtro mostra as do espaço todo', (tester) async {
    final tasks = FakeTasks([
      _task(
        't1',
        'Minha atrasada',
        assigneeId: 'u1',
        dueAt: DateTime(2026, 12, 20, 10),
      ),
      _task(
        't2',
        'Da Ana atrasada',
        assigneeId: 'u2',
        dueAt: DateTime(2026, 12, 20, 10),
      ),
      _task('t3', 'Minha sem prazo', assigneeId: 'u1'),
    ]);
    await _openDashboard(tester, tasks: tasks);
    await tester.ensureVisible(find.byKey(const Key('my-overdue')));
    await tester.tap(find.byKey(const Key('my-overdue')));
    await tester.pumpAndSettle();
    expect(find.text('Da Ana atrasada'), findsNothing);

    await tester.tap(find.byKey(const Key('tasks-clear-filter')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tasks-active-filter')), findsNothing);
    expect(find.text('Minha atrasada'), findsOneWidget);
    expect(find.text('Da Ana atrasada'), findsOneWidget);
    expect(find.text('Minha sem prazo'), findsOneWidget);
  });
}
