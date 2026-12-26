import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:lumina/domain/models/space_member.dart';

import 'fakes.dart';

/// GD-08: uma operação falsa só pode mudar o que a verdadeira muda.
void main() {
  test('comprar mantém quem adicionou o artigo', () async {
    final repo = FakeShopping([
      ShoppingItem(
        id: 'i1',
        spaceId: 's1',
        name: 'Leite',
        status: ShoppingStatus.needed,
        createdAt: DateTime.utc(2026, 12, 1),
        quantity: 2,
        unit: 'L',
        sourceTaskId: 't1',
        sourceTaskTitle: 'Pequeno-almoço',
        addedBy: 'u2',
      ),
    ]);
    await repo.markBought('i1');
    final item = repo.items.single;
    expect(item.status, ShoppingStatus.bought);
    expect(item.boughtAt, isNotNull);
    expect(item.addedBy, 'u2');
    expect((item.quantity, item.unit), (2, 'L'));
    expect((item.sourceTaskId, item.sourceTaskTitle), ('t1', 'Pequeno-almoço'));
  });

  test('mudar a visibilidade mantém a relação e o ranking', () async {
    final repo = FakeSpaceMembers([
      const SpaceMember(
        userId: 'u2',
        role: SpaceRole.admin,
        displayName: 'Ana',
        relationship: 'owner',
        showInRanking: true,
      ),
    ]);
    await repo.setVisibility('s1', 'u2', canSeeExpenses: false);
    final member = repo.members.single;
    expect(member.canSeeExpenses, isFalse);
    expect(member.isOwner, isTrue);
    expect(member.showInRanking, isTrue);
  });
}
