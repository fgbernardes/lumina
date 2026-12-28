import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/formatters.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/maintenance.dart';

/// Manutenção preventiva (0050). Toda a gente vê o que há para manter. Só os
/// admins criam, mudam e respondem aos avisos.
abstract class MaintenanceRepository {
  /// Pede primeiro à Luma os avisos que faltarem e traz tudo.
  Future<MaintenanceBoard> forSpace(String spaceId);

  /// Os 12 modelos do servidor.
  Future<List<MaintenanceTemplate>> catalog();
  Future<void> create(String spaceId, MaintenanceDraft draft);
  Future<void> update(String itemId, MaintenanceDraft draft);
  Future<void> remove(String itemId);

  /// Cria a tarefa, já com [assigneeId] se houver.
  Future<void> accept(String proposalId, {String? assigneeId});

  /// O aviso volta em [next] ou, sem data, daqui a um intervalo.
  Future<void> skip(String proposalId, {DateTime? next});
}

class SupabaseMaintenanceRepository implements MaintenanceRepository {
  SupabaseMaintenanceRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<MaintenanceBoard> forSpace(String spaceId) async {
    // Repetir não faz mal: cada item tem no máximo um aviso à espera.
    await _client.rpc('refresh_maintenance', params: {'p_space': spaceId});
    final [items, proposals] = await Future.wait([
      _client
          .from('maintenance_items')
          .select(
            'id, zone_id, template_key, title, points, every_count, '
            'every_unit, last_done_on, next_due_on, active',
          )
          .eq('space_id', spaceId)
          .order('active', ascending: false)
          .order('next_due_on')
          .order('title'),
      _client
          .from('maintenance_proposals')
          .select('id, item_id, due_on, maintenance_items!inner(title)')
          .eq('maintenance_items.space_id', spaceId)
          .eq('status', 'pending')
          .order('due_on')
          .order('id'),
    ]);
    return MaintenanceBoard(
      items: [for (final row in items) maintenanceItemFromRow(row)],
      proposals: [
        for (final row in proposals)
          MaintenanceProposal(
            id: row['id'] as String,
            itemId: row['item_id'] as String,
            title: (row['maintenance_items'] as Map)['title'] as String,
            dueOn: parseIsoDate(row['due_on'] as String),
          ),
      ],
    );
  }

  @override
  Future<List<MaintenanceTemplate>> catalog() async => [
    for (final row
        in await _client
            .from('maintenance_catalog')
            .select('key, space_kind, every_count, every_unit')
            .order('sort_order'))
      MaintenanceTemplate(
        key: row['key'] as String,
        spaceKind: fromDbEnum(SpaceKind.values, row['space_kind'] as String),
        everyCount: (row['every_count'] as num).toInt(),
        everyUnit: fromDbEnum(
          MaintenanceUnit.values,
          row['every_unit'] as String,
        ),
      ),
  ];

  @override
  Future<void> create(String spaceId, MaintenanceDraft draft) =>
      _client.from('maintenance_items').insert({
        'space_id': spaceId,
        'template_key': ?draft.templateKey,
        ...maintenancePayload(draft),
      });

  @override
  Future<void> update(String itemId, MaintenanceDraft draft) async =>
      ensureRowUpdated(
        await _client
            .from('maintenance_items')
            .update(maintenancePayload(draft))
            .eq('id', itemId)
            .select('id'),
      );

  @override
  Future<void> remove(String itemId) async => ensureRowUpdated(
    await _client
        .from('maintenance_items')
        .delete()
        .eq('id', itemId)
        .select('id'),
  );

  @override
  Future<void> accept(String proposalId, {String? assigneeId}) => _client.rpc(
    'accept_maintenance',
    params: {'p_proposal': proposalId, 'p_assignee': ?assigneeId},
  );

  @override
  Future<void> skip(String proposalId, {DateTime? next}) => _client.rpc(
    'skip_maintenance',
    params: {
      'p_proposal': proposalId,
      if (next != null) 'p_next': formatIsoDate(next),
    },
  );
}

/// Sem `next_due_on`: a conta é do servidor.
Map<String, dynamic> maintenancePayload(MaintenanceDraft draft) => {
  'title': draft.title.trim(),
  'points': draft.points,
  'every_count': draft.everyCount,
  'every_unit': toDbEnum(draft.everyUnit),
  'zone_id': draft.zoneId,
  'last_done_on': draft.lastDoneOn == null
      ? null
      : formatIsoDate(draft.lastDoneOn!),
  'active': draft.active,
};

MaintenanceItem maintenanceItemFromRow(Map<String, dynamic> row) =>
    MaintenanceItem(
      id: row['id'] as String,
      zoneId: row['zone_id'] as String?,
      templateKey: row['template_key'] as String?,
      title: row['title'] as String,
      points: (row['points'] as num).toInt(),
      everyCount: (row['every_count'] as num).toInt(),
      everyUnit: fromDbEnum(
        MaintenanceUnit.values,
        row['every_unit'] as String,
      ),
      lastDoneOn: row['last_done_on'] == null
          ? null
          : parseIsoDate(row['last_done_on'] as String),
      nextDueOn: parseIsoDate(row['next_due_on'] as String),
      active: row['active'] as bool,
    );
