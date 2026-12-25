import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/tasks_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/task.dart';

Task _task(
  String id,
  TaskStatus status,
  DateTime created, {
  DateTime? completed,
  DateTime? due,
  String title = 't',
}) => Task(
  id: id,
  spaceId: 's',
  title: title,
  status: status,
  createdAt: created,
  completedAt: completed,
  dueAt: due,
);

void main() {
  test('taskFromRow mapeia status e datas', () {
    final task = taskFromRow({
      'id': 't1',
      'space_id': 's1',
      'title': 'Loiçar',
      'status': 'in_progress',
      'created_at': '2026-11-01T10:00:00Z',
      'completed_at': null,
    });
    expect(task.spaceId, 's1');
    expect(task.title, 'Loiçar');
    expect(task.status, TaskStatus.inProgress);
    expect(task.createdAt, DateTime.utc(2026, 11, 1, 10));
    expect(task.completedAt, isNull);

    final done = taskFromRow({
      'id': 't2',
      'space_id': 's1',
      'title': 'Varrer',
      'status': 'done',
      'created_at': '2026-11-01T09:00:00Z',
      'completed_at': '2026-11-02T18:30:00Z',
    });
    expect(done.status, TaskStatus.done);
    expect(done.completedAt, DateTime.utc(2026, 11, 2, 18, 30));
    expect(done.points, 10);
    expect(done.verifiedAt, isNull);

    final verified = taskFromRow({
      'id': 't2b',
      'space_id': 's1',
      'title': 'Varrer',
      'status': 'done',
      'points': 20,
      'created_at': '2026-11-01T09:00:00Z',
      'completed_at': '2026-11-02T18:30:00Z',
      'executed_by': 'u2',
      'verified_at': '2026-11-03T12:00:00Z',
      'created_by': 'u1',
      'assignee_id': 'u2',
    });
    expect(verified.points, 20);
    expect(verified.executedBy, 'u2');
    expect(verified.createdBy, 'u1');
    expect(verified.assigneeId, 'u2');
    expect(verified.isVerified, isTrue);
    expect(done.zoneId, isNull);
    expect(done.dueAt, isNull);

    final located = taskFromRow({
      'id': 't3',
      'space_id': 's1',
      'title': 'Loiçar',
      'status': 'todo',
      'created_at': '2026-11-01T10:00:00Z',
      'completed_at': null,
      'zone_id': 'z-k',
      'due_at': '2026-12-03T20:00:00.000',
    });
    expect(located.zoneId, 'z-k');
    expect(located.dueAt, DateTime(2026, 12, 3, 20));
  });

  test('sortTasks: todo, in_progress, feitas, canceladas no fim', () {
    final older = DateTime.utc(2026, 11, 1);
    final newer = DateTime.utc(2026, 11, 3);
    final sorted = sortTasks([
      _task('c2', TaskStatus.cancelled, older),
      _task('c1', TaskStatus.cancelled, newer),
      _task('d2', TaskStatus.done, older, completed: newer),
      _task('p', TaskStatus.inProgress, older),
      _task('d1', TaskStatus.done, newer, completed: older),
      _task('t2', TaskStatus.todo, newer),
      _task('t1', TaskStatus.todo, older),
    ]);
    expect(sorted.map((t) => t.id), ['t1', 't2', 'p', 'd2', 'd1', 'c1', 'c2']);
  });

  test('createTaskPayload faz trim e não manda status', () {
    expect(isTaskTitleValid('  '), isFalse);
    expect(isTaskTitleValid('a'), isTrue);
    expect(isTaskTitleValid('x' * 120), isTrue);
    expect(isTaskTitleValid('x' * 121), isFalse);
    expect(createTaskPayload(spaceId: 's', title: '  Loiçar  '), {
      'space_id': 's',
      'title': 'Loiçar',
    });
    expect(
      createTaskPayload(
        spaceId: 's',
        title: 'Loiçar',
        zoneId: 'z-k',
        dueAt: DateTime(2026, 12, 3, 20),
      )['zone_id'],
      'z-k',
    );
    expect(updateTaskDetailsPayload(zoneId: null, dueAt: null), {
      'zone_id': null,
      'due_at': null,
    });
    expect(markDonePayload(), {'status': 'done'});
    expect(reopenPayload(), {'status': 'todo'});
  });

  test('updates da app não tocam nas colunas guardadas (0011 a 0014)', () {
    // Só admins ou RPCs mudam estas colunas; a app nunca as manda num update.
    const guarded = {
      'space_id',
      'created_by',
      'created_at',
      'conceived_by',
      'planned_by',
      'executed_by',
      'completed_at',
      'verified_at',
      'verified_by',
      'rule_id',
      'points',
      'assignee_id',
    };
    final payloads = [
      markDonePayload(),
      reopenPayload(),
      updateTaskDetailsPayload(zoneId: 'z', dueAt: DateTime.utc(2026, 12, 20)),
      updateTaskDetailsPayload(zoneId: null, dueAt: null),
    ];
    for (final p in payloads) {
      expect(p.keys.toSet().intersection(guarded), isEmpty, reason: '$p');
    }
    // O prazo só se edita com a tarefa aberta (a 0012 recusa-o numa feita).
    expect(markDonePayload().containsKey('due_at'), isFalse);
  });

  test('reabrir não leva executor nem confirmação (a 0014 limpa)', () {
    // A 0014 recusa mexer na confirmação por update direto, mesmo a admins,
    // e limpa o executor ao reabrir. A app só manda o estado.
    final p = reopenPayload();
    expect(p.containsKey('executed_by'), isFalse);
    expect(p.containsKey('verified_at'), isFalse);
    expect(p.containsKey('verified_by'), isFalse);
    expect(p, {'status': 'todo'});
  });

  test('canVerifyTask e canReopenTask seguem a RLS e a RPC', () {
    Task done({
      String? executedBy,
      String? createdBy,
      String? assigneeId,
      bool verified = false,
    }) => Task(
      id: 't',
      spaceId: 's',
      title: 'Loiçar',
      status: TaskStatus.done,
      createdAt: DateTime.utc(2026, 11, 1),
      executedBy: executedBy,
      createdBy: createdBy,
      assigneeId: assigneeId,
      verifiedAt: verified ? DateTime.utc(2026, 11, 3) : null,
    );

    expect(
      canVerifyTask(
        task: done(executedBy: 'u2'),
        userId: 'u1',
        isAdmin: false,
      ),
      isTrue,
    );
    expect(
      canVerifyTask(
        task: done(executedBy: 'u1'),
        userId: 'u1',
        isAdmin: false,
      ),
      isFalse,
    );
    expect(
      canVerifyTask(
        task: done(executedBy: 'u1'),
        userId: 'u1',
        isAdmin: true,
      ),
      isFalse,
    );
    expect(
      canVerifyTask(
        task: done(executedBy: 'u2', verified: true),
        userId: 'u1',
        isAdmin: true,
      ),
      isFalse,
    );
    expect(canVerifyTask(task: done(), userId: 'u1', isAdmin: true), isFalse);
    final open = Task(
      id: 't',
      spaceId: 's',
      title: 'Loiçar',
      status: TaskStatus.todo,
      createdAt: DateTime.utc(2026, 11, 1),
      executedBy: 'u2',
    );
    expect(canVerifyTask(task: open, userId: 'u1', isAdmin: true), isFalse);

    expect(
      canReopenTask(
        task: done(createdBy: 'u1'),
        userId: 'u1',
        isAdmin: false,
      ),
      isTrue,
    );
    expect(
      canReopenTask(
        task: done(assigneeId: 'u1'),
        userId: 'u1',
        isAdmin: false,
      ),
      isTrue,
    );
    expect(
      canReopenTask(
        task: done(createdBy: 'u2'),
        userId: 'u1',
        isAdmin: false,
      ),
      isFalse,
    );
    expect(
      canReopenTask(
        task: done(createdBy: 'u2'),
        userId: 'u1',
        isAdmin: true,
      ),
      isTrue,
    );
    expect(canReopenTask(task: open, userId: 'u1', isAdmin: true), isFalse);
  });

  test(
    'isTaskOverdue compara com a hora exata em tarefas abertas (R-03 / S13)',
    () {
      final now = DateTime(2026, 12, 4, 21, 0);
      // Tarefa de hoje às 20h com o relógio às 21h dá atrasada
      expect(
        isTaskOverdue(
          _task('t', TaskStatus.todo, now, due: DateTime(2026, 12, 4, 20)),
          now,
        ),
        isTrue,
      );
      // Com o relógio às 19h ainda não está atrasada
      expect(
        isTaskOverdue(
          _task('t', TaskStatus.todo, now, due: DateTime(2026, 12, 4, 20)),
          DateTime(2026, 12, 4, 19, 0),
        ),
        isFalse,
      );
      expect(
        isTaskOverdue(
          _task('t', TaskStatus.done, now, due: DateTime(2026, 12, 3, 20)),
          now,
        ),
        isFalse,
      );
      expect(isTaskOverdue(_task('t', TaskStatus.todo, now), now), isFalse);
    },
  );

  test('supplyFromRow e payloads de materiais', () {
    final supply = supplyFromRow({
      'id': 'm1',
      'task_id': 't1',
      'space_id': 's1',
      'name': 'Detergente',
      'quantity': '1.50',
      'unit': 'L',
      'is_missing': true,
      'created_at': '2026-11-01T10:00:00Z',
    });
    expect(supply.taskId, 't1');
    expect(supply.name, 'Detergente');
    expect(supply.quantity, 1.5);
    expect(supply.unit, 'L');
    expect(supply.isMissing, isTrue);
    expect(isSupplyNameValid('  '), isFalse);
    expect(isSupplyNameValid('a'), isTrue);
    expect(isSupplyNameValid('x' * 80), isTrue);
    expect(isSupplyNameValid('x' * 81), isFalse);
    expect(createSupplyPayload(taskId: 't1', spaceId: 's', name: '  Leite  '), {
      'task_id': 't1',
      'space_id': 's',
      'name': 'Leite',
      'is_missing': true,
    });
    expect(
      createSupplyPayload(
        taskId: 't1',
        spaceId: 's',
        name: 'Leite',
        isMissing: false,
      ),
      {'task_id': 't1', 'space_id': 's', 'name': 'Leite', 'is_missing': false},
    );
    expect(setSupplyMissingPayload(isMissing: false), {'is_missing': false});
  });

  test('R-04 / M5: canEditTask, canReopenTask (cancelled e W3) e cancelTaskPayload', () {
    final open = Task(
      id: 't1',
      spaceId: 's1',
      title: 'A',
      status: TaskStatus.todo,
      createdAt: DateTime(2026, 12, 1),
      createdBy: 'u1',
      assigneeId: 'u2',
    );
    final cancelled = Task(
      id: 't2',
      spaceId: 's1',
      title: 'B',
      status: TaskStatus.cancelled,
      createdAt: DateTime(2026, 12, 1),
      createdBy: 'u1',
    );
    final verified = Task(
      id: 't3',
      spaceId: 's1',
      title: 'C',
      status: TaskStatus.done,
      createdAt: DateTime(2026, 12, 1),
      createdBy: 'u1',
      verifiedAt: DateTime(2026, 12, 2),
    );

    expect(canEditTask(task: open, userId: 'u1', isAdmin: false), isTrue);
    expect(canEditTask(task: open, userId: 'u2', isAdmin: false), isTrue);
    expect(canEditTask(task: open, userId: 'u3', isAdmin: false), isFalse);
    expect(canEditTask(task: open, userId: 'u3', isAdmin: true), isTrue);
    expect(canEditTask(task: cancelled, userId: 'u1', isAdmin: true), isFalse);

    expect(
      canReopenTask(task: cancelled, userId: 'u1', isAdmin: false),
      isTrue,
    );
    expect(
      canReopenTask(task: cancelled, userId: 'u3', isAdmin: false),
      isFalse,
    );
    expect(canReopenTask(task: cancelled, userId: 'u3', isAdmin: true), isTrue);

    expect(
      canReopenTask(task: verified, userId: 'u1', isAdmin: false),
      isFalse,
    );
    expect(canReopenTask(task: verified, userId: 'u3', isAdmin: true), isTrue);

    expect(cancelTaskPayload(), {'status': 'cancelled'});
  });

  test('R-05: startTaskPayload envia status in_progress', () {
    expect(startTaskPayload(), {'status': 'in_progress'});
  });

  test(
    'R-06: createTaskPayload e updateTaskDetailsPayload suportam assignee_id',
    () {
      expect(
        createTaskPayload(spaceId: 's1', title: 'Regar', assigneeId: 'u2'),
        {'space_id': 's1', 'title': 'Regar', 'assignee_id': 'u2'},
      );
      expect(
        updateTaskDetailsPayload(
          assigneeId: 'u2',
          updateZone: false,
          updateDue: false,
          updateAssignee: true,
        ),
        {'assignee_id': 'u2'},
      );
      expect(
        updateTaskDetailsPayload(
          assigneeId: null,
          updateZone: false,
          updateDue: false,
          updateAssignee: true,
        ),
        {'assignee_id': null},
      );
    },
  );

  test(
    'R-07: parseTaskPoints valida inteiro 0..100 e payloads incluem points',
    () {
      expect(parseTaskPoints('0'), 0);
      expect(parseTaskPoints('100'), 100);
      expect(parseTaskPoints(' 25 '), 25);
      expect(parseTaskPoints('-1'), isNull);
      expect(parseTaskPoints('101'), isNull);
      expect(parseTaskPoints('12.5'), isNull);
      expect(parseTaskPoints('abc'), isNull);
      expect(parseTaskPoints(''), isNull);

      expect(createTaskPayload(spaceId: 's1', title: 'Limpar', points: 30), {
        'space_id': 's1',
        'title': 'Limpar',
        'points': 30,
      });
      expect(
        updateTaskDetailsPayload(
          points: 45,
          updateZone: false,
          updateDue: false,
          updatePoints: true,
        ),
        {'points': 45},
      );
    },
  );

  test('R-08: taskFromRow lê conceived_by, planned_by e rule_id', () {
    final task = taskFromRow({
      'id': 't-cpe',
      'space_id': 's1',
      'title': 'Regar',
      'status': 'done',
      'created_at': '2026-12-01T10:00:00Z',
      'conceived_by': 'u1',
      'planned_by': 'u2',
      'executed_by': 'u3',
      'rule_id': 'r1',
    });
    expect(task.conceivedBy, 'u1');
    expect(task.plannedBy, 'u2');
    expect(task.executedBy, 'u3');
    expect(task.ruleId, 'r1');
  });

  test('R-09: canDeleteTask permite admin ou criador', () {
    final task = Task(
      id: 't1',
      spaceId: 's1',
      title: 'A',
      status: TaskStatus.todo,
      createdAt: DateTime(2026, 12, 1),
      createdBy: 'u1',
      assigneeId: 'u2',
    );
    expect(canDeleteTask(task: task, userId: 'u1', isAdmin: false), isTrue);
    expect(canDeleteTask(task: task, userId: 'u2', isAdmin: false), isFalse);
    expect(canDeleteTask(task: task, userId: 'u3', isAdmin: true), isTrue);
    expect(canDeleteTask(task: task, userId: null, isAdmin: false), isFalse);
  });

  test('GA-04: uma tarefa confirmada só o admin apaga', () {
    final task = Task(
      id: 't1',
      spaceId: 's1',
      title: 'A',
      status: TaskStatus.done,
      createdAt: DateTime(2026, 12, 1),
      createdBy: 'u1',
      executedBy: 'u2',
      verifiedAt: DateTime(2026, 12, 2),
    );
    expect(canDeleteTask(task: task, userId: 'u1', isAdmin: false), isFalse);
    expect(canDeleteTask(task: task, userId: 'u3', isAdmin: true), isTrue);
  });
}
