import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/features/tasks/tasks_screen.dart';

import 'fakes.dart';

Task _task(String id, String title, TaskStatus status) => Task(
  id: id,
  spaceId: 's1',
  title: title,
  status: status,
  createdAt: DateTime.utc(2026, 11, 1),
  completedAt: status == TaskStatus.done ? DateTime.utc(2026, 11, 2) : null,
);

Future<void> _pump(
  WidgetTester tester,
  FakeTasks tasks, {
  String? space = 's1',
}) async {
  await tester.pumpWidget(
    scoped(localized(child: const TasksScreen()), tasks: tasks),
  );
  if (space != null) {
    final c = ProviderScope.containerOf(
      tester.element(find.byType(TasksScreen)),
    );
    await c.read(currentSpaceProvider.notifier).select(space);
  }
  await tester.pump();
}

void main() {
  testWidgets('sem espaço pede para escolher um', (tester) async {
    await _pump(tester, FakeTasks(), space: null);
    expect(find.text('Ainda não escolheste um espaço.'), findsOneWidget);
    expect(find.text('Escolher espaço'), findsOneWidget);
    expect(find.byKey(const Key('tasks-create')), findsNothing);
  });

  testWidgets('lista vazia', (tester) async {
    await _pump(tester, FakeTasks());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tasks-empty')), findsOneWidget);
    expect(find.text('Ainda não há tarefas. Cria a primeira.'), findsOneWidget);
  });

  testWidgets('separa por fazer e feitas', (tester) async {
    await _pump(
      tester,
      FakeTasks([
        _task('t1', 'Lavar a loiça', TaskStatus.todo),
        _task('t2', 'Varrer', TaskStatus.done),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tasks-section-todo')), findsOneWidget);
    expect(find.byKey(const Key('tasks-section-done')), findsOneWidget);
    expect(find.text('Lavar a loiça'), findsOneWidget);
    expect(find.text('Varrer'), findsOneWidget);
    expect(find.text('Por fazer'), findsOneWidget);
    expect(find.text('Feitas'), findsOneWidget);
  });

  testWidgets('criar com título válido mostra a tarefa', (tester) async {
    final tasks = FakeTasks();
    await _pump(tester, tasks);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tasks-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-create-submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('O título tem de ter entre 1 e 120 caracteres.'),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const Key('task-title')), '  Regar  ');
    await tester.tap(find.byKey(const Key('task-create-submit')));
    await tester.pumpAndSettle();
    expect(tasks.calls, contains('create:s1:Regar'));
    expect(find.text('Regar'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('concluir chama markDone com o id', (tester) async {
    final tasks = FakeTasks([_task('t1', 'Lavar a loiça', TaskStatus.todo)]);
    await _pump(tester, tasks);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-check-t1')));
    await tester.pumpAndSettle();
    expect(tasks.calls, contains('done:t1'));
    expect(find.byKey(const Key('tasks-section-done')), findsOneWidget);
  });

  testWidgets('erro de carga com Tentar outra vez', (tester) async {
    final tasks = FakeTasks([_task('t1', 'Lavar a loiça', TaskStatus.todo)])
      ..listError = Exception('rede');
    await _pump(tester, tasks);
    await tester.pumpAndSettle();
    expect(find.text('Não deu para carregar as tarefas.'), findsOneWidget);
    tasks.listError = null;
    await tester.tap(find.text('Tentar outra vez'));
    await tester.pumpAndSettle();
    expect(find.text('Lavar a loiça'), findsOneWidget);
  });

  testWidgets('mostra Canceladas e cabeçalhos vazios de Por fazer/Feitas', (
    tester,
  ) async {
    await _pump(
      tester,
      FakeTasks([_task('c1', 'Tarefa morta', TaskStatus.cancelled)]),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tasks-empty')), findsNothing);
    expect(find.byKey(const Key('tasks-section-todo')), findsOneWidget);
    expect(find.byKey(const Key('tasks-section-done')), findsOneWidget);
    expect(find.byKey(const Key('tasks-section-cancelled')), findsOneWidget);
    expect(find.text('Canceladas'), findsOneWidget);
    expect(find.text('Tarefa morta'), findsOneWidget);
    expect(find.byKey(const Key('task-check-c1')), findsNothing);
  });

  testWidgets('in_progress aparece em Por fazer', (tester) async {
    await _pump(
      tester,
      FakeTasks([_task('p1', 'A meio', TaskStatus.inProgress)]),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tasks-section-todo')), findsOneWidget);
    expect(find.text('A meio'), findsOneWidget);
    expect(find.byKey(const Key('task-check-p1')), findsOneWidget);
  });

  testWidgets('abrir a tarefa mostra materiais e deixa acrescentar em falta', (
    tester,
  ) async {
    final tasks = FakeTasks([_task('t1', 'Lavar a loiça', TaskStatus.todo)]);
    await _pump(tester, tasks);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-tile-t1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-supplies-header')), findsOneWidget);
    expect(find.text('Materiais'), findsOneWidget);
    expect(find.byKey(const Key('task-supplies-empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('supply-create')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('supply-name')),
      '  Detergente  ',
    );
    await tester.tap(find.byKey(const Key('supply-create-submit')));
    await tester.pumpAndSettle();
    expect(tasks.calls, contains('addSupply:t1:Detergente:true'));
    expect(find.text('Detergente'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(tasks.calls, contains('setMissing:m1:false'));
  });

  testWidgets('tarefa feita não deixa acrescentar materiais', (tester) async {
    await _pump(tester, FakeTasks([_task('t2', 'Varrer', TaskStatus.done)]));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-tile-t2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-supplies-header')), findsOneWidget);
    expect(find.byKey(const Key('supply-create')), findsNothing);
  });
}
