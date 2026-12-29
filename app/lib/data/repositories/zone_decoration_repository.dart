import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/plant.dart';
import '../../domain/models/zone_decoration.dart';
import '../supabase_client.dart';
import 'dynamic_decor_catalog_repository.dart';

/// Decoração das divisões da planta (0039 a 0041).
abstract class ZoneDecorationRepository {
  /// Por id da divisão. Uma divisão sem nada guardado não aparece.
  Future<Map<String, ZoneDecoration>> listForSpace(String spaceId);

  /// Grava a decoração inteira de uma divisão e devolve a versão nova. Falha
  /// com conflito se alguém gravou desde a versão que [decoration] traz.
  Future<String> save(String zoneId, ZoneDecoration decoration);

  /// Rega ou poda uma planta. Qualquer membro do espaço pode. O que ela ganha
  /// com isso decide a base de dados, e vê-se ao ler outra vez.
  Future<void> care(String objectId, PlantAction action);
}

class SupabaseZoneDecorationRepository
    implements ZoneDecorationRepository, DynamicDecorCatalogRepository {
  @override
  Future<Catalog> catalog() => loadCatalog(
    (columns) => _client
        .from('decor_catalog')
        .select(columns)
        .eq('kind', 'object')
        .order('sort_order')
        .order('key'),
  ).timeout(const Duration(seconds: 5), onTimeout: () => const {});

  SupabaseZoneDecorationRepository(this._client, this._rpc);
  final SupabaseClient _client;
  final RpcClient _rpc;

  /// Um só pedido, para o estilo, os objetos e a versão serem do mesmo momento.
  static const _cols =
      'id, '
      'zone_styles(floor_key, wall_color_key, updated_at), '
      'zone_objects(id, catalog_key, x, y, rotation, sort_order, colors, '
      'pebbles, updated_at, zone_plants(size, watered_at))';

  @override
  Future<Map<String, ZoneDecoration>> listForSpace(String spaceId) async {
    final pieces = catalog();
    final rows = await _client
        .from('zones')
        .select(_cols)
        .eq('space_id', spaceId);
    return decorationsFromRows(rows, catalog: await pieces);
  }

  @override
  Future<String> save(String zoneId, ZoneDecoration decoration) async =>
      await _rpc.rpc(
        'save_zone_decoration',
        params: saveDecorationParams(zoneId, decoration),
      ) as String;

  @override
  Future<void> care(String objectId, PlantAction action) => _client
      .from('zone_plants')
      .update({'last_care': action.name})
      .eq('object_id', objectId)
      .select('object_id')
      // Falha se a planta já não existir ou não for deste espaço.
      .single();
}

Map<String, ZoneDecoration> decorationsFromRows(
  List<Map<String, dynamic>> rows, {
  Catalog catalog = const {},
  DateTime? now,
}) => {
  for (final row in rows)
    row['id'] as String: ?_decorationFromRow(
      row,
      catalog,
      now ?? DateTime.now(),
    ),
};

/// O PostgREST devolve um objeto numa ligação de um para um e uma lista nas
/// outras.
List<Map<String, dynamic>> _related(Map<String, dynamic> row, String table) =>
    switch (row[table]) {
      final List<dynamic> list => list.cast<Map<String, dynamic>>(),
      final Map<String, dynamic> one => [one],
      _ => const [],
    };

PlantState? _plantFromRow(Map<String, dynamic>? row, DateTime now) =>
    row == null
    ? null
    : PlantState.at(
        now,
        size: PlantSize.fromKey(row['size'] as String?),
        wateredAt: DateTime.parse(row['watered_at'] as String),
      );

ZoneDecoration? _decorationFromRow(
  Map<String, dynamic> row,
  Catalog catalog,
  DateTime now,
) {
  final style = _related(row, 'zone_styles').firstOrNull;
  final objects = _related(row, 'zone_objects')
    ..sort((a, b) => _int(a['sort_order']).compareTo(_int(b['sort_order'])));
  if (style == null && objects.isEmpty) return null;
  return ZoneDecoration(
    floorKey: style?['floor_key'] as String?,
    wallColorKey: style?['wall_color_key'] as String?,
    objects: [
      for (final o in objects)
        DecorObject(
          id: o['id'] as String,
          metadata: catalog[o['catalog_key']],
          catalogKey: o['catalog_key'] as String,
          x: _int(o['x']),
          y: _int(o['y']),
          rotation: _int(o['rotation']),
          colors: {...?(o['colors'] as Map?)?.cast<String, String>()},
          pebbles: o['pebbles'] == true,
          plant: _plantFromRow(_related(o, 'zone_plants').firstOrNull, now),
        ),
    ],
    version: [
      ?style?['updated_at'] as String?,
      for (final o in objects) o['updated_at'] as String,
    ].reduce((a, b) => _instant(a).compareTo(_instant(b)) >= 0 ? a : b),
  );
}

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

/// Marca de tempo com as seis casas todas, para se comparar como texto: o
/// Postgres tira os zeros do fim. Vem sempre no mesmo fuso.
String _instant(String stamp) {
  final match = RegExp(r'^(.{19})(?:\.(\d+))?').firstMatch(stamp);
  if (match == null) return stamp;
  return '${match[1]}.${(match[2] ?? '').padRight(6, '0')}';
}

Map<String, dynamic> saveDecorationParams(
  String zoneId,
  ZoneDecoration decoration,
) => {
  'p_zone': zoneId,
  'p_floor_key': decoration.floorKey,
  'p_wall_color_key': decoration.wallColorKey,
  'p_objects': [
    for (final (order, o) in decoration.objects.indexed)
      {
        'id': o.id,
        'catalog_key': o.catalogKey,
        'x': o.x,
        'y': o.y,
        'rotation': o.rotation,
        'sort_order': order,
        'colors': o.colors,
        'pebbles': o.pebbles,
      },
  ],
  'p_expected_updated_at': decoration.version,
};

/// Verdade se outra pessoa gravou a divisão entretanto.
bool isDecorationConflict(Object error) =>
    error is PostgrestException && error.code == 'PT409';

/// Verdade se quem grava deixou de ser admin (ou a divisão já não existe).
bool isDecorationForbidden(Object error) =>
    error is PostgrestException && error.code == '42501';

/// Id de um objeto novo (UUID v4). Nasce na app para a gravação ser uma lista
/// completa.
String newDecorObjectId([Random? random]) {
  final source = random ?? Random.secure();
  final bytes = [for (var i = 0; i < 16; i++) source.nextInt(256)];
  bytes[6] = bytes[6] & 0x0f | 0x40;
  bytes[8] = bytes[8] & 0x3f | 0x80;
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
  return [
    hex.sublist(0, 4),
    hex.sublist(4, 6),
    hex.sublist(6, 8),
    hex.sublist(8, 10),
    hex.sublist(10),
  ].map((part) => part.join()).join('-');
}
