import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/current_space_store.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space_invite.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/features/members/members_screen.dart';

import 'fakes.dart';

final _members = [
  const SpaceMember(userId: 'u1', role: SpaceRole.admin, displayName: 'Filipe'),
  const SpaceMember(userId: 'u2', role: SpaceRole.member, displayName: 'Ana'),
];

Future<void> _pump(
  WidgetTester tester, {
  FakeSpaceMembers? members,
  FakeSpaceInvites? invites,
  FakePoints? points,
  bool signedIn = true,
  SpaceRole myRole = SpaceRole.admin,
  String? space = 's1',
}) async {
  var list = members ?? FakeSpaceMembers(_members);
  if (myRole != SpaceRole.admin && members == null) {
    list = FakeSpaceMembers([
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
  }
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    scoped(
      localized(child: const MembersScreen()),
      auth: FakeAuth(signedIn: signedIn),
      members: list,
      invites: invites ?? FakeSpaceInvites(),
      points: points ?? FakePoints(),
    ),
  );
  if (space != null) {
    final c = ProviderScope.containerOf(
      tester.element(find.byType(MembersScreen)),
    );
    await c.read(currentSpaceProvider.notifier).select(space);
  }
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('sem espaço pede para escolher um', (tester) async {
    await _pump(tester, space: null);
    expect(find.text('Ainda não escolheste um espaço.'), findsOneWidget);
    expect(find.byKey(const Key('members-invite')), findsNothing);
  });

  testWidgets('lista membros e o papel', (tester) async {
    await _pump(tester);
    await tester.pump();
    expect(find.byKey(const Key('members-item-u1')), findsOneWidget);
    expect(find.byKey(const Key('members-item-u2')), findsOneWidget);
    expect(find.text('Filipe (tu)'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
    expect(find.text('Membro'), findsOneWidget);
    expect(find.byKey(const Key('members-invite')), findsOneWidget);
  });

  testWidgets('membro comum não cria convites', (tester) async {
    await _pump(tester, myRole: SpaceRole.member);
    await tester.pump();
    expect(find.byKey(const Key('members-invite')), findsNothing);
    expect(find.byKey(const Key('members-invites')), findsNothing);
  });

  testWidgets('admin cria convite e vê o código', (tester) async {
    final invites = FakeSpaceInvites();
    await _pump(tester, invites: invites);
    await tester.tap(find.byKey(const Key('members-invite')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('members-invite-create-confirm')));
    await tester.pumpAndSettle();
    expect(invites.calls, contains('create:s1'));
    expect(find.byKey(const Key('members-invite-token')), findsOneWidget);
    expect(find.text('tok-1'), findsWidgets);
    await tester.tap(find.byKey(const Key('members-invite-done')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('members-invite-inv1')), findsOneWidget);
    expect(find.textContaining('Expira a'), findsOneWidget);
  });

  testWidgets('mostra convite pendente já existente', (tester) async {
    await _pump(
      tester,
      invites: FakeSpaceInvites(
        pending: [
          SpaceInvite(
            id: 'inv9',
            spaceId: 's1',
            token: 'tok-pending',
            role: SpaceRole.member,
            invitedBy: 'u1',
            expiresAt: DateTime(2026, 12, 6, 12),
          ),
        ],
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('members-invites')), findsOneWidget);
    expect(find.text('tok-pending'), findsOneWidget);
  });

  testWidgets('admin muda a visibilidade de um membro', (tester) async {
    final members = FakeSpaceMembers(_members);
    await _pump(tester, members: members);
    await tester.pump();
    expect(find.byKey(const Key('members-see-expenses-u2')), findsOneWidget);
    expect(find.byKey(const Key('members-see-tasks-u2')), findsOneWidget);
    expect(find.byKey(const Key('members-see-expenses-u1')), findsNothing);
    await tester.tap(find.byKey(const Key('members-see-expenses-u2')));
    await tester.pump();
    await tester.pump();
    expect(members.calls, contains('vis:s1:u2:false:true'));
    expect(
      members.members.singleWhere((m) => m.userId == 'u2').canSeeExpenses,
      isFalse,
    );
  });

  testWidgets('membro comum não vê interruptores de visibilidade', (
    tester,
  ) async {
    await _pump(tester, myRole: SpaceRole.member);
    await tester.pump();
    expect(find.byKey(const Key('members-see-expenses-u1')), findsNothing);
    expect(find.byKey(const Key('members-see-tasks-u2')), findsNothing);
    expect(find.byKey(const Key('members-see-expenses-u2')), findsNothing);
    expect(find.byKey(const Key('members-see-tasks-u1')), findsNothing);
    expect(find.byKey(const Key('members-my-ranking')), findsOneWidget);
  });

  testWidgets('R-16: próprio membro ativa e desativa aparecer no ranking', (
    tester,
  ) async {
    final members = FakeSpaceMembers([
      const SpaceMember(
        userId: 'u1',
        role: SpaceRole.member,
        displayName: 'Ana',
      ),
      const SpaceMember(
        userId: 'u2',
        role: SpaceRole.admin,
        displayName: 'Bruno',
      ),
    ]);
    await _pump(tester, members: members);

    final toggle = find.byKey(const Key('members-my-ranking'));
    expect(toggle, findsOneWidget);
    expect(
      find.text('Só quem aceita aparece no ranking do painel do espaço.'),
      findsOneWidget,
    );
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(members.rankingCalls.length, 1);
    expect(members.rankingCalls.single.spaceId, 's1');
    expect(members.rankingCalls.single.show, isTrue);
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
  });

  testWidgets(
    'R-18: só admin ajusta pontos, nota obrigatória, intervalo validado e regista evento',
    (tester) async {
      final points = FakePoints();
      // Membro comum não vê ação
      await _pump(tester, myRole: SpaceRole.member, points: points);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('members-adjust-points-u2')), findsNothing);

      // Admin vê e ajusta pontos
      await _pump(tester, myRole: SpaceRole.admin, points: points);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-adjust-points-u2')));
      await tester.pumpAndSettle();

      // Intervalo inválido (0) e nota vazia
      await tester.enterText(find.byKey(const Key('adjust-points-value')), '0');
      await tester.tap(find.byKey(const Key('adjust-points-save')));
      await tester.pump();
      expect(find.textContaining('entre -10000 e 10000'), findsOneWidget);
      expect(
        find.text('Escreve uma nota para explicar o ajuste.'),
        findsOneWidget,
      );

      // Valor válido e nota preenchida
      await tester.enterText(
        find.byKey(const Key('adjust-points-value')),
        '25',
      );
      await tester.enterText(
        find.byKey(const Key('adjust-points-note')),
        'Limpou o terraço',
      );
      await tester.tap(find.byKey(const Key('adjust-points-save')));
      await tester.pumpAndSettle();

      expect(points.adjustCalls.length, 1);
      expect(points.adjustCalls.single.userId, 'u2');
      expect(points.adjustCalls.single.points, 25);
      expect(points.adjustCalls.single.note, 'Limpou o terraço');
      expect(points.events.single.reason, PointsReason.manualAdjust);
    },
  );

  testWidgets(
    'R-19: sair do espaço avisa se saldo != 0 (S4), trata último admin e limpa espaço',
    (tester) async {
      final members = FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Filipe',
        ),
        const SpaceMember(
          userId: 'u2',
          role: SpaceRole.member,
          displayName: 'Ana',
        ),
      ]);
      final rpc = FakeDashRpc()
        ..responses['my_dashboard'] = {
          'open_tasks': 0,
          'due_soon': 0,
          'overdue': 0,
          'points': 0,
          'balance_cents': -1250,
          'my_shopping_needed': 0,
        };
      members.leaveError = Exception('O espaço precisa de pelo menos um admin');

      final store = MemoryCurrentSpaceStore();
      await tester.pumpWidget(
        scoped(
          localized(child: const MembersScreen()),
          auth: FakeAuth(signedIn: true),
          store: store,
          rpc: rpc,
          members: members,
          invites: FakeSpaceInvites(),
        ),
      );
      final ctx = tester.element(find.byType(MembersScreen));
      await ProviderScope.containerOf(ctx)
          .read(currentSpaceProvider.notifier)
          .select('s1');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('members-leave-space')));
      await tester.tap(find.byKey(const Key('members-leave-space')));
      await tester.pumpAndSettle();

      // Aviso S4 visível para saldo != 0
      expect(
        find.byKey(const Key('members-leave-balance-warning')),
        findsOneWidget,
      );
      expect(find.textContaining('-12,50'), findsOneWidget);

      // Erro de último admin devolve mensagem clara
      await tester.tap(find.byKey(const Key('members-leave-confirm')));
      await tester.pumpAndSettle();
      expect(find.textContaining('último administrador'), findsOneWidget);

      // Agora sem erro -> limpa espaço atual
      members.leaveError = null;
      await tester.tap(find.byKey(const Key('members-leave-space')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-leave-confirm')));
      await tester.pumpAndSettle();

      expect(members.leaveCalls, ['s1', 's1']);
      expect(ProviderScope.containerOf(ctx).read(currentSpaceProvider), isNull);
    },
  );

  testWidgets('sair sem conseguir ver o saldo avisa e deixa tentar de novo', (
    tester,
  ) async {
    final members = FakeSpaceMembers([
      const SpaceMember(
        userId: 'u1',
        role: SpaceRole.admin,
        displayName: 'Ana',
      ),
      const SpaceMember(
        userId: 'u2',
        role: SpaceRole.admin,
        displayName: 'Rui',
      ),
    ]);
    final rpc = FakeDashRpc()
      ..errors['my_dashboard'] = TimeoutException('sem rede');
    await tester.pumpWidget(
      scoped(
        localized(child: const MembersScreen()),
        auth: FakeAuth(signedIn: true),
        store: MemoryCurrentSpaceStore(),
        rpc: rpc,
        members: members,
        invites: FakeSpaceInvites(),
      ),
    );
    await ProviderScope.containerOf(tester.element(find.byType(MembersScreen)))
        .read(currentSpaceProvider.notifier)
        .select('s1');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('members-leave-space')));
    await tester.tap(find.byKey(const Key('members-leave-space')));
    await tester.pumpAndSettle();

    const unknown = Key('members-leave-balance-unknown');
    const warning = Key('members-leave-balance-warning');
    const retry = Key('members-leave-balance-retry');
    expect(find.byKey(unknown), findsOneWidget);
    expect(find.byKey(warning), findsNothing);

    // Ainda sem rede: continua a avisar.
    await tester.tap(find.byKey(retry));
    await tester.pumpAndSettle();
    expect(find.byKey(unknown), findsOneWidget);

    // A rede volta: mostra a dívida em vez do aviso.
    rpc.errors.clear();
    rpc.responses['my_dashboard'] = {
      'open_tasks': 0,
      'overdue': 0,
      'my_shopping_needed': 0,
      'points_month': 0,
      'balance_cents': -1250,
    };
    await tester.tap(find.byKey(retry));
    await tester.pumpAndSettle();
    expect(find.byKey(unknown), findsNothing);
    expect(find.byKey(warning), findsOneWidget);
    expect(members.leaveCalls, isEmpty);
    await tester.tap(find.byKey(const Key('members-leave-confirm')));
    await tester.pumpAndSettle();
    expect(members.leaveCalls, ['s1']);
  });

  testWidgets(
    'R-20: admin promove, despromove, remove membro e protege owner (S3)',
    (tester) async {
      final members = FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Filipe',
          relationship: 'resident',
        ),
        const SpaceMember(
          userId: 'u-owner',
          role: SpaceRole.admin,
          displayName: 'Dono',
          relationship: 'owner',
        ),
        const SpaceMember(
          userId: 'u2',
          role: SpaceRole.member,
          displayName: 'Ana',
        ),
      ]);
      await _pump(tester, members: members);
      await tester.pumpAndSettle();

      // Owner protegido: sem menu de despromoção/remoção
      expect(find.byKey(const Key('members-actions-u-owner')), findsNothing);
      expect(find.textContaining('Dono'), findsWidgets);

      // Promover Ana a admin
      await tester.tap(find.byKey(const Key('members-actions-u2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-promote-u2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-role-confirm')));
      await tester.pumpAndSettle();
      expect(members.roleCalls.single.userId, 'u2');
      expect(members.roleCalls.single.role, SpaceRole.admin);

      // Despromover Ana a membro
      await tester.tap(find.byKey(const Key('members-actions-u2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-demote-u2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-role-confirm')));
      await tester.pumpAndSettle();
      expect(members.roleCalls.last.role, SpaceRole.member);

      // Remover Ana
      await tester.tap(find.byKey(const Key('members-actions-u2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-remove-u2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-remove-confirm')));
      await tester.pumpAndSettle();
      expect(members.removeCalls.single.userId, 'u2');
      expect(find.byKey(const Key('members-item-u2')), findsNothing);
    },
  );

  testWidgets(
    'R-23: escolher papel admin ao criar convite, ver papel na lista e revogar',
    (tester) async {
      final invites = FakeSpaceInvites();
      await _pump(tester, invites: invites);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('members-invite')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Admin').last);
      await tester.pump();
      await tester.tap(find.byKey(const Key('members-invite-create-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-invite-done')));
      await tester.pumpAndSettle();

      expect(invites.pending.single.role, SpaceRole.admin);
      expect(find.textContaining('Admin · Expira a'), findsOneWidget);

      await tester.tap(find.byKey(const Key('members-invite-revoke-inv1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-invite-revoke-confirm')));
      await tester.pumpAndSettle();

      expect(invites.calls, contains('revoke:s1:inv1'));
      expect(find.byKey(const Key('members-invite-inv1')), findsNothing);
      await expectLater(invites.accept('tok-1'), throwsStateError);
    },
  );

  const ownerMembers = [
    SpaceMember(
      userId: 'u1',
      role: SpaceRole.admin,
      displayName: 'Filipe',
      relationship: 'owner',
    ),
    SpaceMember(
      userId: 'u2',
      role: SpaceRole.member,
      displayName: 'Ana',
      relationship: 'tenant',
    ),
    SpaceMember(
      userId: 'u3',
      role: SpaceRole.admin,
      displayName: 'Bruno',
      relationship: 'other',
    ),
  ];

  testWidgets('R-56: owner vê «Passar posse» nos outros membros e não em si', (
    tester,
  ) async {
    await _pump(tester, members: FakeSpaceMembers(ownerMembers));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('members-actions-u1')), findsNothing);
    await tester.tap(find.byKey(const Key('members-actions-u2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('members-transfer-u2')), findsOneWidget);
    expect(find.text('Passar posse'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('members-actions-u3')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('members-transfer-u3')), findsOneWidget);
  });

  testWidgets('R-56: admin que não é owner não vê «Passar posse»', (
    tester,
  ) async {
    await _pump(
      tester,
      members: FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.admin,
          displayName: 'Filipe',
          relationship: 'other',
        ),
        const SpaceMember(
          userId: 'u-owner',
          role: SpaceRole.admin,
          displayName: 'Dono',
          relationship: 'owner',
        ),
        const SpaceMember(
          userId: 'u2',
          role: SpaceRole.member,
          displayName: 'Ana',
        ),
      ]),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('members-actions-u2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('members-promote-u2')), findsOneWidget);
    expect(find.byKey(const Key('members-transfer-u2')), findsNothing);
    expect(find.text('Passar posse'), findsNothing);
  });

  testWidgets('R-56: membro comum não vê ações nem «Passar posse»', (
    tester,
  ) async {
    await _pump(
      tester,
      myRole: SpaceRole.member,
      members: FakeSpaceMembers([
        const SpaceMember(
          userId: 'u1',
          role: SpaceRole.member,
          displayName: 'Filipe',
        ),
        const SpaceMember(
          userId: 'u2',
          role: SpaceRole.admin,
          displayName: 'Ana',
          relationship: 'owner',
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('members-actions-u2')), findsNothing);
    expect(find.text('Passar posse'), findsNothing);
  });

  testWidgets('R-56: cancelar a confirmação não passa a posse', (tester) async {
    final members = FakeSpaceMembers(ownerMembers);
    await _pump(tester, members: members);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('members-actions-u2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('members-transfer-u2')));
    await tester.pumpAndSettle();

    expect(find.text('Passar a posse do espaço?'), findsOneWidget);
    expect(
      find.text(
        'Ana passa a ser dono deste espaço e fica administrador. '
        'Deixas de ser o dono, mas continuas administrador.',
      ),
      findsOneWidget,
    );
    final cancel = find.byKey(const Key('members-transfer-cancel'));
    expect(tester.getSize(cancel).height, greaterThanOrEqualTo(48));
    final confirm = find.byKey(const Key('members-transfer-confirm'));
    expect(tester.getSize(confirm).height, greaterThanOrEqualTo(48));

    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(members.transferCalls, isEmpty);
    expect(find.text('Passar a posse do espaço?'), findsNothing);
  });

  testWidgets('R-56: confirmar passa a posse e atualiza a lista', (
    tester,
  ) async {
    final members = FakeSpaceMembers(ownerMembers);
    await _pump(tester, members: members);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('members-actions-u2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('members-transfer-u2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('members-transfer-confirm')));
    await tester.pumpAndSettle();

    expect(members.transferCalls.single.spaceId, 's1');
    expect(members.transferCalls.single.newOwnerUserId, 'u2');
    expect(find.text('Posse passada.'), findsOneWidget);
    // Ana passa a aparecer como dona e o antigo owner deixa de o ser
    expect(
      find.descendant(
        of: find.byKey(const Key('members-item-u2')),
        matching: find.text('Admin · Dono'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('members-item-u1')),
        matching: find.text('Admin · Dono'),
      ),
      findsNothing,
    );
    // Já não é owner: deixa de ver «Passar posse»
    await tester.tap(find.byKey(const Key('members-actions-u3')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('members-transfer-u3')), findsNothing);
  });

  testWidgets('R-56: erro na passagem de posse mostra mensagem amigável', (
    tester,
  ) async {
    final members = FakeSpaceMembers(ownerMembers)
      ..transferError = Exception('SocketException: Failed host lookup');
    await _pump(tester, members: members);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('members-actions-u3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('members-transfer-u3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('members-transfer-confirm')));
    await tester.pumpAndSettle();

    expect(members.transferCalls.single.newOwnerUserId, 'u3');
    expect(find.text('Posse passada.'), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
  });

  // J3: o dono que tenta sair
  Future<void> pumpOwnerLeave(
    WidgetTester tester,
    FakeSpaceMembers members,
  ) async {
    await _pump(tester, members: members);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('members-leave-space')));
    await tester.tap(find.byKey(const Key('members-leave-space')));
    await tester.pumpAndSettle();
  }

  const ownerLeaveMessage =
      'És o dono deste espaço. Passa a posse a outro membro antes de saíres, ou apaga o espaço.';

  testWidgets('Dono com outro admin: a mensagem fala em passar a posse', (
    tester,
  ) async {
    final members = FakeSpaceMembers(ownerMembers);
    await pumpOwnerLeave(tester, members);
    expect(find.text(ownerLeaveMessage), findsOneWidget);
    expect(find.byKey(const Key('members-leave-confirm')), findsNothing);
    expect(find.textContaining('Promove'), findsNothing);
    expect(members.leaveCalls, isEmpty);

    // O botão leva à passagem de posse: escolhe-se a pessoa e confirma-se.
    await tester.tap(find.byKey(const Key('members-leave-owner-transfer')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('members-leave-owner-pick-u3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('members-transfer-confirm')));
    await tester.pumpAndSettle();
    expect(members.transferCalls.single.newOwnerUserId, 'u3');
    expect(members.leaveCalls, isEmpty);
  });

  testWidgets('Dono único admin: a mensagem fala em passar a posse', (
    tester,
  ) async {
    final members = FakeSpaceMembers([ownerMembers[0], ownerMembers[1]]);
    await pumpOwnerLeave(tester, members);
    expect(find.text(ownerLeaveMessage), findsOneWidget);
    expect(find.byKey(const Key('members-leave-confirm')), findsNothing);
    expect(find.textContaining('último administrador'), findsNothing);
    expect(members.leaveCalls, isEmpty);

    // Só há outro membro: vai direto à confirmação da passagem de posse.
    await tester.tap(find.byKey(const Key('members-leave-owner-transfer')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('members-transfer-body')), findsOneWidget);
    await tester.tap(find.byKey(const Key('members-transfer-confirm')));
    await tester.pumpAndSettle();
    expect(members.transferCalls.single.newOwnerUserId, 'u2');
    expect(members.leaveCalls, isEmpty);
  });

  testWidgets(
    'W8: botão Convidar fica bloqueado durante a gravação sem duplicar',
    (tester) async {
      final gate = Completer<void>();
      final invites = FakeSpaceInvites()..createGate = gate;
      await _pump(tester, invites: invites);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('members-invite')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-invite-create-confirm')));
      await tester.pump();

      final button = tester.widget<IconButton>(
        find.byKey(const Key('members-invite')),
      );
      expect(button.onPressed, isNull);
      await tester.tap(
        find.byKey(const Key('members-invite')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(invites.calls.where((c) => c == 'create:s1').length, 1);

      gate.complete();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('members-invite-done')));
      await tester.pumpAndSettle();
      expect(invites.calls.where((c) => c == 'create:s1').length, 1);
      final after = tester.widget<IconButton>(
        find.byKey(const Key('members-invite')),
      );
      expect(after.onPressed, isNotNull);
    },
  );

  testWidgets('W12: onRefresh com erro não deixa exceção por tratar', (
    tester,
  ) async {
    final members = FakeSpaceMembers(_members);
    await _pump(tester, members: members);
    await tester.pumpAndSettle();
    members.listError = Exception('SocketException: sem rede');
    final indicator = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator),
    );
    await indicator.onRefresh();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
