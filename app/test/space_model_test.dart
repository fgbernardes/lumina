import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/my_spaces_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space.dart';

void main() {
  test('SpaceSummary lê a linha embebida de space_members', () {
    final s = SpaceSummary.fromMemberRow({
      'role': 'member',
      'spaces': {'id': 'x', 'name': 'Escritório', 'kind': 'shared_office'},
    });
    expect(s.id, 'x');
    expect(s.kind, SpaceKind.sharedOffice);
    expect(s.role, SpaceRole.member);
  });

  test('createSpaceParams usa os nomes da RPC create_space', () {
    expect(createSpaceParams(name: '  Casa  ', kind: SpaceKind.sharedOffice), {
      'p_name': 'Casa',
      'p_kind': 'shared_office',
    });
  });
}
