import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/data/repositories/space_members_repository.dart';
import 'package:lumina/data/repositories/tasks_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/features/tasks/tasks_screen.dart';

import 'fake_server.dart';
import 'fakes.dart';

Task _task(
  String id,
  String title,
  TaskStatus status, {
  String? zoneId,
  DateTime? dueAt,
  String? executedBy,
  String? createdBy,
  String? assigneeId,
  int points = 10,
  bool verified = false,
  String? conceivedBy,
  String? plannedBy,
  String? ruleId,
}) => Task(
  id: id,
  spaceId: 's1',
  title: title,
  status: status,
  createdAt: DateTime.utc(2026, 11, 1),
  completedAt: status == TaskStatus.done ? DateTime.utc(2026, 11, 2) : null,
  zoneId: zoneId,
  dueAt: dueAt,
  points: points,
  executedBy: executedBy,
  createdBy: createdBy,
  assigneeId: assigneeId,
  verifiedAt: verified ? DateTime.utc(2026, 11, 3) : null,
  conceivedBy: conceivedBy,
  plannedBy: plannedBy,
  ruleId: ruleId,
);

Future<void> _pump(
  WidgetTester tester,
  TasksRepository tasks, {
  String? space = 's1',
  FakeFloorplan? floorplan,
  AuthRepository? auth,
  SpaceMembersRepository? members,
  DateTime Function()? clock,
}) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    scoped(
      localized(child: const TasksScreen()),
      tasks: tasks,
      floorplan: floorplan ?? FakeFloorplan(),
      auth: auth,
      members: members,
      clock: clock,
    ),
  );
  if (space != null) {
    final c = ProviderScope.containerOf(
      tester.element(find.byType(TasksScreen)),
    );
    await c.read(currentSpaceProvider.notifier).select(space);
  }
  await tester.pump();
  await tester.pump();
}

void main() {
  for (final (button, status) in [
    ('check-t1', 'done'),
    ('reopen', 'todo'),
    ('verify', null),
  ]) {
    testWidgets('conflito em $button usa a versão visível e atualiza', (
      tester,
    ) async {
      const version = '2026-12-01T10:00:00.123456+00:00';
      final row = {
        'id': 't1',
        'space_id': 's1',
        'title': 'Varrer',
        'created_at': version,
        'updated_at': version,
        'created_by': 'u1',
        'status': status == 'done' ? 'todo' : 'done',
        'executed_by': status == null ? 'u2' : 'u1',
      };
      final server = FakeServer({
        'tasks': [row],
        'task_supplies': [],
      });
      final rpc = status == null ? 'verify_task_if_current' : 'set_task_status';
      server.refusals[rpc] = 'PT409';
      await _pump(
        tester,
        SupabaseTasksRepository(server.client),
        auth: FakeAuth(signedIn: true),
      );
      await tester.pumpAndSettle();
      if (status != 'done') {
        await tester.tap(find.byKey(const Key('task-tile-t1')));
        await tester.pumpAndSettle();
      }
      row['updated_at'] = '2026-12-02T10:00:00Z';
      server.asked.clear();
      await tester.tap(find.byKey(Key('task-$button')));
      await tester.pumpAndSettle();
      server.client.auth.dispose();
      expect(server.names.first, rpc);
      expect(server.names.where((n) => n == rpc), hasLength(1));
      expect(server.bodyOf(rpc), {
        'p_task': 't1',
        'p_expected_updated_at': version,
        'p_status': ?status,
      });
      expect(server.names, contains('tasks'));
      expect(find.textContaining('Esta tarefa foi alterada'), findsOneWidget);
    });
  }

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
    final tasks = FakeTasks([
      _task('t1', 'Lavar a loiça', TaskStatus.todo, createdBy: 'u1'),
    ]);
    await _pump(tester, tasks, auth: FakeAuth(signedIn: true));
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
    final tasks = FakeTasks([
      _task('t1', 'Lavar a loiça', TaskStatus.todo, createdBy: 'u1'),
    ]);
    await _pump(tester, tasks, auth: FakeAuth(signedIn: true));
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

  testWidgets('mostra zona e prazo na lista', (tester) async {
    final now = DateTime(2026, 12, 1, 10);
    final due = taskDueOn(DateTime(now.year, now.month, now.day + 3));
    await _pump(
      tester,
      FakeTasks([
        _task('t1', 'Loiçar', TaskStatus.todo, zoneId: 'z-k', dueAt: due),
      ]),
      floorplan: FakeFloorplan(
        plan: emptyPlan,
        zones: [kitchenZone, livingZone],
      ),
      auth: FakeAuth(signedIn: true),
      members: FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Ana',
        ),
      ]),
      clock: () => now,
    );
    await tester.pump();
    expect(find.byKey(const Key('task-meta-t1')), findsOneWidget);
    expect(find.textContaining('Cozinha'), findsWidgets);
    expect(find.textContaining('Até ${formatDay(due)}'), findsOneWidget);
  });

  testWidgets('criar com zona mostra a zona na lista', (tester) async {
    final tasks = FakeTasks();
    await _pump(
      tester,
      tasks,
      floorplan: FakeFloorplan(
        plan: emptyPlan,
        zones: [kitchenZone, livingZone],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tasks-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('task-title')), 'Loiçar');
    await tester.tap(find.byKey(const Key('task-zone')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cozinha').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-create-submit')));
    await tester.pumpAndSettle();
    expect(tasks.tasks.single.zoneId, 'z-k');
    expect(find.text('Loiçar'), findsOneWidget);
    expect(find.text('Cozinha'), findsWidgets);
  });

  testWidgets('no detalhe o admin muda a zona da tarefa aberta', (
    tester,
  ) async {
    final tasks = FakeTasks([_task('t1', 'Loiçar', TaskStatus.todo)]);
    await _pump(
      tester,
      tasks,
      floorplan: FakeFloorplan(
        plan: emptyPlan,
        zones: [kitchenZone, livingZone],
      ),
      auth: FakeAuth(signedIn: true),
      members: FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Ana',
        ),
      ]),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-tile-t1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-zone')), findsOneWidget);
    await tester.tap(find.byKey(const Key('task-zone')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cozinha').last);
    await tester.pumpAndSettle();
    expect(tasks.tasks.single.zoneId, 'z-k');
    expect(tasks.calls.any((c) => c.startsWith('update:t1:z-k:')), isTrue);
  });

  testWidgets('tarefa feita não deixa mudar zona nem prazo', (tester) async {
    await _pump(
      tester,
      FakeTasks([_task('t2', 'Varrer', TaskStatus.done, zoneId: 'z-k')]),
      floorplan: FakeFloorplan(plan: emptyPlan, zones: [kitchenZone]),
    );
    await tester.tap(find.byKey(const Key('task-tile-t2')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('task-zone')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('task-zone-readonly')),
        matching: find.text('Cozinha'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('task-due-clear')), findsNothing);
  });

  testWidgets('outra pessoa confirma uma tarefa feita', (tester) async {
    final tasks = FakeTasks([
      _task('t2', 'Varrer', TaskStatus.done, executedBy: 'u2', points: 20),
    ]);
    await _pump(tester, tasks, auth: FakeAuth(signedIn: true));
    await tester.pumpAndSettle();
    expect(find.textContaining('Por confirmar'), findsOneWidget);
    await tester.tap(find.byKey(const Key('task-tile-t2')));
    await tester.pumpAndSettle();
    expect(find.text('20 pontos'), findsOneWidget);
    expect(find.byKey(const Key('task-verify')), findsOneWidget);
    expect(find.byKey(const Key('task-reopen')), findsNothing);
    await tester.tap(find.byKey(const Key('task-verify')));
    await tester.pumpAndSettle();
    expect(tasks.calls, contains('verify:t2'));
    expect(find.byKey(const Key('task-verified')), findsOneWidget);
    expect(find.byKey(const Key('task-verify')), findsNothing);
  });

  testWidgets('quem fez a tarefa não a confirma, mas pode reabrir', (
    tester,
  ) async {
    final tasks = FakeTasks([
      _task('t2', 'Varrer', TaskStatus.done, executedBy: 'u1', createdBy: 'u1'),
    ]);
    await _pump(
      tester,
      tasks,
      auth: FakeAuth(signedIn: true),
      members: FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.member,
          displayName: 'Tu',
        ),
      ]),
    );
    await tester.tap(find.byKey(const Key('task-tile-t2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-verify')), findsNothing);
    expect(find.byKey(const Key('task-reopen')), findsOneWidget);
    await tester.tap(find.byKey(const Key('task-reopen')));
    await tester.pumpAndSettle();
    expect(tasks.calls, contains('reopen:t2'));
    expect(tasks.tasks.single.status, TaskStatus.todo);
    expect(find.byKey(const Key('supply-create')), findsOneWidget);
  });

  testWidgets('um admin não confirma a própria tarefa (B1 / decisão 28)', (
    tester,
  ) async {
    final tasks = FakeTasks([
      _task('t2', 'Varrer', TaskStatus.done, executedBy: 'u1'),
    ]);
    await _pump(
      tester,
      tasks,
      auth: FakeAuth(signedIn: true),
      members: FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Tu',
        ),
      ]),
    );
    await tester.tap(find.byKey(const Key('task-tile-t2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-verify')), findsNothing);
    expect(find.byKey(const Key('task-reopen')), findsOneWidget);
  });

  testWidgets(
    'R-03 / S13: relógio injetável decide Atrasada vs Até à hora exata',
    (tester) async {
      final due = DateTime(2026, 12, 24, 20, 0);
      final repo = FakeTasks([
        _task('t1', 'Limpar forno', TaskStatus.todo, dueAt: due),
      ]);

      // Relógio às 21:00 do mesmo dia -> Atrasada
      await _pump(tester, repo, clock: () => DateTime(2026, 12, 24, 21, 0));
      expect(find.text('Atrasada (24/12/2026)'), findsOneWidget);

      // Relógio às 19:00 do mesmo dia -> Até 24/12/2026
      await _pump(tester, repo, clock: () => DateTime(2026, 12, 24, 19, 0));
      expect(find.text('Até 24/12/2026'), findsOneWidget);
    },
  );

  testWidgets('R-04: cancelar tarefa com confirmação e reabrir cancelada', (
    tester,
  ) async {
    final tasks = FakeTasks([
      _task('t1', 'Arrumar garagem', TaskStatus.todo, createdBy: 'u1'),
    ]);
    await _pump(tester, tasks, auth: FakeAuth(signedIn: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-tile-t1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('task-cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-cancel-confirm')));
    await tester.pumpAndSettle();

    expect(tasks.calls, contains('cancel:t1'));
    expect(tasks.tasks.single.status, TaskStatus.cancelled);
    expect(find.byKey(const Key('task-cancelled-notice')), findsOneWidget);
    expect(find.byKey(const Key('task-reopen-cancelled')), findsOneWidget);

    await tester.tap(find.byKey(const Key('task-reopen-cancelled')));
    await tester.pumpAndSettle();
    expect(tasks.calls, contains('reopen:t1'));
    expect(tasks.tasks.single.status, TaskStatus.todo);
  });

  testWidgets(
    'M5: membro que não criou nem é responsável não vê edição no detalhe',
    (tester) async {
      final tasks = FakeTasks([
        _task(
          't1',
          'Limpar varanda',
          TaskStatus.todo,
          createdBy: 'u2',
          assigneeId: 'u2',
        ),
      ]);
      await _pump(
        tester,
        tasks,
        floorplan: FakeFloorplan(plan: emptyPlan, zones: [kitchenZone]),
        auth: FakeAuth(signedIn: true),
        members: FakeSpaceMembers([
          const SpaceMember(
            userId: 'u1',
            role: SpaceRole.member,
            displayName: 'Bruno',
          ),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-tile-t1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('supply-create')), findsNothing);
      expect(find.byKey(const Key('task-cancel')), findsNothing);
      expect(find.byKey(const Key('task-zone')), findsNothing);
      expect(find.byKey(const Key('task-zone-readonly')), findsOneWidget);
    },
  );

  testWidgets(
    'R-05: começar tarefa, ver Em curso na lista, voltar atrás e concluir de in_progress',
    (tester) async {
      final tasks = FakeTasks([
        _task('t1', 'Aspirar sala', TaskStatus.todo, createdBy: 'u1'),
      ]);
      await _pump(tester, tasks, auth: FakeAuth(signedIn: true));
      await tester.pumpAndSettle();

      // Abrir detalhe e começar
      await tester.tap(find.byKey(const Key('task-tile-t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-start')));
      await tester.pumpAndSettle();
      expect(tasks.calls, contains('start:t1'));
      expect(tasks.tasks.single.status, TaskStatus.inProgress);
      expect(find.byKey(const Key('task-back-to-todo')), findsOneWidget);

      // Voltar à lista e confirmar badge Em curso
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Em curso'), findsOneWidget);

      // Voltar ao detalhe e voltar a por fazer
      await tester.tap(find.byKey(const Key('task-tile-t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-back-to-todo')));
      await tester.pumpAndSettle();
      expect(tasks.tasks.single.status, TaskStatus.todo);

      // Começar outra vez e concluir a partir da lista (in_progress -> done)
      await tester.tap(find.byKey(const Key('task-start')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-check-t1')));
      await tester.pumpAndSettle();
      expect(tasks.calls, contains('done:t1'));
      expect(tasks.tasks.single.status, TaskStatus.done);
    },
  );

  testWidgets(
    'R-06: admin escolhe responsável ao criar, vê na lista e limpa no detalhe',
    (tester) async {
      final tasks = FakeTasks();
      final members = FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Ana',
        ),
        const SpaceMember(
          userId: 'u2',
          role: SpaceRole.member,
          displayName: 'Bruno',
        ),
      ]);
      await _pump(
        tester,
        tasks,
        auth: FakeAuth(signedIn: true),
        members: members,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tasks-create')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('task-title')),
        'Lavar vidros',
      );
      await tester.tap(find.byKey(const Key('task-assignee')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bruno').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-create-submit')));
      await tester.pumpAndSettle();

      expect(tasks.tasks.single.assigneeId, 'u2');
      expect(find.textContaining('Bruno'), findsOneWidget);

      // No detalhe, limpar responsável
      await tester.tap(find.byKey(const Key('task-tile-t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-assignee')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sem responsável').last);
      await tester.pumpAndSettle();
      expect(tasks.tasks.single.assigneeId, isNull);
    },
  );

  testWidgets(
    'R-06: membro comum não vê seletor de responsável e erro RLS é traduzido',
    (tester) async {
      final tasks = FakeTasks([
        _task(
          't1',
          'Varrer',
          TaskStatus.todo,
          createdBy: 'u1',
          assigneeId: 'u2',
        ),
      ]);
      final members = FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.member,
          displayName: 'Ana',
        ),
        const SpaceMember(
          userId: 'u2',
          role: SpaceRole.member,
          displayName: 'Bruno',
        ),
      ]);
      await _pump(
        tester,
        tasks,
        auth: FakeAuth(signedIn: true),
        members: members,
      );
      await tester.pumpAndSettle();

      // Ao criar, membro comum não vê seletor
      await tester.tap(find.byKey(const Key('tasks-create')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('task-assignee')), findsNothing);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      // No detalhe, membro comum só vê leitura
      await tester.tap(find.byKey(const Key('task-tile-t1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('task-assignee')), findsNothing);
      expect(find.byKey(const Key('task-assignee-readonly')), findsOneWidget);
      expect(find.text('Bruno'), findsOneWidget);

      // Erro RLS traduzido ao alterar zona como admin com erro 42501
      await tester.pumpWidget(const SizedBox.shrink());
      final errTasks =
          FakeTasks([_task('t1', 'Varrer', TaskStatus.todo, createdBy: 'u1')])
            ..updateError = const PostgrestException(
              message: 'denied',
              code: '42501',
            );
      await _pump(
        tester,
        errTasks,
        auth: FakeAuth(signedIn: true),
        members: FakeSpaceMembers([
          const SpaceMember(
            userId: 'u1',
            role: SpaceRole.admin,
            displayName: 'Ana',
          ),
          const SpaceMember(
            userId: 'u2',
            role: SpaceRole.member,
            displayName: 'Bruno',
          ),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-tile-t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-assignee')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bruno').last);
      await tester.pumpAndSettle();
      expect(
        find.text('Não tens permissão para fazer esta ação.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'R-07: admin define pontos (0..100) ao criar e no detalhe; membro não vê',
    (tester) async {
      final tasks = FakeTasks();
      final adminMembers = FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Ana',
        ),
      ]);
      await _pump(
        tester,
        tasks,
        auth: FakeAuth(signedIn: true),
        members: adminMembers,
      );
      await tester.pumpAndSettle();

      // Criar com valor inválido (150) trava antes da rede
      await tester.tap(find.byKey(const Key('tasks-create')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('task-title')),
        'Pintar parede',
      );
      await tester.enterText(find.byKey(const Key('task-points-input')), '150');
      await tester.tap(find.byKey(const Key('task-create-submit')));
      await tester.pumpAndSettle();
      expect(tasks.tasks, isEmpty);
      expect(
        find.text('Os pontos têm de ser um número inteiro entre 0 e 100.'),
        findsOneWidget,
      );

      // Corrigir para 35 e criar
      await tester.enterText(find.byKey(const Key('task-points-input')), '35');
      await tester.tap(find.byKey(const Key('task-create-submit')));
      await tester.pumpAndSettle();
      expect(tasks.tasks.single.points, 35);

      // No detalhe, alterar para 60
      await tester.tap(find.byKey(const Key('task-tile-t1')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('task-points-input')), '60');
      await tester.tap(find.byKey(const Key('task-points-save')));
      await tester.pumpAndSettle();
      expect(tasks.tasks.single.points, 60);
      expect(tasks.calls, contains('update-points:t1:60'));

      // Como membro comum, campo não aparece nem ao criar nem no detalhe
      await tester.pumpWidget(const SizedBox.shrink());
      final memberTasks = FakeTasks([
        _task(
          't1',
          'Pintar parede',
          TaskStatus.todo,
          createdBy: 'u1',
          points: 60,
        ),
      ]);
      await _pump(
        tester,
        memberTasks,
        auth: FakeAuth(signedIn: true),
        members: FakeSpaceMembers([
          const SpaceMember(
            userId: 'u1',
            role: SpaceRole.member,
            displayName: 'Bruno',
          ),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tasks-create')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('task-points-input')), findsNothing);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('task-tile-t1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('task-points-input')), findsNothing);
    },
  );

  testWidgets(
    'R-08: detalhe mostra CPE com nomes, Luma e fallback para membro que saiu',
    (tester) async {
      final tasks = FakeTasks([
        _task(
          't1',
          'Limpar cozinha',
          TaskStatus.done,
          conceivedBy: 'u1',
          plannedBy: null,
          executedBy: 'u-ex',
          ruleId: 'r1',
        ),
      ]);
      await _pump(
        tester,
        tasks,
        auth: FakeAuth(signedIn: true),
        members: FakeSpaceMembers([
          const SpaceMember(
            userId: 'u1',
            role: SpaceRole.admin,
            displayName: 'Ana',
          ),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-tile-t1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('task-cpe-section')), findsOneWidget);
      expect(find.text('Conceção: Ana'), findsOneWidget);
      expect(find.text('Planeamento: Luma'), findsOneWidget);
      expect(find.text('Execução: Membro'), findsOneWidget);
    },
  );

  testWidgets(
    'R-09: apagar tarefa com confirmação remove da lista e materiais; erro tratado',
    (tester) async {
      final tasks = FakeTasks([
        _task('t1', 'Limpar sótão', TaskStatus.todo, createdBy: 'u1'),
      ]);
      await tasks.addSupply(taskId: 't1', spaceId: 's1', name: 'Sacos');

      // Primeiro, simular erro ao apagar
      tasks.deleteError = const PostgrestException(
        message: 'denied',
        code: '42501',
      );
      await _pump(tester, tasks, auth: FakeAuth(signedIn: true));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-tile-t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-delete-confirm')));
      await tester.pumpAndSettle();
      expect(
        find.text('Não tens permissão para fazer esta ação.'),
        findsOneWidget,
      );
      expect(tasks.tasks, hasLength(1));

      // Agora sem erro -> apaga e volta à lista
      tasks.deleteError = null;
      await tester.tap(find.byKey(const Key('task-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-delete-confirm')));
      await tester.pumpAndSettle();
      expect(tasks.calls, contains('delete:t1'));
      expect(tasks.tasks, isEmpty);
      expect(tasks.supplies, isEmpty);

      // Membro que não criou não vê o botão apagar
      await tester.pumpWidget(const SizedBox.shrink());
      final other = FakeTasks([
        _task(
          't2',
          'Outra',
          TaskStatus.todo,
          createdBy: 'u2',
          assigneeId: 'u1',
        ),
      ]);
      await _pump(
        tester,
        other,
        auth: FakeAuth(signedIn: true),
        members: FakeSpaceMembers([
          const SpaceMember(
            userId: 'u1',
            role: SpaceRole.member,
            displayName: 'Ana',
          ),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-tile-t2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('task-delete')), findsNothing);
    },
  );

  testWidgets('GB-05: apagar uma tarefa confirmada avisa que os pontos ficam', (
    tester,
  ) async {
    final tasks = FakeTasks([
      _task('t1', 'Confirmada', TaskStatus.done, verified: true),
      _task('t2', 'Por fazer', TaskStatus.todo),
    ]);
    for (final (id, warns) in [('t1', true), ('t2', false)]) {
      await _pump(
        tester,
        tasks,
        auth: FakeAuth(signedIn: true),
        members: FakeSpaceMembers([
          const SpaceMember(
            userId: 'u1',
            role: SpaceRole.admin,
            displayName: 'Ana',
          ),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('task-tile-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-delete')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Os pontos já dados'),
        warns ? findsOneWidget : findsNothing,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
    'R-27: criar despesa a partir do detalhe da tarefa pré-preenche título e liga taskId',
    (tester) async {
      final expenses = FakeExpenseStore();
      final members = FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Ana',
        ),
      ]);
      final tasks = FakeTasks([_task('t-exp', 'Pintar sala', TaskStatus.todo)]);
      await tester.pumpWidget(
        scoped(
          localized(child: const TasksScreen()),
          auth: FakeAuth(signedIn: true),
          tasks: tasks,
          expenses: expenses,
          members: members,
        ),
      );
      final ctx = tester.element(find.byType(TasksScreen));
      await ProviderScope.containerOf(ctx)
          .read(currentSpaceProvider.notifier)
          .select('s1');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('task-tile-t-exp')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-create-expense')));
      await tester.pumpAndSettle();

      expect(find.text('Pintar sala'), findsWidgets);
      await tester.enterText(find.byKey(const Key('expenses-amount')), '20,00');
      await tester.tap(find.byKey(const Key('expenses-create-submit')));
      await tester.pumpAndSettle();

      expect(expenses.items.length, 1);
      expect(expenses.items.single.title, 'Pintar sala');
      expect(expenses.items.single.taskId, 't-exp');
    },
  );

  testWidgets(
    'R-28: filtro inicial (atrasadas) filtra lista, mostra chip e botão para limpar',
    (tester) async {
      final now = DateTime(2026, 12, 24, 15, 0);
      final tasks = FakeTasks([
        _task(
          't-over',
          'Atrasada',
          TaskStatus.todo,
          dueAt: DateTime(2026, 12, 23, 20, 0),
        ),
        _task(
          't-soon',
          'A vencer',
          TaskStatus.todo,
          dueAt: DateTime(2026, 12, 25, 20, 0),
        ),
        _task('t-done', 'Loiça lavada', TaskStatus.done),
      ]);
      await tester.pumpWidget(
        scoped(
          localized(
            child: const TasksScreen(initialFilter: TasksFilter.overdue),
          ),
          auth: FakeAuth(signedIn: true),
          tasks: tasks,
          clock: () => now,
        ),
      );
      final ctx = tester.element(find.byType(TasksScreen));
      await ProviderScope.containerOf(ctx)
          .read(currentSpaceProvider.notifier)
          .select('s1');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('tasks-active-filter')), findsOneWidget);
      expect(find.text('Atrasada'), findsOneWidget);
      expect(find.text('A vencer'), findsNothing);
      expect(find.text('Loiça lavada'), findsNothing);

      await tester.tap(find.byKey(const Key('tasks-clear-filter')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('tasks-active-filter')), findsNothing);
      expect(find.text('A vencer'), findsOneWidget);
      expect(find.text('Loiça lavada'), findsOneWidget);
    },
  );

  testWidgets('W6: criar e concluir tarefa invalidam os dois painéis', (
    tester,
  ) async {
    final tasks = FakeTasks([
      _task('t1', 'Lavar a loiça', TaskStatus.todo, createdBy: 'u1'),
    ]);
    final rpc = FakeDashRpc()
      ..responses['my_dashboard'] = {
        'open_tasks': 1,
        'overdue': 0,
        'my_shopping_needed': 0,
        'points_month': 0,
        'balance_cents': 0,
      }
      ..responses['space_dashboard'] = {
        'open_tasks': 1,
        'overdue': 0,
        'shopping_needed': 0,
        'by_zone': <dynamic>[],
        'points_total': 0,
        'ranking': <dynamic>[],
        'balances': <dynamic>[],
      };
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      scoped(
        localized(child: const TasksScreen()),
        auth: FakeAuth(signedIn: true),
        tasks: tasks,
        floorplan: FakeFloorplan(),
        rpc: rpc,
      ),
    );
    final c = ProviderScope.containerOf(
      tester.element(find.byType(TasksScreen)),
    );
    await c.read(currentSpaceProvider.notifier).select('s1');
    final mySub = c.listen(myDashboardProvider('s1'), (_, _) {});
    final spaceSub = c.listen(spaceDashboardProvider('s1'), (_, _) {});
    addTearDown(mySub.close);
    addTearDown(spaceSub.close);
    await c.read(myDashboardProvider('s1').future);
    await c.read(spaceDashboardProvider('s1').future);
    await tester.pumpAndSettle();

    int count(String fn) => rpc.calls.where((x) => x == '$fn:s1').length;
    expect(count('my_dashboard'), 1);
    expect(count('space_dashboard'), 1);

    // Criar tarefa invalida ambos os painéis
    await tester.tap(find.byKey(const Key('tasks-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('task-title')), 'Aspirar');
    await tester.tap(find.byKey(const Key('task-create-submit')));
    await tester.pumpAndSettle();
    expect(count('my_dashboard'), 2);
    expect(count('space_dashboard'), 2);

    // Concluir tarefa invalida ambos os painéis
    await tester.tap(find.byKey(const Key('task-check-t1')));
    await tester.pumpAndSettle();
    expect(count('my_dashboard'), 3);
    expect(count('space_dashboard'), 3);
  });

  testWidgets('W9: quem não pode concluir vê a caixa desativada', (
    tester,
  ) async {
    final tasks = FakeTasks([
      _task(
        't-other-assignee',
        'Atribuída a Ana',
        TaskStatus.todo,
        createdBy: 'u1',
        assigneeId: 'u2',
      ),
      _task(
        't-other-created',
        'Criada por Ana',
        TaskStatus.todo,
        createdBy: 'u2',
      ),
      _task(
        't-mine-assigned',
        'Atribuída a mim',
        TaskStatus.todo,
        createdBy: 'u2',
        assigneeId: 'u1',
      ),
      _task(
        't-mine-created',
        'Criada por mim',
        TaskStatus.todo,
        createdBy: 'u1',
      ),
    ]);
    final members = FakeSpaceMembers([
      const SpaceMember(
        userId: 'u1',
        role: SpaceRole.member,
        displayName: 'Filipe',
      ),
      const SpaceMember(
        userId: 'u2',
        role: SpaceRole.admin,
        displayName: 'Ana',
      ),
    ]);
    await _pump(
      tester,
      tasks,
      auth: FakeAuth(signedIn: true),
      members: members,
    );
    await tester.pumpAndSettle();

    Checkbox box(String id) =>
        tester.widget<Checkbox>(find.byKey(Key('task-check-$id')));
    expect(box('t-other-assignee').onChanged, isNull);
    expect(box('t-other-created').onChanged, isNull);
    expect(box('t-mine-assigned').onChanged, isNotNull);
    expect(box('t-mine-created').onChanged, isNotNull);
  });
}
