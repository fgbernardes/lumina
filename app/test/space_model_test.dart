import 'dart:math';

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

  test('uuidV4 tem formato v4', () {
    final id = uuidV4(Random(1));
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(id),
      isTrue,
    );
    expect(uuidV4(), isNot(uuidV4()));
  });
}
