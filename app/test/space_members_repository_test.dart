import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/space_members_repository.dart';
import 'package:lumina/domain/models/enums.dart';

void main() {
  test('spaceMemberFromRow lê as flags de visibilidade', () {
    final m = spaceMemberFromRow({
      'user_id': 'u2',
      'role': 'member',
      'can_see_expenses': false,
      'can_see_others_tasks': true,
    }, displayName: 'Ana');
    expect(m.userId, 'u2');
    expect(m.role, SpaceRole.member);
    expect(m.displayName, 'Ana');
    expect(m.canSeeExpenses, isFalse);
    expect(m.canSeeOthersTasks, isTrue);
  });

  test('flags em falta ou nulas ficam verdadeiras por omissão', () {
    final m = spaceMemberFromRow({
      'user_id': 'u1',
      'role': 'admin',
    }, displayName: 'Filipe');
    expect(m.canSeeExpenses, isTrue);
    expect(m.canSeeOthersTasks, isTrue);
  });

  test('setVisibilityPayload', () {
    expect(
      setVisibilityPayload(canSeeExpenses: false, canSeeOthersTasks: true),
      {'can_see_expenses': false, 'can_see_others_tasks': true},
    );
  });
}
