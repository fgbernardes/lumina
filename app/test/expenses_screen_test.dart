import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/features/expenses/expenses_screen.dart';

import 'fakes.dart';

final _members = [
  const SpaceMember(userId: 'u1', role: SpaceRole.admin, displayName: 'Filipe'),
  const SpaceMember(userId: 'u2', role: SpaceRole.member, displayName: 'Ana'),
];

Expense _expense({
  String id = 'e1',
  String title = 'Luz',
  int cents = 4500,
  String paidBy = 'u1',
  SplitMethod split = SplitMethod.equal,
}) => Expense(
  id: id,
  spaceId: 's1',
  title: title,
  amountCents: cents,
  currency: 'EUR',
  paidBy: paidBy,
  split: split,
  spentAt: DateTime(2026, 11, 3),
  createdBy: paidBy,
  createdAt: DateTime.utc(2026, 11, 3, 10),
);

Future<void> _pump(
  WidgetTester tester, {
  FakeExpenseStore? expenses,
  FakeSpaceMembers? members,
  String? space = 's1',
}) async {
  await tester.pumpWidget(
    scoped(
      localized(child: const ExpensesScreen()),
      auth: FakeAuth(signedIn: true),
      expenses: expenses ?? FakeExpenseStore(),
      members: members ?? FakeSpaceMembers(_members),
    ),
  );
  if (space != null) {
    final c = ProviderScope.containerOf(
      tester.element(find.byType(ExpensesScreen)),
    );
    await c.read(currentSpaceProvider.notifier).select(space);
  }
  await tester.pump();
}

String _norm(String s) => s.replaceAll(RegExp('[\u00A0\u202F]'), ' ');

Finder _textNorm(String expected) => find.byWidgetPredicate(
  (w) => w is Text && w.data != null && _norm(w.data!) == expected,
);

void main() {
  testWidgets('sem espaço pede para escolher um', (tester) async {
    await _pump(tester, space: null);
    expect(find.text('Ainda não escolheste um espaço.'), findsOneWidget);
    expect(find.text('Escolher espaço'), findsOneWidget);
    expect(find.byKey(const Key('expenses-create')), findsNothing);
  });

  testWidgets('lista vazia e saldo em dia', (tester) async {
    await _pump(tester, expenses: FakeExpenseStore());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('expenses-empty')), findsOneWidget);
    expect(find.text('Ainda não há despesas neste espaço.'), findsOneWidget);
    expect(find.byKey(const Key('expenses-balance')), findsOneWidget);
    expect(find.text('Estás em dia.'), findsOneWidget);
  });

  testWidgets('mostra despesa, quem pagou e saldo a dever', (tester) async {
    await _pump(
      tester,
      expenses: FakeExpenseStore(items: [_expense()], balance: -2250),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('expenses-item-e1')), findsOneWidget);
    expect(find.text('Luz'), findsOneWidget);
    expect(_textNorm('45,00 €'), findsOneWidget);
    expect(find.textContaining('Pago por Filipe'), findsOneWidget);
    expect(find.textContaining('Igual'), findsOneWidget);
    expect(find.textContaining('3/11/2026'), findsOneWidget);
    expect(find.byKey(const Key('expenses-balance')), findsOneWidget);
    expect(find.textContaining('Deves'), findsOneWidget);
    expect(_textNorm('Deves 22,50 €'), findsOneWidget);
  });

  testWidgets('criar com rateio igual acrescenta a despesa', (tester) async {
    final expenses = FakeExpenseStore();
    await _pump(tester, expenses: expenses);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expenses-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('expenses-title')), 'Gás');
    await tester.enterText(find.byKey(const Key('expenses-amount')), '12,50');
    await tester.tap(find.byKey(const Key('expenses-create-submit')));
    await tester.pumpAndSettle();
    expect(expenses.calls, contains('create:Gás:1250:equal'));
    expect(find.text('Gás'), findsOneWidget);
    expect(_textNorm('12,50 €'), findsOneWidget);
    expect(find.byKey(const Key('expenses-empty')), findsNothing);
  });

  testWidgets('rateio exacto rejeita partes que não somam o total', (
    tester,
  ) async {
    await _pump(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expenses-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('expenses-title')), 'Gás');
    await tester.enterText(find.byKey(const Key('expenses-amount')), '10,00');
    await tester.tap(find.byKey(const Key('expenses-split')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Valores exactos').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('expenses-exact-u1')));
    await tester.enterText(find.byKey(const Key('expenses-exact-u1')), '6,00');
    await tester.ensureVisible(find.byKey(const Key('expenses-exact-u2')));
    await tester.enterText(find.byKey(const Key('expenses-exact-u2')), '3,00');
    await tester.ensureVisible(find.byKey(const Key('expenses-create-submit')));
    await tester.tap(find.byKey(const Key('expenses-create-submit')));
    await tester.pumpAndSettle();
    expect(find.text('As partes têm de somar o total.'), findsOneWidget);
    expect(find.text('Gás'), findsOneWidget); // still in the dialog
  });
}
