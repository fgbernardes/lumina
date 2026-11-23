import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/tasks_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/task.dart';

Task _task(
  String id,
  TaskStatus status,
  DateTime created, {
  DateTime? completed,
  String title = 't',
}) => Task(
  id: id,
  spaceId: 's',
  title: title,
  status: status,
  createdAt: created,
  completedAt: completed,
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
    expect(markDonePayload(), {'status': 'done'});
  });
}
