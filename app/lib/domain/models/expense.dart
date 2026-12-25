import 'enums.dart';

/// Participante de uma despesa, para `create_expense(p_participants)`.
/// `weight` usa-se com split `shares`; `amountCents` com split `exact`.
class ExpenseParticipant {
  const ExpenseParticipant(this.userId, {this.weight, this.amountCents});
  final String userId;
  final num? weight;
  final int? amountCents;

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    if (weight != null) 'weight': weight,
    if (amountCents != null) 'amount_cents': amountCents,
  };
}

/// Despesa do espaço, linha de `expenses` (migração 0005).
class Expense {
  const Expense({
    required this.id,
    required this.spaceId,
    required this.title,
    required this.amountCents,
    required this.currency,
    required this.paidBy,
    required this.split,
    required this.spentAt,
    required this.createdBy,
    required this.createdAt,
    this.shoppingItemId,
    this.taskId,
  });

  final String id;
  final String spaceId;
  final String title;
  final int amountCents;
  final String currency;
  final String paidBy;
  final SplitMethod split;
  final DateTime spentAt;

  /// Nulo se quem criou apagou a conta (0020).
  final String? createdBy;
  final DateTime createdAt;
  final String? shoppingItemId;
  final String? taskId;
}

/// Apagar despesa: só admin ou quem a criou E pagou (W2 / decisão 31 / migração 0024).
bool canDeleteExpense({
  required Expense expense,
  required String? userId,
  required bool isAdmin,
}) {
  if (isAdmin) return true;
  if (userId == null) return false;
  return expense.createdBy == userId && expense.paidBy == userId;
}
