import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/data/repositories/luma_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/luma.dart';

void main() {
  test('proposalFromRow lê a proposta, os itens e o título da regra', () {
    final p = proposalFromRow({
      'id': 'p1',
      'space_id': 's1',
      'period_start': '2026-11-30',
      'period_end': '2026-12-06',
      'status': 'pending',
      'reviewed_by': null,
      'reviewed_at': null,
      'created_at': '2026-11-29T10:00:00.000Z',
      'luma_proposal_items': [
        {
          'id': 'i2',
          'proposal_id': 'p1',
          'rule_id': 'r2',
          'assignee_id': 'u2',
          'due_at': '2026-12-01T20:00:00.000',
          'reason': 'rotação',
          'task_rules': {'title': 'Varrer'},
        },
        {
          'id': 'i1',
          'proposal_id': 'p1',
          'rule_id': 'r1',
          'assignee_id': 'u1',
          'due_at': '2026-11-30T20:00:00.000',
          'reason': 'fixa',
          'task_rules': {'title': 'Regar'},
        },
      ],
    });
    expect(p.id, 'p1');
    expect(p.periodStart, DateTime(2026, 11, 30));
    expect(p.periodEnd, DateTime(2026, 12, 6));
    expect(p.status, ProposalStatus.pending);
    expect(p.isPending, isTrue);
    expect(p.items.map((i) => i.id).toList(), ['i1', 'i2']);
    expect(p.items.first.ruleTitle, 'Regar');
    expect(p.items.first.reason, 'fixa');
  });

  test('taskRuleFromRow lê membros e enumerações', () {
    final r = taskRuleFromRow({
      'id': 'r1',
      'space_id': 's1',
      'zone_id': 'z1',
      'title': 'Regar',
      'points': 10,
      'recurrence': 'weekly',
      'weekday': 1,
      'mode': 'rotation',
      'fixed_user_id': null,
      'rotation_index': 2,
      'active': true,
      'conceived_by': 'u1',
      'created_at': '2026-11-29T10:00:00.000Z',
      'task_rule_members': [
        {'user_id': 'u2', 'position': 1},
        {'user_id': 'u1', 'position': 0},
      ],
    });
    expect(r.recurrence, Recurrence.weekly);
    expect(r.mode, AssignmentMode.rotation);
    expect(r.weekday, 1);
    expect(r.membersInOrder.map((m) => m.userId).toList(), ['u1', 'u2']);
  });

  test('isProposalPeriodValid aceita até 31 dias', () {
    final s = DateTime(2026, 11, 1);
    expect(isProposalPeriodValid(s, s), isTrue);
    expect(isProposalPeriodValid(s, DateTime(2026, 12, 1)), isTrue);
    expect(isProposalPeriodValid(s, DateTime(2026, 12, 2)), isFalse);
    expect(isProposalPeriodValid(s, DateTime(2026, 10, 31)), isFalse);
  });

  // Só apanha o erro num fuso com hora de verão: o CI corre em Europe/Lisbon.
  test(
    'isProposalPeriodValid recusa 32 dias na mudança para a hora de verão',
    () {
      final s = DateTime(2026, 3, 1);
      expect(isProposalPeriodValid(s, DateTime(2026, 3, 31)), isTrue);
      expect(isProposalPeriodValid(s, DateTime(2026, 4, 1)), isFalse);
    },
  );

  test('taskRuleIssue valida título, pontos, dia, fixo e rotação', () {
    expect(
      taskRuleIssue(
        title: 'Regar',
        points: 10,
        recurrence: Recurrence.weekly,
        mode: AssignmentMode.fixed,
        weekday: 1,
        fixedUserId: 'u1',
      ),
      isNull,
    );
    expect(
      taskRuleIssue(
        title: '',
        points: 10,
        recurrence: Recurrence.daily,
        mode: AssignmentMode.rotation,
        rotationUserIds: const ['u1'],
      ),
      'title',
    );
    expect(
      taskRuleIssue(
        title: 'Regar',
        points: 101,
        recurrence: Recurrence.daily,
        mode: AssignmentMode.rotation,
        rotationUserIds: const ['u1'],
      ),
      'points',
    );
    expect(
      taskRuleIssue(
        title: 'Regar',
        points: 10,
        recurrence: Recurrence.weekly,
        mode: AssignmentMode.rotation,
        rotationUserIds: const ['u1'],
      ),
      'weekday',
    );
    expect(
      taskRuleIssue(
        title: 'Regar',
        points: 10,
        recurrence: Recurrence.daily,
        mode: AssignmentMode.fixed,
      ),
      'fixed',
    );
    expect(
      taskRuleIssue(
        title: 'Regar',
        points: 10,
        recurrence: Recurrence.daily,
        mode: AssignmentMode.rotation,
      ),
      'rotation',
    );
    expect(
      taskRuleIssue(
        title: 'Regar',
        points: 10,
        recurrence: Recurrence.daily,
        mode: AssignmentMode.rotation,
        active: false,
      ),
      isNull,
    );
  });

  test(
    'payloads de regra omitem zona nula e limpam o responsável no modo rotação',
    () {
      final create = createTaskRulePayload(
        spaceId: 's1',
        title: '  Regar  ',
        points: 10,
        recurrence: Recurrence.weekly,
        mode: AssignmentMode.rotation,
        weekday: 3,
        conceivedBy: 'u1',
      );
      expect(create['title'], 'Regar');
      expect(create['recurrence'], 'weekly');
      expect(create['mode'], 'rotation');
      expect(create['weekday'], 3);
      expect(create.containsKey('zone_id'), isFalse);
      expect(create['fixed_user_id'], isNull);

      final update = updateTaskRulePayload(
        title: 'Regar',
        points: 8,
        recurrence: Recurrence.monthly,
        mode: AssignmentMode.fixed,
        zoneId: null,
        fixedUserId: 'u2',
        active: true,
      );
      expect(update['recurrence'], 'monthly');
      expect(update['weekday'], isNull);
      expect(update['zone_id'], isNull);
      expect(update['fixed_user_id'], 'u2');
      expect(replaceRuleMembersParams('r1', ['u2', 'u1']), {
        'p_rule': 'r1',
        'p_user_ids': ['u2', 'u1'],
      });
    },
  );

  test('sortProposals põe as pendentes à frente', () {
    final olderPending = LumaProposal(
      id: 'p1',
      spaceId: 's1',
      periodStart: DateTime(2026, 11, 1),
      periodEnd: DateTime(2026, 11, 7),
      status: ProposalStatus.pending,
      createdAt: DateTime(2026, 11, 1),
    );
    final newerApproved = LumaProposal(
      id: 'p2',
      spaceId: 's1',
      periodStart: DateTime(2026, 11, 8),
      periodEnd: DateTime(2026, 11, 14),
      status: ProposalStatus.approved,
      createdAt: DateTime(2026, 11, 8),
    );
    final newerPending = LumaProposal(
      id: 'p3',
      spaceId: 's1',
      periodStart: DateTime(2026, 11, 15),
      periodEnd: DateTime(2026, 11, 21),
      status: ProposalStatus.pending,
      createdAt: DateTime(2026, 11, 15),
    );
    expect(
      sortProposals([newerApproved, olderPending, newerPending])
          .map((p) => p.id)
          .toList(),
      ['p3', 'p1', 'p2'],
    );
  });

  test('formatIsoDate nas datas da proposta (LumaRepository)', () {
    expect(formatIsoDate(DateTime(2026, 11, 2)), '2026-11-02');
    expect(formatIsoDate(DateTime(2026, 11, 8)), '2026-11-08');
  });
}
