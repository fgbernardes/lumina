import 'package:flutter_test/flutter_test.dart';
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
}
