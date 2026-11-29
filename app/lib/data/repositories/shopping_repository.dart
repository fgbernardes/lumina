import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/enums.dart';
import '../../domain/models/shopping_item.dart';

/// Lista de compras do espaço: tabela `shopping_items` (0003), sob RLS.
abstract class ShoppingRepository {
  Future<List<ShoppingItem>> listForSpace(String spaceId);
  Future<ShoppingItem> create({required String spaceId, required String name});
  Future<void> markBought(String itemId);
}

class SupabaseShoppingRepository implements ShoppingRepository {
  SupabaseShoppingRepository(this._client);
  final SupabaseClient _client;

  static const _columns =
      'id, space_id, name, quantity, unit, status, created_at, bought_at';

  @override
  Future<List<ShoppingItem>> listForSpace(String spaceId) async {
    final rows = await _client
        .from('shopping_items')
        .select(_columns)
        .eq('space_id', spaceId);
    return sortShopping([for (final row in rows) shoppingItemFromRow(row)]);
  }

  @override
  Future<ShoppingItem> create({
    required String spaceId,
    required String name,
  }) async {
    final row = await _client
        .from('shopping_items')
        .insert(
          createShoppingPayload(
            spaceId: spaceId,
            name: name,
            addedBy: _client.auth.currentUser?.id,
          ),
        )
        .select(_columns)
        .single();
    return shoppingItemFromRow(row);
  }

  @override
  Future<void> markBought(String itemId) => _client
      .from('shopping_items')
      .update(markBoughtPayload())
      .eq('id', itemId);
}

/// Nome aceite pela check da tabela (1 a 80 depois do trim).
bool isShoppingNameValid(String raw) {
  final n = raw.trim().length;
  return n >= 1 && n <= 80;
}

double shoppingQuantity(Object? raw) {
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.parse(raw);
  return 1;
}

ShoppingItem shoppingItemFromRow(Map<String, dynamic> row) => ShoppingItem(
  id: row['id'] as String,
  spaceId: row['space_id'] as String,
  name: row['name'] as String,
  quantity: shoppingQuantity(row['quantity']),
  unit: row['unit'] as String?,
  status: fromDbEnum(ShoppingStatus.values, row['status'] as String),
  createdAt: DateTime.parse(row['created_at'] as String),
  boughtAt: row['bought_at'] == null
      ? null
      : DateTime.parse(row['bought_at'] as String),
);

/// Por comprar (`created_at` asc), compradas (`bought_at` desc) e
/// canceladas no fim (`created_at` desc).
List<ShoppingItem> sortShopping(List<ShoppingItem> items) {
  final sorted = [...items];
  sorted.sort((a, b) {
    final rank = _rank(a.status).compareTo(_rank(b.status));
    if (rank != 0) return rank;
    if (a.status == ShoppingStatus.bought) {
      final ad = a.boughtAt ?? a.createdAt;
      final bd = b.boughtAt ?? b.createdAt;
      return bd.compareTo(ad);
    }
    if (a.status == ShoppingStatus.cancelled) {
      return b.createdAt.compareTo(a.createdAt);
    }
    return a.createdAt.compareTo(b.createdAt);
  });
  return sorted;
}

int _rank(ShoppingStatus status) => switch (status) {
  ShoppingStatus.needed => 0,
  ShoppingStatus.bought => 1,
  ShoppingStatus.cancelled => 2,
};

/// Insert directo. Não manda `status` nem `quantity` (defaults da tabela).
Map<String, dynamic> createShoppingPayload({
  required String spaceId,
  required String name,
  String? addedBy,
}) {
  final payload = <String, dynamic>{'space_id': spaceId, 'name': name.trim()};
  if (addedBy != null) payload['added_by'] = addedBy;
  return payload;
}

Map<String, dynamic> markBoughtPayload() => {'status': 'bought'};

/// Subtítulo da quantidade. Vazio quando é 1 e não há unidade.
String shoppingQuantityLabel(ShoppingItem item) {
  final whole = item.quantity == item.quantity.roundToDouble();
  final qty = whole ? item.quantity.toInt().toString() : '${item.quantity}';
  final unit = item.unit;
  if (unit == null || unit.isEmpty) return qty == '1' ? '' : qty;
  return '$qty $unit';
}
