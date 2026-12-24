import 'enums.dart';

/// Um espaço visto por quem é membro (linha de space_members + spaces).
class SpaceSummary {
  const SpaceSummary({
    required this.id,
    required this.name,
    required this.kind,
    required this.role,
    this.relationship = 'resident',
  });

  final String id;
  final String name;
  final SpaceKind kind;
  final SpaceRole role;
  final String relationship;

  bool get isOwner => relationship == 'owner';

  /// Lê uma linha de space_members?select=role,relationship,spaces(id,name,kind).
  factory SpaceSummary.fromMemberRow(Map<String, dynamic> row) {
    final s = row['spaces'] as Map<String, dynamic>;
    return SpaceSummary(
      id: s['id'] as String,
      name: s['name'] as String,
      kind: fromDbEnum(SpaceKind.values, s['kind'] as String),
      role: fromDbEnum(SpaceRole.values, row['role'] as String),
      relationship: (row['relationship'] as String?) ?? 'resident',
    );
  }
}
