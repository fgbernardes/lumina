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
    if (amountCents != null) 'amount': amountCents,
  };
}
