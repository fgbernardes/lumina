import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/formatters.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/settlement.dart';
import '../supabase_client.dart';
import 'paged_rows.dart';
import 'request_guard.dart';

/// Lista, cria e lê o saldo das despesas do espaço.
abstract class ExpenseStore {
  Future<List<Expense>> listForSpace(
    String spaceId, {
    int limit = SupabaseExpenseStore.defaultListLimit,
  });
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
  });
  Future<int> myBalance(String spaceId);
  Future<List<Settlement>> listSettlements(
    String spaceId, {
    int limit = SupabaseExpenseStore.defaultListLimit,
  });
  Future<List<SettlementPerson>> listSettlementPeople(String spaceId);
  Future<Settlement> createSettlement({
    required String spaceId,
    required String fromUser,
    required String toUser,
    required int amountCents,
  });
  Future<void> deleteExpense(String expenseId);
  Future<void> deleteSettlement(String settlementId);
}

class SupabaseExpenseStore implements ExpenseStore {
  SupabaseExpenseStore(this._client);
  final SupabaseClient _client;

  /// Quantas linhas traz cada lista se não se pedir outra medida (R-44).
  static const int defaultListLimit = 200;

  static const _columns =
      'id, space_id, title, amount_cents, currency, paid_by, split, '
      'spent_at, shopping_item_id, task_id, created_by, created_at';

  late final ExpensesRepository _rpc = ExpensesRepository(
    SupabaseRpcClient(_client),
    userId: () => _client.auth.currentUser?.id,
  );

  @override
  Future<List<Expense>> listForSpace(
    String spaceId, {
    int limit = defaultListLimit,
  }) async {
    final rows = await fetchRecent(
      limit,
      (from, to) => _client
          .from('expenses')
          .select(_columns)
          .eq('space_id', spaceId)
          .order('spent_at', ascending: false)
          .order('created_at', ascending: false)
          .order('id', ascending: true)
          .range(from, to),
    );
    return sortExpenses([for (final row in rows) expenseFromRow(row)]);
  }

  @override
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
  }) => _rpc.createExpense(
    spaceId: spaceId,
    title: title,
    amountCents: amountCents,
    paidBy: paidBy,
    split: split,
    participants: participants,
    spentAt: spentAt,
    shoppingItemId: shoppingItemId,
    taskId: taskId,
  );

  @override
  Future<int> myBalance(String spaceId) => _rpc.myBalance(spaceId);

  @override
  Future<List<SettlementPerson>> listSettlementPeople(String spaceId) =>
      _rpc.listSettlementPeople(spaceId);

  static const _settlementColumns =
      'id, space_id, from_user, to_user, amount_cents, settled_at, created_by';

  @override
  Future<List<Settlement>> listSettlements(
    String spaceId, {
    int limit = defaultListLimit,
  }) async {
    final rows = await fetchRecent(
      limit,
      (from, to) => _client
          .from('settlements')
          .select(_settlementColumns)
          .eq('space_id', spaceId)
          .order('settled_at', ascending: false)
          .order('id', ascending: true)
          .range(from, to),
    );
    return sortSettlements([for (final row in rows) settlementFromRow(row)]);
  }

  @override
  Future<Settlement> createSettlement({
    required String spaceId,
    required String fromUser,
    required String toUser,
    required int amountCents,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) {
      throw StateError('Sessão inválida');
    }
    final params = {
      'p_space': spaceId,
      'p_from': fromUser,
      'p_to': toUser,
      'p_amount': amountCents,
    };
    return _settlements.run(
      () => _client.auth.currentUser?.id,
      params,
      (id) async => await _client.rpc(
        'create_settlement_once',
        params: {...params, 'p_request_id': id},
      ) as String,
      (id) async {
        final row = await _client
            .from('settlements')
            .select(_settlementColumns)
            .eq('id', id)
            .single();
        return settlementFromRow(row);
      },
      () async {
        final row = await _client
            .from('settlements')
            .insert(
              createSettlementPayload(
                spaceId: spaceId,
                fromUser: fromUser,
                toUser: toUser,
                amountCents: amountCents,
                createdBy: uid,
              ),
            )
            .select(_settlementColumns)
            .single();
        return settlementFromRow(row);
      },
    );
  }

  final _settlements = RequestGuard<Settlement>();

  @override
  Future<void> deleteExpense(String expenseId) async {
    final rows = await _client
        .from('expenses')
        .delete()
        .eq('id', expenseId)
        .select('id');
    ensureRowUpdated(rows);
  }

  @override
  Future<void> deleteSettlement(String settlementId) async {
    final rows = await _client
        .from('settlements')
        .delete()
        .eq('id', settlementId)
        .select('id');
    ensureRowUpdated(rows);
  }
}

class ExpensesRepository {
  ExpensesRepository(this._rpc, {this.userId});
  final String? Function()? userId;
  final _expenses = RequestGuard<String>();

  String? _account() => userId != null
      ? userId!()
      : _rpc is SupabaseRpcClient
      ? Supabase.instance.client.auth.currentUser?.id
      : null;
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
  }) {
    final params = createExpenseParams(
      spaceId: spaceId,
      title: title,
      amountCents: amountCents,
      paidBy: paidBy,
      split: split,
      participants: participants,
      spentAt: spentAt,
      shoppingItemId: shoppingItemId,
      taskId: taskId,
    );
    return _expenses.run(
      _account,
      params,
      (id) async => await _rpc.rpc(
        'create_expense_once',
        params: {...params, 'p_request_id': id},
      ) as String,
      (id) async => id,
      () async => await _rpc.rpc('create_expense', params: params) as String,
    );
  }

  /// `my_balance` devolve nulo a quem já não é membro do espaço.
  Future<int> myBalance(String spaceId) async {
    final cents = await _rpc.rpc('my_balance', params: {'p_space': spaceId});
    if (cents == null) {
      throw const PostgrestException(
        message: 'Não és membro deste espaço',
        code: '42501',
      );
    }
    return (cents as num).toInt();
  }

  /// Pessoas elegíveis para acertar contas no espaço (`settlement_people`, 0037).
  Future<List<SettlementPerson>> listSettlementPeople(String spaceId) async {
    final rows = await _rpc.rpc(
      'settlement_people',
      params: {'p_space': spaceId},
    );
    return settlementPeopleFromRows(rows as List<dynamic>);
  }
}

/// Parâmetros de `create_expense` (testável sem rede).
Map<String, dynamic> createExpenseParams({
  required String spaceId,
  required String title,
  required int amountCents,
  required String paidBy,
  required SplitMethod split,
  required List<ExpenseParticipant> participants,
  DateTime? spentAt,
  String? shoppingItemId,
  String? taskId,
}) => {
  'p_space': spaceId,
  'p_title': title.trim(),
  'p_amount': amountCents,
  'p_paid_by': paidBy,
  'p_split': toDbEnum(split),
  'p_participants': participants.map((p) => p.toJson()).toList(),
  if (spentAt != null) 'p_spent_at': formatIsoDate(spentAt),
  'p_shopping_item': shoppingItemId,
  'p_task': taskId,
};

/// Título aceite pela check da tabela (1 a 120 depois do trim).
bool isExpenseTitleValid(String raw) {
  final n = raw.trim().length;
  return n >= 1 && n <= 120;
}

int expenseAmountFrom(Object? value) {
  if (value is num) return value.toInt();
  return int.parse(value! as String);
}

Expense expenseFromRow(Map<String, dynamic> row) => Expense(
  id: row['id'] as String,
  spaceId: row['space_id'] as String,
  title: row['title'] as String,
  amountCents: expenseAmountFrom(row['amount_cents']),
  currency: row['currency'] as String,
  paidBy: row['paid_by'] as String,
  split: fromDbEnum(SplitMethod.values, row['split'] as String),
  spentAt: parseIsoDate(row['spent_at'] as String),
  createdBy: row['created_by'] as String?,
  createdAt: DateTime.parse(row['created_at'] as String),
  shoppingItemId: row['shopping_item_id'] as String?,
  taskId: row['task_id'] as String?,
);

/// Mais recente primeiro (dia da despesa, depois criação).
List<Expense> sortExpenses(List<Expense> items) {
  items.sort((a, b) {
    final byDay = b.spentAt.compareTo(a.spentAt);
    if (byDay != 0) return byDay;
    return b.createdAt.compareTo(a.createdAt);
  });
  return items;
}

/// Acerto entre duas pessoas diferentes, com valor positivo.
bool isSettlementPairValid(String fromUser, String toUser) =>
    fromUser.isNotEmpty && toUser.isNotEmpty && fromUser != toUser;

Map<String, dynamic> createSettlementPayload({
  required String spaceId,
  required String fromUser,
  required String toUser,
  required int amountCents,
  required String createdBy,
}) => {
  'space_id': spaceId,
  'from_user': fromUser,
  'to_user': toUser,
  'amount_cents': amountCents,
  'created_by': createdBy,
};

Settlement settlementFromRow(Map<String, dynamic> row) => Settlement(
  id: row['id'] as String,
  spaceId: row['space_id'] as String,
  fromUser: row['from_user'] as String,
  toUser: row['to_user'] as String,
  amountCents: expenseAmountFrom(row['amount_cents']),
  settledAt: DateTime.parse(row['settled_at'] as String).toLocal(),
  createdBy: row['created_by'] as String?,
);

List<Settlement> sortSettlements(List<Settlement> items) {
  items.sort((a, b) => b.settledAt.compareTo(a.settledAt));
  return items;
}

List<SettlementPerson> settlementPeopleFromRows(List<dynamic> rows) => [
  for (final raw in rows)
    settlementPersonFromRow((raw as Map).cast<String, dynamic>()),
];

SettlementPerson settlementPersonFromRow(Map<String, dynamic> row) =>
    SettlementPerson(
      id: (row['id'] ?? row['user_id']) as String,
      displayName: row['display_name'] as String?,
    );
