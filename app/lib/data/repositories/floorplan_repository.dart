import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/floorplan.dart';
import '../supabase_client.dart';

/// Planta e zonas do espaço, mais os modelos globais.
abstract class FloorplanRepository {
  Future<Floorplan?> getForSpace(String spaceId);
  Future<List<Zone>> listZones(String spaceId);
  Future<List<FloorplanTemplate>> listTemplates();
  Future<String> applyTemplate(String spaceId, String templateId);
  Future<Floorplan> createEmpty(String spaceId);
  Future<Zone> createZone({
    required String floorplanId,
    required String spaceId,
    required String name,
    required ZoneKind kind,
    required int x,
    required int y,
    required int width,
    required int height,
    int sortOrder = 0,
  });
  Future<Zone> updateZone(Zone zone);
  Future<void> deleteZone(String id);
}

class SupabaseFloorplanRepository implements FloorplanRepository {
  SupabaseFloorplanRepository(this._client, this._rpc);
  final SupabaseClient _client;
  final RpcClient _rpc;

  static const _planCols = 'id, space_id, template_id, grid_cols, grid_rows';
  static const _zoneCols =
      'id, floorplan_id, space_id, name, kind, x, y, width, height, color, responsible_user_id, sort_order';

  @override
  Future<Floorplan?> getForSpace(String spaceId) async {
    final row = await _client
        .from('floorplans')
        .select(_planCols)
        .eq('space_id', spaceId)
        .maybeSingle();
    if (row == null) return null;
    return floorplanFromRow(Map<String, dynamic>.from(row));
  }

  @override
  Future<List<Zone>> listZones(String spaceId) async {
    final rows = await _client
        .from('zones')
        .select(_zoneCols)
        .eq('space_id', spaceId)
        .order('sort_order')
        .order('y')
        .order('x');
    return sortZones([
      for (final row in rows) zoneFromRow(Map<String, dynamic>.from(row)),
    ]);
  }

  @override
  Future<List<FloorplanTemplate>> listTemplates() async {
    final rows = await _client
        .from('floorplan_templates')
        .select('id, space_id, name_key, space_kind')
        .order('name_key');
    return [
      for (final row in rows) templateFromRow(Map<String, dynamic>.from(row)),
    ];
  }

  @override
  Future<String> applyTemplate(String spaceId, String templateId) async =>
      await _rpc.rpc(
        'apply_floorplan_template',
        params: {'p_space': spaceId, 'p_template': templateId},
      ) as String;

  @override
  Future<Floorplan> createEmpty(String spaceId) async {
    final row = await _client
        .from('floorplans')
        .insert(createEmptyFloorplanPayload(spaceId))
        .select(_planCols)
        .single();
    return floorplanFromRow(Map<String, dynamic>.from(row));
  }

  @override
  Future<Zone> createZone({
    required String floorplanId,
    required String spaceId,
    required String name,
    required ZoneKind kind,
    required int x,
    required int y,
    required int width,
    required int height,
    int sortOrder = 0,
  }) async {
    final row = await _client
        .from('zones')
        .insert(
          createZonePayload(
            floorplanId: floorplanId,
            spaceId: spaceId,
            name: name,
            kind: kind,
            x: x,
            y: y,
            width: width,
            height: height,
            sortOrder: sortOrder,
          ),
        )
        .select(_zoneCols)
        .single();
    return zoneFromRow(Map<String, dynamic>.from(row));
  }

  @override
  Future<Zone> updateZone(Zone zone) async {
    final row = await _client
        .from('zones')
        .update(updateZonePayload(zone))
        .eq('id', zone.id)
        .select(_zoneCols)
        .single();
    return zoneFromRow(Map<String, dynamic>.from(row));
  }

  @override
  Future<void> deleteZone(String id) async {
    final rows = await _client.from('zones').delete().eq('id', id).select('id');
    ensureRowUpdated(rows);
  }
}

Floorplan floorplanFromRow(Map<String, dynamic> row) => Floorplan(
  id: row['id'] as String,
  spaceId: row['space_id'] as String,
  templateId: row['template_id'] as String?,
  gridCols: (row['grid_cols'] as num?)?.toInt() ?? 12,
  gridRows: (row['grid_rows'] as num?)?.toInt() ?? 12,
);

Zone zoneFromRow(Map<String, dynamic> row) => Zone(
  id: row['id'] as String,
  floorplanId: row['floorplan_id'] as String,
  spaceId: row['space_id'] as String,
  name: row['name'] as String,
  kind: fromDbEnum(ZoneKind.values, row['kind'] as String),
  x: (row['x'] as num).toInt(),
  y: (row['y'] as num).toInt(),
  width: (row['width'] as num).toInt(),
  height: (row['height'] as num).toInt(),
  color: row['color'] as String?,
  responsibleUserId: row['responsible_user_id'] as String?,
  sortOrder: (row['sort_order'] as num?)?.toInt() ?? 0,
);

FloorplanTemplate templateFromRow(Map<String, dynamic> row) =>
    FloorplanTemplate(
      id: row['id'] as String,
      nameKey: row['name_key'] as String,
      spaceKind: fromDbEnum(SpaceKind.values, row['space_kind'] as String),
      spaceId: row['space_id'] as String?,
    );

Map<String, dynamic> createEmptyFloorplanPayload(String spaceId) => {
  'space_id': spaceId,
};

Map<String, dynamic> createZonePayload({
  required String floorplanId,
  required String spaceId,
  required String name,
  required ZoneKind kind,
  required int x,
  required int y,
  required int width,
  required int height,
  int sortOrder = 0,
}) => {
  'floorplan_id': floorplanId,
  'space_id': spaceId,
  'name': name.trim(),
  'kind': toDbEnum(kind),
  'x': x,
  'y': y,
  'width': width,
  'height': height,
  'sort_order': sortOrder,
};

Map<String, dynamic> updateZonePayload(Zone zone) => {
  'name': zone.name.trim(),
  'kind': toDbEnum(zone.kind),
  'x': zone.x,
  'y': zone.y,
  'width': zone.width,
  'height': zone.height,
};

bool isZoneNameValid(String raw) {
  final n = raw.trim().length;
  return n >= 1 && n <= 60;
}

bool zoneFitsGrid(Zone zone, int cols, int rows) =>
    zone.x >= 0 &&
    zone.y >= 0 &&
    zone.width > 0 &&
    zone.height > 0 &&
    zone.x + zone.width <= cols &&
    zone.y + zone.height <= rows;

bool zonesOverlap(Zone a, Zone b) =>
    a.x < b.x + b.width &&
    a.x + a.width > b.x &&
    a.y < b.y + b.height &&
    a.y + a.height > b.y;

/// Devolve a primeira célula livre para uma zona de [width]×[height],
/// ou null se a grelha não tiver espaço.
({int x, int y})? suggestZonePlacement({
  required List<Zone> existing,
  required int cols,
  required int rows,
  int width = 3,
  int height = 3,
}) {
  for (var y = 0; y <= rows - height; y++) {
    for (var x = 0; x <= cols - width; x++) {
      const probe = Zone(
        id: '_probe',
        floorplanId: '',
        spaceId: '',
        name: '',
        kind: ZoneKind.other,
        x: 0,
        y: 0,
        width: 1,
        height: 1,
      );
      final candidate = Zone(
        id: probe.id,
        floorplanId: probe.floorplanId,
        spaceId: probe.spaceId,
        name: probe.name,
        kind: probe.kind,
        x: x,
        y: y,
        width: width,
        height: height,
      );
      final hits = existing.any((z) => zonesOverlap(candidate, z));
      if (!hits) return (x: x, y: y);
    }
  }
  return null;
}

/// Erro de colocação, ou null se estiver válida.
enum ZonePlacementIssue { name, bounds, overlap }

ZonePlacementIssue? zonePlacementIssue({
  required String name,
  required Zone zone,
  required int cols,
  required int rows,
  required List<Zone> others,
}) {
  if (!isZoneNameValid(name)) return ZonePlacementIssue.name;
  if (!zoneFitsGrid(zone, cols, rows)) return ZonePlacementIssue.bounds;
  if (others.any((o) => o.id != zone.id && zonesOverlap(zone, o))) {
    return ZonePlacementIssue.overlap;
  }
  return null;
}

List<Zone> sortZones(List<Zone> items) {
  items.sort((a, b) {
    final s = a.sortOrder.compareTo(b.sortOrder);
    if (s != 0) return s;
    final y = a.y.compareTo(b.y);
    if (y != 0) return y;
    return a.x.compareTo(b.x);
  });
  return items;
}

List<FloorplanTemplate> sortTemplates(
  List<FloorplanTemplate> items, {
  SpaceKind? prefer,
}) {
  items.sort((a, b) {
    if (prefer != null) {
      final ap = a.spaceKind == prefer ? 0 : 1;
      final bp = b.spaceKind == prefer ? 0 : 1;
      if (ap != bp) return ap.compareTo(bp);
    }
    return a.nameKey.compareTo(b.nameKey);
  });
  return items;
}
