import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/dynamic_decor_catalog.dart';
import 'providers.dart';

typedef Catalog = Map<String, DynamicPiece>;

abstract interface class DynamicDecorCatalogRepository {
  Future<Catalog> catalog();
}

final dynamicCatalogProvider = FutureProvider.autoDispose<Catalog>((ref) async {
  final repository = ref.watch(zoneDecorationRepositoryProvider);
  if (repository case DynamicDecorCatalogRepository source) {
    return source.catalog();
  }
  return const {};
});

Future<Catalog> loadCatalog(Future<PostgrestList> Function(String) read) async {
  const columns = 'key,width,height,category,is_premium,is_reward,sort_order';
  try {
    PostgrestList rows;
    try {
      rows = await read('$columns,name_pt');
    } on PostgrestException catch (e) {
      if (e.code != '42703' && e.code != 'PGRST204') rethrow;
      rows = await read(columns);
    }
    return {
      for (final piece in rows.map(DynamicPiece.parse).nonNulls)
        piece.key: piece,
    };
  } on Exception {
    // O catálogo local também funciona sem tabela ou sem ligação.
    return const {};
  }
}
