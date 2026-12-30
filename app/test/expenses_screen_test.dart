import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:lumina/domain/models/settlement.dart';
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
  FakeDashRpc? rpc,
  String? space = 's1',
}) async {
  final dashRpc =
      rpc ??
      (FakeDashRpc()
        ..responses['space_dashboard'] = {
          'open_tasks': 0,
          'overdue': 0,
          'shopping_needed': 0,
          'by_zone': <dynamic>[],
          'points_total': 0,
          'ranking': <dynamic>[],
          // Como no servidor: o que eu devo é o que a outra pessoa tem a haver.
          'balances': <dynamic>[
            {
              'user_id': 'u1',
              'display_name': 'Filipe',
              'balance_cents': expenses?.balance ?? 0,
            },
            {
              'user_id': 'u2',
              'display_name': 'Ana',
              'balance_cents': -(expenses?.balance ?? 0),
            },
          ],
        });
  await tester.pumpWidget(
    scoped(
      localized(child: const ExpensesScreen()),
      auth: FakeAuth(signedIn: true),
      expenses: expenses ?? FakeExpenseStore(),
      members: members ?? FakeSpaceMembers(_members),
      rpc: dashRpc,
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
    expect(find.byKey(const Key('expenses-settle')), findsOneWidget);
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
    await tester.tap(find.text('Valores exatos').last);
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

  testWidgets('mostra um acerto na lista', (tester) async {
    await _pump(
      tester,
      expenses: FakeExpenseStore(
        settlements: [
          Settlement(
            id: 'st1',
            spaceId: 's1',
            fromUser: 'u2',
            toUser: 'u1',
            amountCents: 1000,
            settledAt: DateTime(2026, 11, 4, 12),
            createdBy: 'u2',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('expenses-settlements')), findsOneWidget);
    expect(find.byKey(const Key('expenses-settlement-st1')), findsOneWidget);
    expect(find.textContaining('Ana pagou'), findsOneWidget);
    expect(find.textContaining('a Filipe'), findsOneWidget);
    expect(find.textContaining('4/11/2026'), findsOneWidget);
  });

  testWidgets('regista acerto e atualiza o saldo', (tester) async {
    final expenses = FakeExpenseStore(items: [_expense()], balance: -2250);
    await _pump(tester, expenses: expenses);
    await tester.pumpAndSettle();
    expect(find.textContaining('Deves'), findsOneWidget);
    await tester.tap(find.byKey(const Key('expenses-settle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expenses-settle-submit')));
    await tester.pumpAndSettle();
    expect(expenses.calls, contains('settle:u1:u2:2250'));
    expect(find.byKey(const Key('expenses-settlement-st1')), findsOneWidget);
    expect(find.textContaining('Filipe pagou'), findsOneWidget);
    expect(find.textContaining('a Ana'), findsOneWidget);
    expect(find.text('Estás em dia.'), findsOneWidget);
  });

  testWidgets('acerto entre a mesma pessoa é rejeitado', (tester) async {
    await _pump(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expenses-settle')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('expenses-settle-amount')),
      '10,00',
    );
    await tester.tap(find.byKey(const Key('expenses-settle-to')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filipe (tu)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expenses-settle-submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('O acerto tem de ser entre duas pessoas diferentes.'),
      findsOneWidget,
    );
  });

  testWidgets('com três membros o acerto não pré-preenche quem nem o valor', (
    tester,
  ) async {
    final three = [
      const SpaceMember(
        userId: 'u1',
        role: SpaceRole.admin,
        displayName: 'Filipe',
      ),
      const SpaceMember(
        userId: 'u2',
        role: SpaceRole.member,
        displayName: 'Ana',
      ),
      const SpaceMember(
        userId: 'u3',
        role: SpaceRole.member,
        displayName: 'Rui',
      ),
    ];
    await _pump(
      tester,
      expenses: FakeExpenseStore(balance: 3000),
      members: FakeSpaceMembers(three),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expenses-settle')));
    await tester.pumpAndSettle();
    final field = tester.widget<TextFormField>(
      find.byKey(const Key('expenses-settle-amount')),
    );
    expect(field.controller?.text, isEmpty);
    final from = tester.widget<DropdownButtonFormField<String>>(
      find.byKey(const Key('expenses-settle-from')),
    );
    final to = tester.widget<DropdownButtonFormField<String>>(
      find.byKey(const Key('expenses-settle-to')),
    );
    expect(from.initialValue, isNull);
    expect(to.initialValue, isNull);
  });

  testWidgets('com dois membros e saldo positivo pré-preenche o valor', (
    tester,
  ) async {
    await _pump(tester, expenses: FakeExpenseStore(balance: 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expenses-settle')));
    await tester.pumpAndSettle();
    final field = tester.widget<TextFormField>(
      find.byKey(const Key('expenses-settle-amount')),
    );
    expect(field.controller?.text, '30,00');
  });

  testWidgets(
    'membro comum não consegue escolher outro destinatário no acerto',
    (tester) async {
      final asMember = [
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.member,
          displayName: 'Filipe',
        ),
        const SpaceMember(
          userId: 'u2',
          role: SpaceRole.admin,
          displayName: 'Ana',
        ),
        const SpaceMember(
          userId: 'u3',
          role: SpaceRole.member,
          displayName: 'Rui',
        ),
      ];
      await _pump(
        tester,
        expenses: FakeExpenseStore(balance: -1500),
        members: FakeSpaceMembers(asMember),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('expenses-settle')));
      await tester.pumpAndSettle();
      final to = tester.widget<DropdownButtonFormField<String>>(
        find.byKey(const Key('expenses-settle-to')),
      );
      expect(to.onChanged, isNull);
      expect(to.initialValue, 'u1');
      final field = tester.widget<TextFormField>(
        find.byKey(const Key('expenses-settle-amount')),
      );
      expect(field.controller?.text, isEmpty);
    },
  );

  testWidgets(
    'R-11 (W2 / decisão 31): apagar despesa (criou E pagou ou admin) e acerto (só admin) atualiza saldo',
    (tester) async {
      final ownExpense = Expense(
        id: 'e1',
        spaceId: 's1',
        title: 'Supermercado',
        amountCents: 2000,
        currency: 'EUR',
        paidBy: 'u1',
        split: SplitMethod.equal,
        spentAt: DateTime(2026, 12, 1),
        createdBy: 'u1',
        createdAt: DateTime(2026, 12, 1),
      );
      final otherPaidExpense = Expense(
        id: 'e2',
        spaceId: 's1',
        title: 'Internet',
        amountCents: 3000,
        currency: 'EUR',
        paidBy: 'u2',
        split: SplitMethod.equal,
        spentAt: DateTime(2026, 12, 1),
        createdBy: 'u1',
        createdAt: DateTime(2026, 12, 1),
      );
      final settlement = Settlement(
        id: 'st1',
        spaceId: 's1',
        fromUser: 'u1',
        toUser: 'u2',
        amountCents: 500,
        settledAt: DateTime(2026, 12, 2),
        createdBy: 'u1',
      );

      // Como membro comum u1: pode apagar e1 (criou E pagou), não pode apagar e2 nem st1!
      final storeMember = FakeExpenseStore(
        items: [ownExpense, otherPaidExpense],
        settlements: [settlement],
        balance: 1000,
      );
      await _pump(
        tester,
        expenses: storeMember,
        members: FakeSpaceMembers([
          const SpaceMember(
            userId: 'u1',
            role: SpaceRole.member,
            displayName: 'Ana',
          ),
          const SpaceMember(
            userId: 'u2',
            role: SpaceRole.admin,
            displayName: 'Bruno',
          ),
        ]),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('expenses-menu-e1')), findsOneWidget);
      expect(find.byKey(const Key('expenses-menu-e2')), findsNothing);
      expect(find.byKey(const Key('settlements-menu-st1')), findsNothing);
      // Apagar só aparece dentro do menu, nunca solto na lista.
      expect(find.byKey(const Key('expenses-delete-e1')), findsNothing);

      await tester.tap(find.byKey(const Key('expenses-menu-e1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('expenses-delete-e1')));
      await tester.pumpAndSettle();
      expect(storeMember.calls, isNot(contains('deleteExpense:e1')));
      await tester.tap(find.byKey(const Key('expenses-delete-confirm')));
      await tester.pumpAndSettle();
      expect(storeMember.calls, contains('deleteExpense:e1'));
      expect(find.text('Supermercado'), findsNothing);
      expect(find.text('Estás em dia.'), findsOneWidget);

      // Como admin u1: pode apagar st1 e saldo atualiza-se
      await tester.pumpWidget(const SizedBox.shrink());
      final storeAdmin = FakeExpenseStore(
        items: const [],
        settlements: [settlement],
        balance: -500,
      );
      await _pump(
        tester,
        expenses: storeAdmin,
        members: FakeSpaceMembers([
          const SpaceMember(
            userId: 'u1',
            role: SpaceRole.admin,
            displayName: 'Ana',
          ),
          const SpaceMember(
            userId: 'u2',
            role: SpaceRole.member,
            displayName: 'Bruno',
          ),
        ]),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settlements-menu-st1')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('settlements-menu-st1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlements-menu-st1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlements-delete-st1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlements-delete-confirm')));
      await tester.pumpAndSettle();
      expect(storeAdmin.calls, contains('deleteSettlement:st1'));
      expect(find.byKey(const Key('expenses-settlement-st1')), findsNothing);
      expect(find.text('Estás em dia.'), findsOneWidget);
    },
  );

  // J1: acertos com ex-membros
  Map<String, dynamic> spaceWithBalances(
    List<Map<String, dynamic>>? balances,
  ) => {
    'zones': <Map<String, dynamic>>[],
    'shopping_needed': 0,
    'points_total': null,
    'ranking': <Map<String, dynamic>>[],
    'balances': balances,
  };

  Future<void> pumpWithRpc(
    WidgetTester tester, {
    required FakeExpenseStore expenses,
    required FakeSpaceMembers members,
    required FakeDashRpc rpc,
  }) async {
    await tester.pumpWidget(
      scoped(
        localized(child: const ExpensesScreen()),
        auth: FakeAuth(signedIn: true),
        expenses: expenses,
        members: members,
        rpc: rpc,
      ),
    );
    final c = ProviderScope.containerOf(
      tester.element(find.byType(ExpensesScreen)),
    );
    await c.read(currentSpaceProvider.notifier).select('s1');
    await tester.pumpAndSettle();
  }

  testWidgets('Quem recebe acerta com um ex-membro com saldo', (tester) async {
    final expenses = FakeExpenseStore(
      items: [_expense(paidBy: 'u3', cents: 3000)],
      balance: 1500,
    );
    final rpc = FakeDashRpc()
      ..responses['space_dashboard'] = spaceWithBalances([
        {'user_id': 'u1', 'display_name': 'Filipe', 'balance_cents': 1500},
        {'user_id': 'u2', 'display_name': 'Ana', 'balance_cents': 0},
        {'user_id': 'u3', 'display_name': 'Rui', 'balance_cents': -1500},
      ]);
    await pumpWithRpc(
      tester,
      expenses: expenses,
      members: FakeSpaceMembers(_members),
      rpc: rpc,
    );
    // A lista mostra o nome do ex-membro, não «Membro».
    expect(find.textContaining('Pago por Rui'), findsOneWidget);

    await tester.tap(find.byKey(const Key('expenses-settle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expenses-settle-from')));
    await tester.pumpAndSettle();
    expect(find.text('Rui').hitTestable(), findsWidgets);
    await tester.tap(find.text('Rui').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expenses-settle-to')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filipe (tu)').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('expenses-settle-amount')),
      '15,00',
    );
    await tester.tap(find.byKey(const Key('expenses-settle-submit')));
    await tester.pumpAndSettle();
    expect(expenses.calls, contains('settle:u3:u1:1500'));
  });

  testWidgets('Sozinho no espaço, ainda acerta com quem saiu', (tester) async {
    final expenses = FakeExpenseStore(
      items: [_expense(paidBy: 'u3', cents: 3000)],
      balance: 1500,
    );
    final rpc = FakeDashRpc()
      ..responses['space_dashboard'] = spaceWithBalances([
        {'user_id': 'u1', 'display_name': 'Filipe', 'balance_cents': 1500},
        {'user_id': 'u3', 'display_name': 'Rui', 'balance_cents': -1500},
      ]);
    await pumpWithRpc(
      tester,
      expenses: expenses,
      members: FakeSpaceMembers([_members.first]),
      rpc: rpc,
    );
    await tester.tap(find.byKey(const Key('expenses-settle')));
    await tester.pumpAndSettle();
    // Duas pessoas (eu e o ex-membro): pré-preenche quem pagou e o valor.
    final from = tester.widget<DropdownButtonFormField<String>>(
      find.byKey(const Key('expenses-settle-from')),
    );
    expect(from.initialValue, 'u3');
    final field = tester.widget<TextFormField>(
      find.byKey(const Key('expenses-settle-amount')),
    );
    expect(field.controller?.text, '15,00');
    await tester.tap(find.byKey(const Key('expenses-settle-submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('O acerto precisa de pelo menos duas pessoas no espaço.'),
      findsNothing,
    );
    expect(expenses.calls, contains('settle:u3:u1:1500'));
  });

  testWidgets('Conta apagada aparece como Membro removido no acerto', (
    tester,
  ) async {
    final expenses = FakeExpenseStore(
      items: [_expense(paidBy: 'u9', cents: 2000)],
      balance: 1000,
    );
    final rpc = FakeDashRpc()
      ..responses['space_dashboard'] = spaceWithBalances([
        {'user_id': 'u1', 'display_name': 'Filipe', 'balance_cents': 1000},
        {
          'user_id': 'u9',
          'display_name': 'Membro removido',
          'balance_cents': -1000,
        },
      ]);
    await pumpWithRpc(
      tester,
      expenses: expenses,
      members: FakeSpaceMembers([_members.first]),
      rpc: rpc,
    );
    expect(find.textContaining('Pago por Membro removido'), findsOneWidget);
    await tester.tap(find.byKey(const Key('expenses-settle')));
    await tester.pumpAndSettle();
    expect(find.text('Membro removido'), findsOneWidget);
    await tester.tap(find.byKey(const Key('expenses-settle-submit')));
    await tester.pumpAndSettle();
    expect(expenses.calls, contains('settle:u9:u1:1000'));
  });

  testWidgets(
    'J1: sem saldos visíveis, o ex-membro das despesas visíveis entra no acerto',
    (tester) async {
      final expenses = FakeExpenseStore(
        items: [_expense(paidBy: 'u3', cents: 3000)],
        balance: 1500,
      );
      final rpc = FakeDashRpc()
        ..responses['space_dashboard'] = spaceWithBalances(null);
      await pumpWithRpc(
        tester,
        expenses: expenses,
        members: FakeSpaceMembers([
          const SpaceMember(
            userId: 'u1',
            role: SpaceRole.member,
            displayName: 'Filipe',
          ),
        ]),
        rpc: rpc,
      );
      await tester.tap(find.byKey(const Key('expenses-settle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('expenses-settle-from')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Membro').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('expenses-settle-to')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Filipe (tu)').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('expenses-settle-amount')),
        '15,00',
      );
      await tester.tap(find.byKey(const Key('expenses-settle-submit')));
      await tester.pumpAndSettle();
      expect(expenses.calls, contains('settle:u3:u1:1500'));
    },
  );

  testWidgets(
    'Sem saldos visíveis, quem pagou encontra o ex-membro que lhe deve',
    (tester) async {
      final expenses = FakeExpenseStore(
        items: [_expense(paidBy: 'u1', cents: 3000)],
        settlementPeople: const [
          SettlementPerson(id: 'u3', displayName: 'Rui'),
          SettlementPerson(id: 'u9', displayName: null),
        ],
        balance: 1500,
      );
      final rpc = FakeDashRpc()
        ..responses['space_dashboard'] = spaceWithBalances(null);
      await pumpWithRpc(
        tester,
        expenses: expenses,
        members: FakeSpaceMembers([
          const SpaceMember(
            userId: 'u1',
            role: SpaceRole.member,
            displayName: 'Filipe',
          ),
        ]),
        rpc: rpc,
      );
      await tester.tap(find.byKey(const Key('expenses-settle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('expenses-settle-from')));
      await tester.pumpAndSettle();
      expect(find.text('Rui').hitTestable(), findsWidgets);
      expect(find.text('Membro removido').hitTestable(), findsWidgets);
      await tester.tap(find.text('Rui').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('expenses-settle-to')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Filipe (tu)').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('expenses-settle-amount')),
        '15,00',
      );
      await tester.tap(find.byKey(const Key('expenses-settle-submit')));
      await tester.pumpAndSettle();
      expect(expenses.calls, contains('settlementPeople:s1'));
      expect(expenses.calls, contains('settle:u3:u1:1500'));
    },
  );

  testWidgets('Sem saldos visíveis, o acerto não vem pré-preenchido', (
    tester,
  ) async {
    final expenses = FakeExpenseStore(
      items: [_expense(paidBy: 'u1', cents: 3000)],
      settlementPeople: const [SettlementPerson(id: 'u3', displayName: 'Rui')],
      balance: 1500,
    );
    final rpc = FakeDashRpc()
      ..responses['space_dashboard'] = spaceWithBalances(null);
    await pumpWithRpc(
      tester,
      expenses: expenses,
      members: FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.member,
          displayName: 'Filipe',
        ),
      ]),
      rpc: rpc,
    );
    await tester.tap(find.byKey(const Key('expenses-settle')));
    await tester.pumpAndSettle();
    final from = tester.widget<DropdownButtonFormField<String>>(
      find.byKey(const Key('expenses-settle-from')),
    );
    final to = tester.widget<DropdownButtonFormField<String>>(
      find.byKey(const Key('expenses-settle-to')),
    );
    final amount = tester.widget<TextFormField>(
      find.byKey(const Key('expenses-settle-amount')),
    );
    expect(from.initialValue, isNull);
    expect(to.initialValue, isNull);
    expect(amount.controller?.text, '');
  });

  group('K1: não sugere a pessoa errada', () {
    const asMember = [
      SpaceMember(userId: 'u1', role: SpaceRole.member, displayName: 'Filipe'),
      SpaceMember(userId: 'u2', role: SpaceRole.admin, displayName: 'Ana'),
    ];

    void expectNoSuggestion(WidgetTester tester, {String? to}) {
      String? chosen(String key) => tester
          .widget<DropdownButtonFormField<String>>(find.byKey(Key(key)))
          .initialValue;
      expect(chosen('expenses-settle-from'), isNull);
      expect(chosen('expenses-settle-to'), to);
      final amount = tester.widget<TextFormField>(
        find.byKey(const Key('expenses-settle-amount')),
      );
      expect(amount.controller?.text, isEmpty);
    }

    testWidgets('um ex-membro com saldo entra na lista e nada é sugerido', (
      tester,
    ) async {
      final rpc = FakeDashRpc()
        ..responses['space_dashboard'] = spaceWithBalances([
          {'user_id': 'u1', 'display_name': 'Filipe', 'balance_cents': 1500},
          {'user_id': 'u3', 'display_name': 'Rui', 'balance_cents': -1500},
        ]);
      await pumpWithRpc(
        tester,
        expenses: FakeExpenseStore(balance: 1500),
        members: FakeSpaceMembers(_members),
        rpc: rpc,
      );
      await tester.tap(find.byKey(const Key('expenses-settle')));
      await tester.pumpAndSettle();
      expectNoSuggestion(tester);
      await tester.tap(find.byKey(const Key('expenses-settle-from')));
      await tester.pumpAndSettle();
      expect(find.text('Rui').hitTestable(), findsWidgets);
    });

    // O painel que ficou guardado ainda não sabe que o Rui deve dinheiro. Só
    // sobra a Ana na lista, mas não é ela que deve.
    for (final (who, members, to) in [
      ('um admin', _members, null),
      ('um membro', asMember, 'u1'),
    ]) {
      testWidgets('com um painel desatualizado, $who não vê sugestão', (
        tester,
      ) async {
        final rpc = FakeDashRpc()
          ..responses['space_dashboard'] = spaceWithBalances([
            {'user_id': 'u1', 'display_name': 'Filipe', 'balance_cents': 0},
            {'user_id': 'u2', 'display_name': 'Ana', 'balance_cents': 0},
          ]);
        await pumpWithRpc(
          tester,
          expenses: FakeExpenseStore(balance: 1500),
          members: FakeSpaceMembers(members),
          rpc: rpc,
        );
        await tester.tap(find.byKey(const Key('expenses-settle')));
        await tester.pumpAndSettle();
        expectNoSuggestion(tester, to: to);
      });
    }

    testWidgets('sem saldos nem lista de quem saiu, avisa e deixa repetir', (
      tester,
    ) async {
      final expenses = FakeExpenseStore(
        balance: 1500,
        settlementPeople: const [
          SettlementPerson(id: 'u3', displayName: 'Rui'),
        ],
      )..settlePeopleError = StateError('falha');
      final rpc = FakeDashRpc()
        ..responses['space_dashboard'] = spaceWithBalances(null);
      await pumpWithRpc(
        tester,
        expenses: expenses,
        members: FakeSpaceMembers(asMember),
        rpc: rpc,
      );
      await tester.tap(find.byKey(const Key('expenses-settle')));
      await tester.pumpAndSettle();
      final warning = find.byKey(const Key('expenses-settle-people-error'));
      expect(warning, findsOneWidget);
      expectNoSuggestion(tester);

      expenses.settlePeopleError = null;
      await tester.tap(
        find.descendant(of: warning, matching: find.byType(TextButton)),
      );
      await tester.pumpAndSettle();
      expect(warning, findsNothing);
      await tester.tap(find.byKey(const Key('expenses-settle-from')));
      await tester.pumpAndSettle();
      expect(find.text('Rui').hitTestable(), findsWidgets);
    });

    testWidgets('sem conseguir ler o meu saldo, ainda dá para registar', (
      tester,
    ) async {
      final expenses = FakeExpenseStore()..balanceError = StateError('falha');
      final rpc = FakeDashRpc()
        ..responses['space_dashboard'] = spaceWithBalances([]);
      await pumpWithRpc(
        tester,
        expenses: expenses,
        members: FakeSpaceMembers(asMember),
        rpc: rpc,
      );
      await tester.tap(find.byKey(const Key('expenses-settle')));
      await tester.pumpAndSettle();
      expectNoSuggestion(tester, to: 'u1');
      await tester.tap(find.byKey(const Key('expenses-settle-from')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ana').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('expenses-settle-amount')),
        '15,00',
      );
      await tester.tap(find.byKey(const Key('expenses-settle-submit')));
      await tester.pumpAndSettle();
      expect(expenses.calls, contains('settle:u2:u1:1500'));
    });
  });

  testWidgets('W10: não pré-preenche saldo antigo enquanto recarrega', (
    tester,
  ) async {
    final expenses = FakeExpenseStore(balance: 3000);
    final rpc = FakeDashRpc()
      ..responses['space_dashboard'] = spaceWithBalances([
        {'user_id': 'u1', 'display_name': 'Filipe', 'balance_cents': 3000},
        {'user_id': 'u2', 'display_name': 'Ana', 'balance_cents': -3000},
      ]);
    await _pump(tester, expenses: expenses, rpc: rpc);
    await tester.pumpAndSettle();
    final gate = Completer<void>();
    expenses.gate = gate;
    expenses.balance = 1200;
    rpc.responses['space_dashboard'] = spaceWithBalances([
      {'user_id': 'u1', 'display_name': 'Filipe', 'balance_cents': 1200},
      {'user_id': 'u2', 'display_name': 'Ana', 'balance_cents': -1200},
    ]);
    final c = ProviderScope.containerOf(
      tester.element(find.byType(ExpensesScreen)),
    );
    c.invalidate(myBalanceProvider('s1'));
    c.invalidate(spaceDashboardProvider('s1'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('expenses-settle')));
    await tester.pump();
    await tester.pump();
    final amount = tester.widget<TextFormField>(
      find.byKey(const Key('expenses-settle-amount')),
    );
    expect(amount.controller?.text, '');
    gate.complete();
    await tester.pumpAndSettle();
    expect(amount.controller?.text, '12,00');
  });

  testWidgets(
    'W12: puxar para atualizar sem rede não deixa exceção por tratar',
    (tester) async {
      final expenses = FakeExpenseStore(items: [_expense()]);
      await _pump(tester, expenses: expenses);
      await tester.pumpAndSettle();
      expenses.listError = Exception('SocketException: sem rede');
      final indicator = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator),
      );
      await indicator.onRefresh();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsOneWidget);
    },
  );
}
