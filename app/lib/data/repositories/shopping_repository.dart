import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/shopping_item.dart';
import 'paged_rows.dart';

/// Lista de compras do espaço: tabela `shopping_items` (0003).
abstract class ShoppingRepository {
  /// Traz todos os que faltam comprar e, dos comprados e dos cancelados, os
  /// [historyLimit] mais recentes de cada.
  Future<List<ShoppingItem>> listForSpace(
    String spaceId, {
    int historyLimit = SupabaseShoppingRepository.defaultListLimit,
  });
  Future<ShoppingItem> create({
    required String spaceId,
    required String name,
    num quantity = 1,
    String? unit,
  });
  Future<void> markBought(String itemId);
  Future<void> updateQuantity(String itemId, {required num quantity});
  Future<void> cancelItem(String itemId);
  Future<void> deleteItem(String itemId);
}

/// Itens que nunca podem faltar na lista.
const pendingShoppingStatuses = ['needed'];

/// Artigo mudou de estado (ou deixou de estar por comprar) enquanto o ecrã
/// estava desatualizado. Não indica falta de permissão.
class ShoppingItemChangedException implements Exception {
  const ShoppingItemChangedException();
}

class SupabaseShoppingRepository implements ShoppingRepository {
  SupabaseShoppingRepository(this._client);
  final SupabaseClient _client;

  /// Tamanho de cada página dos por comprar e medida do histórico (R-44).
  static const int defaultListLimit = 200;

  static const _columns =
      'id, space_id, name, quantity, unit, status, source_task_id, '
      'bought_at, added_by, created_at, tasks!source_task_id(title)';

  @override
  Future<List<ShoppingItem>> listForSpace(
    String spaceId, {
    int historyLimit = defaultListLimit,
  }) async {
    final results = await Future.wait([
      // Por comprar: todos, em páginas, porque o servidor também limita as
      // linhas.
      fetchAllById(defaultListLimit, (afterId) {
        var query = _client
            .from('shopping_items')
            .select(_columns)
            .eq('space_id', spaceId)
            .inFilter('status', pendingShoppingStatuses);
        if (afterId != null) query = query.gt('id', afterId);
        return query.order('id', ascending: true).limit(defaultListLimit);
      }),
      // Comprados: pela data da compra, não pela data em que entraram na
      // lista.
      for (final (status, date) in const [
        ('bought', 'bought_at'),
        ('cancelled', 'created_at'),
      ])
        fetchRecent(
          historyLimit,
          (from, to) => _client
              .from('shopping_items')
              .select(_columns)
              .eq('space_id', spaceId)
              .eq('status', status)
              .order(date, ascending: false)
              .order('id', ascending: true)
              .range(from, to),
        ),
    ]);
    return sortShopping([
      for (final row in mergeRowsById(results)) shoppingFromRow(row),
    ]);
  }

  @override
  Future<ShoppingItem> create({
    required String spaceId,
    required String name,
    num quantity = 1,
    String? unit,
  }) async {
    if (!isShoppingNameValid(name)) {
      return Future.error(ArgumentError('Nome inválido.'));
    }
    if (!_isValidShoppingQuantity(quantity)) {
      return Future.error(ArgumentError('Quantidade inválida.'));
    }
    final payload = createShoppingPayload(
      spaceId: spaceId,
      name: name,
      quantity: quantity,
      unit: unit,
      addedBy: _client.auth.currentUser?.id,
    );
    final unitValue = payload['unit'];
    if (unitValue is String && unitValue.runes.length > 20) {
      return Future.error(ArgumentError('Unidade inválida.'));
    }
    final row = await _client
        .from('shopping_items')
        .insert(payload)
        .select(_columns)
        .single();
    return shoppingFromRow(row);
  }

  @override
  Future<void> markBought(String itemId) async {
    final rows = await _client
        .from('shopping_items')
        .update(markBoughtPayload())
        .eq('id', itemId)
        .eq('status', 'needed')
        .select('id');
    if (rows.isNotEmpty) return;
    await _resolveStaleUpdate(itemId, idempotentStatus: 'bought');
  }

  @override
  Future<void> updateQuantity(String itemId, {required num quantity}) async {
    if (!_isValidShoppingQuantity(quantity)) {
      return Future.error(ArgumentError('Quantidade inválida.'));
    }
    final rows = await _client
        .from('shopping_items')
        .update(updateShoppingQuantityPayload(quantity))
        .eq('id', itemId)
        .eq('status', 'needed')
        .select('id');
    if (rows.isNotEmpty) return;
    await _resolveStaleUpdate(itemId);
  }

  @override
  Future<void> cancelItem(String itemId) async {
    final rows = await _client
        .from('shopping_items')
        .update(cancelShoppingPayload())
        .eq('id', itemId)
        .eq('status', 'needed')
        .select('id');
    if (rows.isNotEmpty) return;
    await _resolveStaleUpdate(itemId, idempotentStatus: 'cancelled');
  }

  @override
  Future<void> deleteItem(String itemId) async {
    final rows = await _client
        .from('shopping_items')
        .delete()
        .eq('id', itemId)
        .select('id');
    ensureRowUpdated(rows);
  }

  /// Quando o update não tocou em nenhuma linha: lê o estado atual uma vez.
  /// Se o artigo já está no estado pretendido (compra ou cancelamento),
  /// considera sucesso. Caso contrário lança [ShoppingItemChangedException].
  /// Se não existir, lança [NoRowUpdatedException].
  Future<void> _resolveStaleUpdate(
    String itemId, {
    String? idempotentStatus,
  }) async {
    final statusRows = await _client
        .from('shopping_items')
        .select('id, status')
        .eq('id', itemId);
    if (statusRows.isEmpty) {
      ensureRowUpdated(statusRows);
    }
    final status = statusRows.first['status'] as String?;
    if (idempotentStatus != null && status == idempotentStatus) return;
    throw const ShoppingItemChangedException();
  }
}

/// Nome aceite pela check da tabela (1 a 80 pontos de código depois do trim).
bool isShoppingNameValid(String raw) {
  final n = raw.trim().runes.length;
  return n >= 1 && n <= 80;
}

num shoppingQuantityFrom(Object? value) {
  if (value == null) {
    throw const FormatException('A quantidade do artigo é inválida.');
  }
  num? parsed;
  if (value is num) {
    parsed = value;
  } else if (value is String) {
    parsed = num.tryParse(value);
  }
  if (parsed == null || !parsed.isFinite || parsed <= 0) {
    throw const FormatException('A quantidade do artigo é inválida.');
  }
  return parsed;
}

ShoppingItem shoppingFromRow(Map<String, dynamic> row) => ShoppingItem(
  id: row['id'] as String,
  spaceId: row['space_id'] as String,
  name: row['name'] as String,
  status: fromDbEnum(ShoppingStatus.values, row['status'] as String),
  createdAt: DateTime.parse(row['created_at'] as String),
  quantity: shoppingQuantityFrom(row['quantity']),
  unit: row['unit'] as String?,
  sourceTaskId: row['source_task_id'] as String?,
  sourceTaskTitle: taskTitleFromEmbed(row['tasks']),
  boughtAt: row['bought_at'] == null
      ? null
      : DateTime.parse(row['bought_at'] as String),
  addedBy: row['added_by'] as String?,
);

/// Por comprar (`needed`, `created_at` asc), comprados (`bought_at` desc,
/// senão `created_at`), e cancelados no fim (`created_at` desc).
/// Em empate de estado e data, desempata por id ascendente.
List<ShoppingItem> sortShopping(List<ShoppingItem> items) {
  final sorted = [...items];
  sorted.sort((a, b) {
    final rank = _rank(a.status).compareTo(_rank(b.status));
    if (rank != 0) return rank;
    int dateCmp;
    if (a.status == ShoppingStatus.bought) {
      final ad = a.boughtAt ?? a.createdAt;
      final bd = b.boughtAt ?? b.createdAt;
      dateCmp = bd.compareTo(ad);
    } else if (a.status == ShoppingStatus.cancelled) {
      dateCmp = b.createdAt.compareTo(a.createdAt);
    } else {
      dateCmp = a.createdAt.compareTo(b.createdAt);
    }
    if (dateCmp != 0) return dateCmp;
    return a.id.compareTo(b.id);
  });
  return sorted;
}

int _rank(ShoppingStatus status) => switch (status) {
  ShoppingStatus.needed => 0,
  ShoppingStatus.bought => 1,
  ShoppingStatus.cancelled => 2,
};

/// Insert directo. Não manda `status` (o default da tabela é `needed`) nem a
/// quantidade de sempre, que é 1. Omite `unit` se for null ou vazio após trim.
Map<String, dynamic> createShoppingPayload({
  required String spaceId,
  required String name,
  String? addedBy,
  num quantity = 1,
  String? unit,
}) {
  final trimmedUnit = unit?.trim();
  return {
    'space_id': spaceId,
    'name': name.trim(),
    if (quantity != 1) 'quantity': quantity,
    if (trimmedUnit != null && trimmedUnit.isNotEmpty) 'unit': trimmedUnit,
    'added_by': ?addedBy,
  };
}

Map<String, dynamic> markBoughtPayload() => {'status': 'bought'};

/// Quantidade entre 1 e 999 (R-10). Aceita inteiro ou decimal com vírgula/ponto.
num? parseShoppingQuantity(String raw) {
  final s = raw.trim().replaceAll(',', '.');
  if (s.isEmpty || !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(s)) return null;
  final n = num.tryParse(s);
  if (n == null || !n.isFinite || n < 1 || n > 999) return null;
  return n == n.roundToDouble() ? n.toInt() : n;
}

/// Subtítulo de quantidade e unidade quando não é 1 sem unidade (decisão 22 /
/// R-10).
String? shoppingQuantityLabel(num quantity, String? unit) {
  final u = unit?.trim() ?? '';
  if (quantity == 1 && u.isEmpty) return null;
  final qStr = quantity == quantity.roundToDouble()
      ? '${quantity.toInt()}'
      : quantity.toString().replaceAll('.', ',');
  return u.isEmpty ? qStr : '$qStr $u';
}

Map<String, dynamic> updateShoppingQuantityPayload(num quantity) => {
  'quantity': quantity,
};

Map<String, dynamic> cancelShoppingPayload() => {'status': 'cancelled'};

/// Título da tarefa embutido no select (`tasks!source_task_id(title)`).
String? taskTitleFromEmbed(Object? value) {
  if (value is Map && value['title'] is String) {
    return value['title'] as String;
  }
  if (value is List && value.isNotEmpty) {
    final first = value.first;
    if (first is Map && first['title'] is String) {
      return first['title'] as String;
    }
  }
  return null;
}

bool _isValidShoppingQuantity(num quantity) {
  if (!quantity.isFinite || quantity < 1 || quantity > 999) return false;
  final scaled = quantity * 100;
  return (scaled - scaled.round()).abs() < 0.000001;
}
