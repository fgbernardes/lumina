import 'enums.dart';

/// Convite para um espaço, linha de `space_invites` (migração 0001).
class SpaceInvite {
  const SpaceInvite({
    required this.id,
    required this.spaceId,
    required this.token,
    required this.role,
    required this.invitedBy,
    required this.expiresAt,
    this.email,
    this.acceptedAt,
  });

  final String id;
  final String spaceId;
  final String token;
  final SpaceRole role;

  /// Nulo se quem convidou apagou a conta (0020).
  final String? invitedBy;
  final DateTime expiresAt;
  final String? email;
  final DateTime? acceptedAt;

  bool get isPending => acceptedAt == null;
}
