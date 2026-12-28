import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/i18n/formatters.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/shopping_suggestion.dart';

/// Compras sugeridas (0052). Nada entra sozinho na lista.
abstract class ShoppingSuggestionsRepository {
  Future<List<ShoppingSuggestion>> forSpace(String spaceId);

  /// «Não sugerir mais», para o espaço todo.
  Future<void> mute(String spaceId, String name);

  /// Volta a sugerir.
  Future<void> unmute(String spaceId, String name);
}

class SupabaseShoppingSuggestionsRepository
    implements ShoppingSuggestionsRepository {
  SupabaseShoppingSuggestionsRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<ShoppingSuggestion>> forSpace(String spaceId) async {
    final rows = await _client.rpc(
      'suggest_shopping',
      params: {'p_space': spaceId},
    );
    return [
      for (final row in rows as List)
        suggestionFromRow(row as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> mute(String spaceId, String name) async {
    try {
      await _client.from('shopping_mutes').insert({
        'space_id': spaceId,
        'name': name,
      });
    } on PostgrestException catch (e) {
      // Outra pessoa já o tinha pedido: o resultado é o mesmo.
      if (e.code != '23505') rethrow;
    }
  }

  @override
  Future<void> unmute(String spaceId, String name) => _client
      .from('shopping_mutes')
      .delete()
      .eq('space_id', spaceId)
      .eq('name', name);
}

ShoppingSuggestion suggestionFromRow(Map<String, dynamic> row) =>
    ShoppingSuggestion(
      kind: fromDbEnum(SuggestionKind.values, row['kind'] as String),
      name: row['name'] as String,
      quantity: row['quantity'] as num,
      unit: row['unit'] as String?,
      everyDays: (row['every_days'] as num).toInt(),
      lastBoughtOn: parseIsoDate(row['last_bought_on'] as String),
      shoppingItemId: row['shopping_item_id'] as String?,
    );
