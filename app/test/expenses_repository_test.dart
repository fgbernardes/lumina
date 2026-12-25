import 'package:lumina/domain/models/settlement.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

import 'package:lumina/data/repositories/expenses_repository.dart';
import 'package:lumina/domain/models/enums.dart';

void main() {
  test('isExpenseTitleValid segue a check da tabela', () {
    expect(isExpenseTitleValid(''), isFalse);
    expect(isExpenseTitleValid('   '), isFalse);
    expect(isExpenseTitleValid('Luz'), isTrue);
    expect(isExpenseTitleValid('x' * 120), isTrue);
    expect(isExpenseTitleValid('x' * 121), isFalse);
  });

  test('expenseFromRow lê cêntimos, enum e data local', () {
    final e = expenseFromRow({
      'id': 'e1',
      'space_id': 's1',
      'title': 'Luz',
      'amount_cents': 4500,
      'currency': 'EUR',
      'paid_by': 'u1',
      'split': 'shares',
      'spent_at': '2026-11-03',
      'shopping_item_id': null,
      'task_id': null,
      'created_by': 'u1',
      'created_at': '2026-11-03T10:00:00Z',
    });
    expect(e.title, 'Luz');
    expect(e.amountCents, 4500);
    expect(e.split, SplitMethod.shares);
    expect(e.spentAt, DateTime(2026, 11, 3));
    expect(e.paidBy, 'u1');
  });

  test('sortExpenses põe o dia mais recente primeiro', () {
    final older = expenseFromRow({
      'id': 'e1',
      'space_id': 's1',
      'title': 'A',
      'amount_cents': 100,
      'currency': 'EUR',
      'paid_by': 'u1',
      'split': 'equal',
      'spent_at': '2026-11-01',
      'created_by': 'u1',
      'created_at': '2026-11-10T10:00:00Z',
    });
    final newer = expenseFromRow({
      'id': 'e2',
      'space_id': 's1',
      'title': 'B',
      'amount_cents': 200,
      'currency': 'EUR',
      'paid_by': 'u1',
      'split': 'equal',
      'spent_at': '2026-11-03',
      'created_by': 'u1',
      'created_at': '2026-11-03T10:00:00Z',
    });
    expect(sortExpenses([older, newer]).map((e) => e.id).toList(), [
      'e2',
      'e1',
    ]);
  });

  test('isSettlementPairValid rejeita a mesma pessoa', () {
    expect(isSettlementPairValid('u1', 'u2'), isTrue);
    expect(isSettlementPairValid('u1', 'u1'), isFalse);
    expect(isSettlementPairValid('', 'u2'), isFalse);
  });

  test('createSettlementPayload e settlementFromRow', () {
    expect(
      createSettlementPayload(
        spaceId: 's1',
        fromUser: 'u2',
        toUser: 'u1',
        amountCents: 2250,
        createdBy: 'u2',
      ),
      {
        'space_id': 's1',
        'from_user': 'u2',
        'to_user': 'u1',
        'amount_cents': 2250,
        'created_by': 'u2',
      },
    );
    final s = settlementFromRow({
      'id': 'st1',
      'space_id': 's1',
      'from_user': 'u2',
      'to_user': 'u1',
      'amount_cents': 2250,
      'settled_at': '2026-11-04T12:00:00.000',
      'created_by': 'u2',
    });
    expect(s.fromUser, 'u2');
    expect(s.toUser, 'u1');
    expect(s.amountCents, 2250);
    expect(s.settledAt, DateTime(2026, 11, 4, 12));
  });

  test('R-11 (W2 / decisão 31): canDeleteExpense e canDeleteSettlement', () {
    final ownPaid = Expense(
      id: 'e1',
      spaceId: 's1',
      title: 'Luz',
      amountCents: 1000,
      currency: 'EUR',
      paidBy: 'u1',
      split: SplitMethod.equal,
      spentAt: DateTime(2026, 12, 1),
      createdBy: 'u1',
      createdAt: DateTime(2026, 12, 1),
    );
    final createdNotPaid = Expense(
      id: 'e2',
      spaceId: 's1',
      title: 'Água',
      amountCents: 1000,
      currency: 'EUR',
      paidBy: 'u2',
      split: SplitMethod.equal,
      spentAt: DateTime(2026, 12, 1),
      createdBy: 'u1',
      createdAt: DateTime(2026, 12, 1),
    );
    final paidNotCreated = Expense(
      id: 'e3',
      spaceId: 's1',
      title: 'Gás',
      amountCents: 1000,
      currency: 'EUR',
      paidBy: 'u1',
      split: SplitMethod.equal,
      spentAt: DateTime(2026, 12, 1),
      createdBy: 'u2',
      createdAt: DateTime(2026, 12, 1),
    );
    expect(
      canDeleteExpense(expense: ownPaid, userId: 'u1', isAdmin: false),
      isTrue,
    );
    expect(
      canDeleteExpense(expense: createdNotPaid, userId: 'u1', isAdmin: false),
      isFalse,
    );
    expect(
      canDeleteExpense(expense: paidNotCreated, userId: 'u1', isAdmin: false),
      isFalse,
    );
    expect(
      canDeleteExpense(expense: createdNotPaid, userId: 'u3', isAdmin: true),
      isTrue,
    );

    final settlement = Settlement(
      id: 'st1',
      spaceId: 's1',
      fromUser: 'u1',
      toUser: 'u2',
      amountCents: 500,
      settledAt: DateTime(2026, 12, 1),
      createdBy: 'u1',
    );
    expect(
      canDeleteSettlement(settlement: settlement, isAdmin: false),
      isFalse,
    );
    expect(canDeleteSettlement(settlement: settlement, isAdmin: true), isTrue);
  });

  test(
    'K1: listSettlementPeople chama settlement_people com p_space',
    () async {
      final rpc = FakeDashRpc()
        ..responses['settlement_people'] = [
          {'id': 'u3', 'display_name': 'Rui'},
          {'id': 'u9', 'display_name': null},
        ];
      final repo = ExpensesRepository(rpc);
      final people = await repo.listSettlementPeople('s1');
      expect(rpc.calls, ['settlement_people:s1']);
      expect(people.length, 2);
      expect(people[0].id, 'u3');
      expect(people[0].displayName, 'Rui');
      expect(people[1].id, 'u9');
      expect(people[1].displayName, isNull);
    },
  );
}
