/// Acerto entre dois membros, linha de `settlements` (migração 0005).
/// `fromUser` pagou `amountCents` a `toUser`.
class Settlement {
  const Settlement({
    required this.id,
    required this.spaceId,
    required this.fromUser,
    required this.toUser,
    required this.amountCents,
    required this.settledAt,
    required this.createdBy,
  });

  final String id;
  final String spaceId;
  final String fromUser;
  final String toUser;
  final int amountCents;
  final DateTime settledAt;

  /// Nulo se quem registou apagou a conta (0020).
  final String? createdBy;
}

/// Apagar acerto: só admin (W2 / decisão 31 / migração 0024).
bool canDeleteSettlement({
  required Settlement settlement,
  required bool isAdmin,
}) => isAdmin;
