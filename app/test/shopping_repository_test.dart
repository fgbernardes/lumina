import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/shopping_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/shopping_item.dart';

ShoppingItem _item(
  String id,
  ShoppingStatus status,
  DateTime created, {
  DateTime? bought,
  String name = 't',
}) => ShoppingItem(
  id: id,
  spaceId: 's',
  name: name,
  status: status,
  createdAt: created,
  boughtAt: bought,
);

void main() {
  test('shoppingFromRow mapeia estado, quantidade e datas', () {
    final item = shoppingFromRow({
      'id': 'i1',
      'space_id': 's1',
      'name': 'Detergente',
      'quantity': '2.50',
      'unit': 'L',
      'status': 'needed',
      'source_task_id': 't9',
      'bought_at': null,
      'created_at': '2026-11-01T10:00:00Z',
    });
    expect(item.spaceId, 's1');
    expect(item.name, 'Detergente');
    expect(item.quantity, 2.5);
    expect(item.unit, 'L');
    expect(item.status, ShoppingStatus.needed);
    expect(item.sourceTaskId, 't9');
    expect(item.sourceTaskTitle, isNull);
    expect(item.createdAt, DateTime.utc(2026, 11, 1, 10));
    expect(item.boughtAt, isNull);

    final bought = shoppingFromRow({
      'id': 'i2',
      'space_id': 's1',
      'name': 'Esponjas',
      'quantity': 1,
      'unit': null,
      'status': 'bought',
      'source_task_id': null,
      'created_at': '2026-11-01T09:00:00Z',
      'bought_at': '2026-11-02T18:30:00Z',
    });
    expect(bought.status, ShoppingStatus.bought);
    expect(bought.quantity, 1);
    expect(bought.boughtAt, DateTime.utc(2026, 11, 2, 18, 30));
  });

  test('sortShopping: por comprar, comprados, cancelados no fim', () {
    final older = DateTime.utc(2026, 11, 1);
    final newer = DateTime.utc(2026, 11, 3);
    final sorted = sortShopping([
      _item('c2', ShoppingStatus.cancelled, older),
      _item('c1', ShoppingStatus.cancelled, newer),
      _item('b2', ShoppingStatus.bought, older, bought: newer),
      _item('b1', ShoppingStatus.bought, newer, bought: older),
      _item('n2', ShoppingStatus.needed, newer),
      _item('n1', ShoppingStatus.needed, older),
    ]);
    expect(sorted.map((i) => i.id), ['n1', 'n2', 'b2', 'b1', 'c1', 'c2']);
  });

  test('createShoppingPayload faz trim e não manda status', () {
    expect(isShoppingNameValid('  '), isFalse);
    expect(isShoppingNameValid('a'), isTrue);
    expect(isShoppingNameValid('x' * 80), isTrue);
    expect(isShoppingNameValid('x' * 81), isFalse);
    expect(createShoppingPayload(spaceId: 's', name: '  Leite  '), {
      'space_id': 's',
      'name': 'Leite',
    });
    expect(createShoppingPayload(spaceId: 's', name: 'Leite', addedBy: 'u1'), {
      'space_id': 's',
      'name': 'Leite',
      'added_by': 'u1',
    });
    expect(markBoughtPayload(), {'status': 'bought'});
  });

  test('shoppingFromRow lê o título da tarefa embutido', () {
    final item = shoppingFromRow({
      'id': 'i3',
      'space_id': 's1',
      'name': 'Esponja',
      'quantity': 1,
      'unit': null,
      'status': 'needed',
      'source_task_id': 't9',
      'tasks': {'title': 'Lavar a loiça'},
      'bought_at': null,
      'created_at': '2026-11-01T10:00:00Z',
    });
    expect(item.sourceTaskTitle, 'Lavar a loiça');
    expect(taskTitleFromEmbed({'title': 'X'}), 'X');
    expect(
      taskTitleFromEmbed([
        {'title': 'Y'},
      ]),
      'Y',
    );
    expect(taskTitleFromEmbed(null), isNull);
  });

  test('R-10: parseShoppingQuantity, shoppingQuantityLabel (decisão 22) e payloads respeitam 0024', () {
    expect(parseShoppingQuantity('1'), 1);
    expect(parseShoppingQuantity('999'), 999);
    expect(parseShoppingQuantity('2,5'), 2.5);
    expect(parseShoppingQuantity('0'), isNull);
    expect(parseShoppingQuantity('-1'), isNull);
    expect(parseShoppingQuantity('1000'), isNull);
    expect(parseShoppingQuantity('abc'), isNull);

    expect(shoppingQuantityLabel(1, null), isNull);
    expect(shoppingQuantityLabel(1, ''), isNull);
    expect(shoppingQuantityLabel(2, null), '2');
    expect(shoppingQuantityLabel(1, 'L'), '1 L');
    expect(shoppingQuantityLabel(1.5, 'kg'), '1,5 kg');

    final qtyPayload = updateShoppingQuantityPayload(3);
    expect(qtyPayload, {'quantity': 3});
    expect(qtyPayload.containsKey('added_by'), isFalse);
    expect(qtyPayload.containsKey('space_id'), isFalse);
    expect(qtyPayload.containsKey('source_task_id'), isFalse);

    final cancelPayload = cancelShoppingPayload();
    expect(cancelPayload, {'status': 'cancelled'});
    expect(cancelPayload.containsKey('added_by'), isFalse);
  });
}
