import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/shopping_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/shopping_item.dart';

ShoppingItem _item(
  String id,
  ShoppingStatus status,
  DateTime created, {
  DateTime? bought,
  String name = 'item',
  double quantity = 1,
  String? unit,
}) => ShoppingItem(
  id: id,
  spaceId: 's',
  name: name,
  quantity: quantity,
  unit: unit,
  status: status,
  createdAt: created,
  boughtAt: bought,
);

void main() {
  test('shoppingItemFromRow mapeia quantidade em texto e datas', () {
    final item = shoppingItemFromRow({
      'id': 'i1',
      'space_id': 's1',
      'name': 'Leite',
      'quantity': '1.50',
      'unit': 'L',
      'status': 'needed',
      'created_at': '2026-11-29T08:00:00Z',
      'bought_at': null,
    });
    expect(item.quantity, 1.5);
    expect(item.unit, 'L');
    expect(item.status, ShoppingStatus.needed);
    expect(item.boughtAt, isNull);
    expect(shoppingQuantityLabel(item), '1.5 L');
    expect(
      shoppingQuantityLabel(
        _item('x', ShoppingStatus.needed, DateTime.utc(2026)),
      ),
      '',
    );
  });

  test('sortShopping: por comprar, compradas, canceladas no fim', () {
    final sorted = sortShopping([
      _item('c', ShoppingStatus.cancelled, DateTime.utc(2026, 11, 3)),
      _item(
        'b',
        ShoppingStatus.bought,
        DateTime.utc(2026, 11, 1),
        bought: DateTime.utc(2026, 11, 4),
      ),
      _item('n', ShoppingStatus.needed, DateTime.utc(2026, 11, 2)),
    ]);
    expect(sorted.map((item) => item.id), ['n', 'b', 'c']);
  });

  test('nome válido entre 1 e 80', () {
    expect(isShoppingNameValid('  '), isFalse);
    expect(isShoppingNameValid('a'), isTrue);
    expect(isShoppingNameValid('x' * 80), isTrue);
    expect(isShoppingNameValid('x' * 81), isFalse);
  });

  test('payload de criar e de comprar', () {
    expect(
      createShoppingPayload(spaceId: 's1', name: '  Pão ', addedBy: 'u1'),
      {'space_id': 's1', 'name': 'Pão', 'added_by': 'u1'},
    );
    expect(markBoughtPayload(), {'status': 'bought'});
  });
}
