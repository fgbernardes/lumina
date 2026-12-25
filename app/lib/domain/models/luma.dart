import 'enums.dart';

/// Proposta de distribuição da Luma, com os itens a criar como tarefas.
class LumaProposal {
  const LumaProposal({
    required this.id,
    required this.spaceId,
    required this.periodStart,
    required this.periodEnd,
    required this.status,
    required this.createdAt,
    this.reviewedBy,
    this.reviewedAt,
    this.items = const [],
  });

  final String id;
  final String spaceId;
  final DateTime periodStart;
  final DateTime periodEnd;
  final ProposalStatus status;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final DateTime createdAt;
  final List<LumaProposalItem> items;

  bool get isPending => status == ProposalStatus.pending;
}

/// Uma tarefa proposta (regra, responsável, prazo e motivo).
class LumaProposalItem {
  const LumaProposalItem({
    required this.id,
    required this.proposalId,
    required this.ruleId,
    required this.assigneeId,
    required this.dueAt,
    this.ruleTitle,
    this.reason,
  });

  final String id;
  final String proposalId;
  final String ruleId;
  final String? ruleTitle;

  /// Nulo se essa pessoa apagou a conta (0020).
  final String? assigneeId;
  final DateTime dueAt;
  final String? reason;
}

/// Regra recorrente a partir da qual a Luma gera propostas.
class TaskRule {
  const TaskRule({
    required this.id,
    required this.spaceId,
    required this.title,
    required this.points,
    required this.recurrence,
    required this.mode,
    required this.rotationIndex,
    required this.active,
    required this.createdAt,
    this.zoneId,
    this.weekday,
    this.fixedUserId,
    this.conceivedBy,
    this.members = const [],
  });

  final String id;
  final String spaceId;
  final String? zoneId;
  final String title;
  final int points;
  final Recurrence recurrence;
  final int? weekday;
  final AssignmentMode mode;
  final String? fixedUserId;
  final int rotationIndex;
  final bool active;
  final String? conceivedBy;
  final DateTime createdAt;
  final List<TaskRuleMember> members;

  List<TaskRuleMember> get membersInOrder {
    final list = [...members];
    list.sort((a, b) => a.position.compareTo(b.position));
    return list;
  }
}

class TaskRuleMember {
  const TaskRuleMember({required this.userId, required this.position});

  final String userId;
  final int position;
}
