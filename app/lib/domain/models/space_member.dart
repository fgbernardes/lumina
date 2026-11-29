import 'enums.dart';

/// Membro de um espaço, para escolher quem pagou e os participantes.
class SpaceMember {
  const SpaceMember({
    required this.userId,
    required this.role,
    required this.displayName,
  });

  final String userId;
  final SpaceRole role;
  final String displayName;
}
