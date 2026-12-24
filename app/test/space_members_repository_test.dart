import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/space_members_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space_member.dart';

import 'fakes.dart';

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

  test('R-56: transferOwnershipParams usa p_space e p_new_owner', () {
    expect(transferOwnershipParams(spaceId: 's1', newOwnerUserId: 'u2'), {
      'p_space': 's1',
      'p_new_owner': 'u2',
    });
  });

  test(
    'R-56: FakeSpaceMembers passa a posse e mantém o antigo admin',
    () async {
      final repo = FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Filipe',
          relationship: 'owner',
        ),
        const SpaceMember(
          userId: 'u2',
          role: SpaceRole.member,
          displayName: 'Ana',
        ),
      ]);
      await repo.transferOwnership(spaceId: 's1', newOwnerUserId: 'u2');
      expect(repo.transferCalls.single.spaceId, 's1');
      expect(repo.transferCalls.single.newOwnerUserId, 'u2');
      final list = await repo.listForSpace('s1');
      final ana = list.singleWhere((m) => m.userId == 'u2');
      final filipe = list.singleWhere((m) => m.userId == 'u1');
      expect(ana.isOwner, isTrue);
      expect(ana.role, SpaceRole.admin);
      expect(filipe.isOwner, isFalse);
      expect(filipe.role, SpaceRole.admin);
      expect(list.where((m) => m.isOwner).length, 1);
    },
  );

  test('R-56: FakeSpaceMembers propaga erro da passagem de posse', () async {
    final repo = FakeSpaceMembers()..transferError = StateError('falhou');
    await expectLater(
      repo.transferOwnership(spaceId: 's1', newOwnerUserId: 'u2'),
      throwsStateError,
    );
  });
}
