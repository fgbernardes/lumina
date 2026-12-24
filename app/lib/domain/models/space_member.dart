import 'enums.dart';

/// Membro de um espaço, para o rateio, o ecrã de membros e a visibilidade.
class SpaceMember {
  const SpaceMember({
    required this.userId,
    required this.role,
    required this.displayName,
    this.relationship = 'resident',
    this.showInRanking = false,
    this.canSeeExpenses = true,
    this.canSeeOthersTasks = true,
  });

  final String userId;
  final SpaceRole role;
  final String displayName;
  final String relationship;
  final bool showInRanking;
  final bool canSeeExpenses;
  final bool canSeeOthersTasks;

  bool get isOwner => relationship == 'owner';
}
