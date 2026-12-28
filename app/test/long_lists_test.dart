import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/list_limits.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:lumina/domain/models/points_event.dart';
import 'package:lumina/domain/models/settlement.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/shared/widgets/lumina_item_card.dart';

import 'hardening_support.dart';

DateTime _ago(int minutes) => auditNow.subtract(Duration(minutes: minutes));

/// Uma casa vazia, só com a lista longa que interessa a cada teste.
AuditHousehold _home() => AuditHousehold(full: false);

List<Task> _doneTasks(int count) => [
  for (var i = 0; i < count; i++)
    Task(
      id: 'f$i',
      spaceId: 's1',
      title: 'Feita $i',
      status: TaskStatus.done,
      createdAt: _ago(100000),
      completedAt: _ago(i),
      verifiedAt: _ago(i),
    ),
];

void main() {
  final t = AppLocalizationsPtPt();
  setUpAll(loadLuminaFonts);

  test('cutToLimit diz se há mais e nunca mostra a linha a mais', () {
    final whole = cutToLimit([1, 2, 3], 3);
    expect(whole.shown, [1, 2, 3]);
    expect(whole.hasMore, isFalse);
    final cut = cutToLimit([1, 2, 3, 4], 3);
    expect(cut.shown, [1, 2, 3]);
    expect(cut.hasMore, isTrue);
  });

  testWidgets('tarefas: «Ver mais» traz as confirmadas mais antigas', (
    tester,
  ) async {
    final home = _home();
    home.tasks.tasks = [
      for (var i = 0; i < 30; i++)
        Task(
          id: 'p$i',
          spaceId: 's1',
          title: 'Por fazer $i',
          status: TaskStatus.todo,
          createdAt: _ago(i),
        ),
      ..._doneTasks(230),
    ];
    await openLumina(tester, home, route: AppRoutes.tasks);
    // Só se constroem os cartões que estão perto da vista.
    expect(find.byType(Checkbox).evaluate().length, lessThan(40));
    await reveal(tester, 'list-more-tasks');
    expect(find.text(t.listShowingRecent(200)), findsOneWidget);
    expect(find.text('Feita 199'), findsOneWidget);
    expect(find.text('Feita 200'), findsNothing);
    await tapKey(tester, 'list-more-tasks');
    expect(find.text('Feita 200'), findsOneWidget);
    await reveal(tester, 'list-status-tasks');
    expect(find.text(t.listShowingAll), findsOneWidget);
    expect(find.byKey(const Key('list-more-tasks')), findsNothing);
  });

  testWidgets('se «Ver mais» falhar, a lista fica e tenta-se outra vez', (
    tester,
  ) async {
    final home = _home();
    home.tasks.tasks = _doneTasks(230);
    await openLumina(tester, home, route: AppRoutes.tasks);
    await reveal(tester, 'list-more-tasks');
    home.tasks.listError = Exception('SocketException: Failed host lookup');
    await tapKey(tester, 'list-more-tasks');
    expect(find.text('Feita 199'), findsOneWidget);
    final error = find.byKey(const Key('list-more-error-tasks'));
    expect(error, findsOneWidget);
    expect(find.textContaining(t.errorNetwork), findsWidgets);
    home.tasks.listError = null;
    await tester.tap(find.descendant(of: error, matching: find.text(t.retry)));
    await tester.pumpAndSettle();
    expect(find.text('Feita 200'), findsOneWidget);
    expect(find.byKey(const Key('list-stale')), findsNothing);
  });

  testWidgets('compras: os comprados antigos vêm com «Ver mais»', (
    tester,
  ) async {
    final home = _home();
    home.shopping.items = [
      for (var i = 0; i < 205; i++)
        ShoppingItem(
          id: 'b$i',
          spaceId: 's1',
          name: 'Comprado $i',
          status: ShoppingStatus.bought,
          createdAt: _ago(100000),
          boughtAt: _ago(i),
        ),
    ];
    await openLumina(tester, home, route: AppRoutes.shopping);
    await reveal(tester, 'list-more-shopping');
    expect(find.text('Comprado 200'), findsNothing);
    await tapKey(tester, 'list-more-shopping');
    await reveal(tester, 'list-status-shopping');
    expect(find.text('Comprado 204'), findsOneWidget);
  });

  testWidgets('despesas: as antigas vêm com «Ver mais»', (tester) async {
    final home = _home();
    home.expenses.items = [
      for (var i = 0; i < 205; i++)
        Expense(
          id: 'e$i',
          spaceId: 's1',
          title: 'Despesa $i',
          amountCents: 1000,
          currency: 'EUR',
          paidBy: 'u1',
          split: SplitMethod.equal,
          spentAt: _ago(i * 1440),
          createdBy: 'u1',
          createdAt: _ago(i * 1440),
        ),
    ];
    await openLumina(tester, home, route: AppRoutes.expenses);
    expect(find.byType(LuminaItemCard).evaluate().length, lessThan(30));
    await reveal(tester, 'list-more-expenses');
    expect(find.text('Despesa 200'), findsNothing);
    await tapKey(tester, 'list-more-expenses');
    await reveal(tester, 'list-status-expenses');
    expect(find.text('Despesa 204', skipOffstage: false), findsOneWidget);
  });

  testWidgets('acertos: têm o seu próprio «Ver mais»', (tester) async {
    final home = _home();
    home.expenses.settlements = [
      for (var i = 0; i < 205; i++)
        Settlement(
          id: 'a$i',
          spaceId: 's1',
          fromUser: 'u1',
          toUser: 'u2',
          amountCents: 100 + i,
          settledAt: _ago(i * 1440),
          createdBy: 'u1',
        ),
    ];
    await openLumina(tester, home, route: AppRoutes.expenses);
    expect(find.byType(LuminaItemCard).evaluate().length, lessThan(30));
    await reveal(tester, 'list-more-settlements');
    expect(find.byKey(const Key('expenses-settlement-a200')), findsNothing);
    await tapKey(tester, 'list-more-settlements');
    await reveal(tester, 'expenses-settlement-a204');
  });

  testWidgets('pontos: o total só se soma com todos os eventos à vista', (
    tester,
  ) async {
    final home = _home();
    home.rpc.errors['my_dashboard'] = StateError('avaria');
    home.points.events = [
      for (var i = 0; i < 60; i++)
        PointsEvent(
          id: 'p$i',
          spaceId: 's1',
          userId: 'u1',
          reason: PointsReason.taskDone,
          points: 10,
          createdAt: _ago(i),
        ),
    ];
    await openLumina(tester, home, route: AppRoutes.points);
    expect(find.text(t.pointsTotalUnavailable), findsOneWidget);
    await tapKey(tester, 'list-more-points');
    await reveal(tester, 'points-event-p59');
    await reveal(tester, 'points-total');
    expect(find.text('600'), findsOneWidget);
  });

  testWidgets('uma atualização falhada não apaga o que já se via', (
    tester,
  ) async {
    final home = _home();
    home.tasks.tasks = _doneTasks(3);
    await openLumina(tester, home, route: AppRoutes.tasks);
    home.tasks.listError = Exception('SocketException: Failed host lookup');
    await tester.fling(find.text('Feita 0'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Feita 0'), findsOneWidget);
    expect(find.byKey(const Key('list-stale')), findsOneWidget);
    expect(find.textContaining(t.errorShowingPrevious), findsOneWidget);
  });

  testWidgets('U-02: sem o saldo também se registam despesas', (tester) async {
    final home = _home()..expenses.balanceError = StateError('avaria');
    await openLumina(tester, home, route: AppRoutes.expenses);
    expect(find.byKey(const Key('expenses-balance-error')), findsOneWidget);
    expect(find.text(t.expensesBalanceError), findsOneWidget);
    expect(find.byKey(const Key('expenses-settle')), findsOneWidget);
    await tapKey(tester, 'expenses-create');
    expect(find.byKey(const Key('expenses-create-submit')), findsOneWidget);
  });
}
