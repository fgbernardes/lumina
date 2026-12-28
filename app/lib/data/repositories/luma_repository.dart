import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/i18n/formatters.dart';
import '../../core/errors/friendly_error.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/luma.dart';
import '../supabase_client.dart';

/// Lista propostas e regras, e chama as RPCs da Luma.
abstract class LumaStore {
  Future<List<LumaProposal>> listProposals(String spaceId);
  Future<String> propose({
    required String spaceId,
    required DateTime start,
    required DateTime end,
  });

  /// Troca a pessoa de uma tarefa proposta, antes de aprovar (0051).
  Future<void> reassign(String itemId, String userId);
  Future<int> approve(String proposalId);
  Future<void> reject(String proposalId);
  Future<List<TaskRule>> listRules(String spaceId);
  Future<TaskRule> createRule({
    required String spaceId,
    required String title,
    required int points,
    required Recurrence recurrence,
    required AssignmentMode mode,
    int? weekday,
    String? zoneId,
    String? fixedUserId,
    List<String> rotationUserIds = const [],
    bool active = true,
  });
  Future<TaskRule> updateRule({
    required String ruleId,
    required String title,
    required int points,
    required Recurrence recurrence,
    required AssignmentMode mode,
    int? weekday,
    String? zoneId,
    String? fixedUserId,
    List<String> rotationUserIds = const [],
    required bool active,
  });
  Future<void> deleteRule(String ruleId);
}

class SupabaseLumaStore implements LumaStore {
  SupabaseLumaStore(this._client, this._rpc);
  final SupabaseClient _client;
  final LumaRepository _rpc;

  static const _proposalColumns =
      'id, space_id, period_start, period_end, status, reviewed_by, '
      'reviewed_at, created_at, luma_proposal_items(id, proposal_id, '
      'rule_id, assignee_id, due_at, reason, task_rules(title))';

  static const _ruleColumns =
      'id, space_id, zone_id, title, points, recurrence, weekday, mode, '
      'fixed_user_id, rotation_index, active, conceived_by, created_at, '
      'task_rule_members(user_id, position)';

  @override
  Future<List<LumaProposal>> listProposals(String spaceId) async {
    final rows = await _client
        .from('luma_proposals')
        .select(_proposalColumns)
        .eq('space_id', spaceId)
        .order('created_at', ascending: false);
    return sortProposals([
      for (final row in rows) proposalFromRow(Map<String, dynamic>.from(row)),
    ]);
  }

  @override
  Future<String> propose({
    required String spaceId,
    required DateTime start,
    required DateTime end,
  }) => _rpc.propose(spaceId, start, end);

  @override
  Future<void> reassign(String itemId, String userId) =>
      _rpc.reassign(itemId, userId);

  @override
  Future<int> approve(String proposalId) => _rpc.approve(proposalId);

  @override
  Future<void> reject(String proposalId) => _rpc.reject(proposalId);

  @override
  Future<List<TaskRule>> listRules(String spaceId) async {
    final rows = await _client
        .from('task_rules')
        .select(_ruleColumns)
        .eq('space_id', spaceId)
        .order('created_at');
    return sortRules([
      for (final row in rows) taskRuleFromRow(Map<String, dynamic>.from(row)),
    ]);
  }

  @override
  Future<TaskRule> createRule({
    required String spaceId,
    required String title,
    required int points,
    required Recurrence recurrence,
    required AssignmentMode mode,
    int? weekday,
    String? zoneId,
    String? fixedUserId,
    List<String> rotationUserIds = const [],
    bool active = true,
  }) async {
    final uid = _client.auth.currentUser?.id;
    final row = await _client
        .from('task_rules')
        .insert(
          createTaskRulePayload(
            spaceId: spaceId,
            title: title,
            points: points,
            recurrence: recurrence,
            mode: mode,
            weekday: weekday,
            zoneId: zoneId,
            fixedUserId: fixedUserId,
            conceivedBy: uid,
            active: active,
          ),
        )
        .select(_ruleColumns)
        .single();
    final rule = taskRuleFromRow(Map<String, dynamic>.from(row));
    if (mode == AssignmentMode.rotation && rotationUserIds.isNotEmpty) {
      try {
        return await _replaceMembers(rule, rotationUserIds);
      } catch (e) {
        throw PartialRuleSaveException(rule.id, e);
      }
    }
    return rule;
  }

  @override
  Future<TaskRule> updateRule({
    required String ruleId,
    required String title,
    required int points,
    required Recurrence recurrence,
    required AssignmentMode mode,
    int? weekday,
    String? zoneId,
    String? fixedUserId,
    List<String> rotationUserIds = const [],
    required bool active,
  }) async {
    final row = await _client
        .from('task_rules')
        .update(
          updateTaskRulePayload(
            title: title,
            points: points,
            recurrence: recurrence,
            mode: mode,
            weekday: weekday,
            zoneId: zoneId,
            fixedUserId: fixedUserId,
            active: active,
          ),
        )
        .eq('id', ruleId)
        .select(_ruleColumns)
        .single();
    final rule = taskRuleFromRow(Map<String, dynamic>.from(row));
    final users = mode == AssignmentMode.rotation
        ? rotationUserIds
        : const <String>[];
    return _replaceMembers(rule, users);
  }

  @override
  Future<void> deleteRule(String ruleId) async {
    final rows = await _client
        .from('task_rules')
        .delete()
        .eq('id', ruleId)
        .select('id');
    ensureRowUpdated(rows);
  }

  Future<TaskRule> _replaceMembers(TaskRule rule, List<String> userIds) async {
    await _client.rpc(
      'replace_task_rule_members',
      params: replaceRuleMembersParams(rule.id, userIds),
    );
    return TaskRule(
      id: rule.id,
      spaceId: rule.spaceId,
      zoneId: rule.zoneId,
      title: rule.title,
      points: rule.points,
      recurrence: rule.recurrence,
      weekday: rule.weekday,
      mode: rule.mode,
      fixedUserId: rule.fixedUserId,
      rotationIndex: rule.rotationIndex,
      active: rule.active,
      conceivedBy: rule.conceivedBy,
      createdAt: rule.createdAt,
      members: [
        for (var i = 0; i < userIds.length; i++)
          TaskRuleMember(userId: userIds[i], position: i),
      ],
    );
  }
}

class LumaRepository {
  LumaRepository(this._rpc);
  final RpcClient _rpc;

  /// Gera uma proposta e devolve o id. Reparte pela carga e pela
  /// disponibilidade de cada pessoa (0051) ou, num servidor que ainda não o
  /// saiba fazer, pela rotação de sempre.
  Future<String> propose(String spaceId, DateTime start, DateTime end) async {
    final params = {
      'p_space': spaceId,
      'p_start': formatIsoDate(start),
      'p_end': formatIsoDate(end),
    };
    try {
      return await _rpc.rpc('luma_propose_fair', params: params) as String;
    } catch (e) {
      if (!isFeatureMissing(e)) rethrow;
      return await _rpc.rpc('luma_propose', params: params) as String;
    }
  }

  Future<void> reassign(String itemId, String userId) => _rpc.rpc(
    'luma_reassign_item',
    params: {'p_item': itemId, 'p_user': userId},
  );

  /// Aprova e devolve o número de tarefas criadas.
  Future<int> approve(String proposalId) async => ((await _rpc.rpc(
    'luma_approve',
    params: {'p_proposal': proposalId},
  )) as num).toInt();

  Future<void> reject(String proposalId) =>
      _rpc.rpc('luma_reject', params: {'p_proposal': proposalId});
}

/// Período com fim no mesmo dia ou depois do início, no máximo 31 dias.
bool isProposalPeriodValid(DateTime start, DateTime end) {
  // Em UTC: na mudança da hora um dia local tem 23 ou 25 horas.
  final s = DateTime.utc(start.year, start.month, start.day);
  final e = DateTime.utc(end.year, end.month, end.day);
  if (e.isBefore(s)) return false;
  return e.difference(s).inDays <= 30;
}

/// Título aceite pela check da tabela (1 a 120 depois do trim).
bool isTaskRuleTitleValid(String raw) {
  final n = raw.trim().length;
  return n >= 1 && n <= 120;
}

bool isTaskRulePointsValid(int points) => points >= 0 && points <= 100;

bool isWeekdayValid(int? weekday) =>
    weekday != null && weekday >= 1 && weekday <= 7;

/// Uma regra ativa precisa de responsável (fixo) ou da lista de rotação.
String? taskRuleIssue({
  required String title,
  required int points,
  required Recurrence recurrence,
  required AssignmentMode mode,
  int? weekday,
  String? fixedUserId,
  List<String> rotationUserIds = const [],
  bool active = true,
}) {
  if (!isTaskRuleTitleValid(title)) return 'title';
  if (!isTaskRulePointsValid(points)) return 'points';
  if (recurrence == Recurrence.weekly && !isWeekdayValid(weekday)) {
    return 'weekday';
  }
  if (!active) return null;
  if (mode == AssignmentMode.fixed) {
    return (fixedUserId == null || fixedUserId.isEmpty) ? 'fixed' : null;
  }
  return rotationUserIds.isEmpty ? 'rotation' : null;
}

Map<String, dynamic> createTaskRulePayload({
  required String spaceId,
  required String title,
  required int points,
  required Recurrence recurrence,
  required AssignmentMode mode,
  int? weekday,
  String? zoneId,
  String? fixedUserId,
  String? conceivedBy,
  bool active = true,
}) => {
  'space_id': spaceId,
  'title': title.trim(),
  'points': points,
  'recurrence': toDbEnum(recurrence),
  'mode': toDbEnum(mode),
  'weekday': recurrence == Recurrence.weekly ? weekday : null,
  'zone_id': ?zoneId,
  'fixed_user_id': mode == AssignmentMode.fixed ? fixedUserId : null,
  'conceived_by': ?conceivedBy,
  'active': active,
};

Map<String, dynamic> updateTaskRulePayload({
  required String title,
  required int points,
  required Recurrence recurrence,
  required AssignmentMode mode,
  int? weekday,
  String? zoneId,
  String? fixedUserId,
  required bool active,
}) => {
  'title': title.trim(),
  'points': points,
  'recurrence': toDbEnum(recurrence),
  'mode': toDbEnum(mode),
  'weekday': recurrence == Recurrence.weekly ? weekday : null,
  'zone_id': zoneId,
  'fixed_user_id': mode == AssignmentMode.fixed ? fixedUserId : null,
  'active': active,
};

/// Parâmetros de `replace_task_rule_members` (0034): a ordem da lista é a da rotação.
Map<String, dynamic> replaceRuleMembersParams(
  String ruleId,
  List<String> userIds,
) => {'p_rule': ruleId, 'p_user_ids': userIds};

int lumaIntFrom(Object? value) {
  if (value is num) return value.toInt();
  return int.parse(value! as String);
}

String? ruleTitleFromNested(Object? raw) {
  if (raw is Map) return raw['title'] as String?;
  if (raw is List && raw.isNotEmpty) {
    final first = raw.first;
    if (first is Map) return first['title'] as String?;
  }
  return null;
}

List<LumaProposalItem> proposalItemsFromNested(Object? raw) {
  if (raw is! List) return const [];
  return sortProposalItems([
    for (final row in raw)
      proposalItemFromRow(Map<String, dynamic>.from(row as Map)),
  ]);
}

List<TaskRuleMember> ruleMembersFromNested(Object? raw) {
  if (raw is! List) return const [];
  final list = [
    for (final row in raw)
      taskRuleMemberFromRow(Map<String, dynamic>.from(row as Map)),
  ];
  list.sort((a, b) => a.position.compareTo(b.position));
  return list;
}

LumaProposalItem proposalItemFromRow(Map<String, dynamic> row) =>
    LumaProposalItem(
      id: row['id'] as String,
      proposalId: row['proposal_id'] as String,
      ruleId: row['rule_id'] as String,
      ruleTitle: ruleTitleFromNested(row['task_rules']),
      assigneeId: row['assignee_id'] as String?,
      dueAt: DateTime.parse(row['due_at'] as String).toLocal(),
      reason: row['reason'] as String?,
    );

LumaProposal proposalFromRow(Map<String, dynamic> row) => LumaProposal(
  id: row['id'] as String,
  spaceId: row['space_id'] as String,
  periodStart: parseIsoDate(row['period_start'] as String),
  periodEnd: parseIsoDate(row['period_end'] as String),
  status: fromDbEnum(ProposalStatus.values, row['status'] as String),
  reviewedBy: row['reviewed_by'] as String?,
  reviewedAt: row['reviewed_at'] == null
      ? null
      : DateTime.parse(row['reviewed_at'] as String).toLocal(),
  createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
  items: proposalItemsFromNested(row['luma_proposal_items']),
);

TaskRuleMember taskRuleMemberFromRow(Map<String, dynamic> row) =>
    TaskRuleMember(
      userId: row['user_id'] as String,
      position: lumaIntFrom(row['position']),
    );

TaskRule taskRuleFromRow(Map<String, dynamic> row) => TaskRule(
  id: row['id'] as String,
  spaceId: row['space_id'] as String,
  zoneId: row['zone_id'] as String?,
  title: row['title'] as String,
  points: lumaIntFrom(row['points']),
  recurrence: fromDbEnum(Recurrence.values, row['recurrence'] as String),
  weekday: row['weekday'] == null ? null : lumaIntFrom(row['weekday']),
  mode: fromDbEnum(AssignmentMode.values, row['mode'] as String),
  fixedUserId: row['fixed_user_id'] as String?,
  rotationIndex: lumaIntFrom(row['rotation_index'] ?? 0),
  active: row['active'] as bool? ?? true,
  conceivedBy: row['conceived_by'] as String?,
  createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
  members: ruleMembersFromNested(row['task_rule_members']),
);

/// Pendentes primeiro, depois as mais recentes.
List<LumaProposal> sortProposals(List<LumaProposal> items) {
  items.sort((a, b) {
    if (a.isPending != b.isPending) return a.isPending ? -1 : 1;
    return b.createdAt.compareTo(a.createdAt);
  });
  return items;
}

List<LumaProposalItem> sortProposalItems(List<LumaProposalItem> items) {
  items.sort((a, b) {
    final byDue = a.dueAt.compareTo(b.dueAt);
    if (byDue != 0) return byDue;
    return (a.ruleTitle ?? '').compareTo(b.ruleTitle ?? '');
  });
  return items;
}

/// Ativas primeiro, depois por título.
List<TaskRule> sortRules(List<TaskRule> items) {
  items.sort((a, b) {
    if (a.active != b.active) return a.active ? -1 : 1;
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  });
  return items;
}

/// Item previsto na pré-visualização local da próxima proposta da Luma (R-29).
class LumaPreviewItem {
  const LumaPreviewItem({
    required this.ruleId,
    required this.title,
    required this.dueDate,
    required this.assigneeId,
  });

  final String ruleId;
  final String title;
  final DateTime dueDate;
  final String? assigneeId;
}

/// Calcula localmente os itens que as regras ativas vão gerar no período [start..start+days-1].
List<LumaPreviewItem> previewNextProposal(
  List<TaskRule> rules, {
  required DateTime start,
  int days = 7,
}) {
  final base = DateTime(start.year, start.month, start.day);
  final out = <LumaPreviewItem>[];
  for (final rule in rules) {
    if (!rule.active) continue;
    final ordered = rule.membersInOrder;
    // Como em luma_propose: uma rotação sem ninguém não gera tarefas.
    if (rule.mode == AssignmentMode.rotation && ordered.isEmpty) continue;
    var rot = rule.rotationIndex;
    for (var offset = 0; offset < days; offset++) {
      final day = DateTime(base.year, base.month, base.day + offset);
      final matches = switch (rule.recurrence) {
        Recurrence.daily => true,
        // Como em luma_propose (0028): 1 é segunda, 7 é domingo.
        Recurrence.weekly => day.weekday == (rule.weekday ?? DateTime.monday),
        Recurrence.monthly => day.day == 1,
      };
      if (!matches) continue;
      String? assignee;
      if (rule.mode == AssignmentMode.fixed) {
        assignee = rule.fixedUserId;
      } else if (ordered.isNotEmpty) {
        assignee = ordered[rot % ordered.length].userId;
        rot++;
      }
      out.add(
        LumaPreviewItem(
          ruleId: rule.id,
          title: rule.title,
          dueDate: day,
          assigneeId: assignee,
        ),
      );
    }
  }
  out.sort((a, b) {
    final cmp = a.dueDate.compareTo(b.dueDate);
    return cmp != 0 ? cmp : a.title.compareTo(b.title);
  });
  return out;
}
