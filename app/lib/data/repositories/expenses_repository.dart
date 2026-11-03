import '../../domain/models/enums.dart';
import '../../domain/models/expense.dart';
import '../supabase_client.dart';

class ExpensesRepository {
  ExpensesRepository(this._rpc);
  final RpcClient _rpc;

  /// Valores sempre em cêntimos.
  Future<String> createExpense({
    required String spaceId,
    required String title,
    required int amountCents,
    required String paidBy,
    required SplitMethod split,
    required List<ExpenseParticipant> participants,
    DateTime? spentAt,
    String? shoppingItemId,
    String? taskId,
  }) async => await _rpc.rpc(
    'create_expense',
    params: {
      'p_space': spaceId,
      'p_title': title,
      'p_amount': amountCents,
      'p_paid_by': paidBy,
      'p_split': toDbEnum(split),
      'p_participants': participants.map((p) => p.toJson()).toList(),
      if (spentAt != null)
        'p_spent_at': spentAt.toIso8601String().substring(0, 10),
      'p_shopping_item': shoppingItemId,
      'p_task': taskId,
    },
  ) as String;

  Future<int> myBalance(String spaceId) async =>
      ((await _rpc.rpc('my_balance', params: {'p_space': spaceId})) as num)
          .toInt();
}
