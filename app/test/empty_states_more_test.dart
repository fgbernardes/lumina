import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/theme/lumina_widgets.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/floorplan.dart';
import 'package:lumina/domain/models/luma.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/features/dashboard/dashboard_screen.dart';
import 'package:lumina/features/floorplan/floorplan_screen.dart';
import 'package:lumina/features/luma/luma_screen.dart';
import 'package:lumina/features/members/members_screen.dart';
import 'package:lumina/features/spaces/invite_screen.dart';

import 'fakes.dart';

class _SlowMembers extends FakeSpaceMembers {
  _SlowMembers(this.completer);
  final Completer<List<SpaceMember>> completer;

  @override
  Future<List<SpaceMember>> listForSpace(String spaceId) => completer.future;
}

class _FlakyMembers extends FakeSpaceMembers {
  int attempts = 0;

  @override
  Future<List<SpaceMember>> listForSpace(String spaceId) async {
    attempts += 1;
    if (attempts == 1) throw Exception('boom');
    return const <SpaceMember>[];
  }
}

class _SlowFloorplan extends FakeFloorplan {
  _SlowFloorplan(this.completer);
  final Completer<Floorplan?> completer;

  @override
  Future<Floorplan?> getForSpace(String spaceId) => completer.future;
}

class _FlakyFloorplan extends FakeFloorplan {
  int attempts = 0;

  @override
  Future<Floorplan?> getForSpace(String spaceId) async {
    attempts += 1;
    if (attempts == 1) throw Exception('boom');
    return null;
  }
}

class _SlowLuma extends FakeLumaStore {
  _SlowLuma(this.completer);
  final Completer<List<LumaProposal>> completer;

  @override
  Future<List<LumaProposal>> listProposals(String spaceId) => completer.future;
}

class _FlakyLuma extends FakeLumaStore {
  int attempts = 0;

  @override
  Future<List<LumaProposal>> listProposals(String spaceId) async {
    attempts += 1;
    if (attempts == 1) throw Exception('boom');
    return const <LumaProposal>[];
  }
}

class _FlakyInvites extends FakeSpaceInvites {
  int attempts = 0;

  @override
  Future<String> accept(String token) async {
    attempts += 1;
    throw Exception('invalid');
  }
}

Future<void> _selectSpace(WidgetTester tester, Type screenType) async {
  final c = ProviderScope.containerOf(tester.element(find.byType(screenType)));
  await c.read(currentSpaceProvider.notifier).select('s1');
  await tester.pump();
}

void main() {
  final admin = [
    const SpaceMember(
      userId: 'u1',
      role: SpaceRole.admin,
      displayName: 'Filipe',
    ),
  ];

  group('R-35: estados de carregamento, vazio e erro (membros, planta, Luma, painéis, convites)', () {
    testWidgets('Membros: carregamento, vazio e erro com tentar outra vez', (
      tester,
    ) async {
      final completer = Completer<List<SpaceMember>>();
      await tester.pumpWidget(
        scoped(
          localized(child: const MembersScreen()),
          auth: FakeAuth(signedIn: true),
          members: _SlowMembers(completer),
        ),
      );
      await _selectSpace(tester, MembersScreen);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      completer.complete(const <SpaceMember>[]);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('members-empty')), findsOneWidget);

      final flaky = _FlakyMembers();
      await tester.pumpWidget(
        scoped(
          localized(child: const MembersScreen()),
          auth: FakeAuth(signedIn: true),
          members: flaky,
        ),
      );
      await _selectSpace(tester, MembersScreen);
      await tester.pumpAndSettle();
      expect(find.text('Não deu para carregar os membros.'), findsOneWidget);
      await tester.tap(find.text('Tentar outra vez'));
      await tester.pumpAndSettle();
      expect(flaky.attempts, 2);
      expect(find.byKey(const Key('members-empty')), findsOneWidget);
    });

    testWidgets('Planta: carregamento, vazio e erro com tentar outra vez', (
      tester,
    ) async {
      final completer = Completer<Floorplan?>();
      await tester.pumpWidget(
        scoped(
          localized(child: const FloorplanScreen()),
          auth: FakeAuth(signedIn: true),
          members: FakeSpaceMembers(admin),
          floorplan: _SlowFloorplan(completer),
        ),
      );
      await _selectSpace(tester, FloorplanScreen);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      completer.complete(null);
      await tester.pumpAndSettle();
      expect(find.text('Ainda não há planta neste espaço.'), findsOneWidget);

      final flaky = _FlakyFloorplan();
      await tester.pumpWidget(
        scoped(
          localized(child: const FloorplanScreen()),
          auth: FakeAuth(signedIn: true),
          members: FakeSpaceMembers(admin),
          floorplan: flaky,
        ),
      );
      await _selectSpace(tester, FloorplanScreen);
      await tester.pumpAndSettle();
      expect(find.text('Não deu para carregar a planta.'), findsOneWidget);
      await tester.tap(find.text('Tentar outra vez'));
      await tester.pumpAndSettle();
      expect(flaky.attempts, 2);
      expect(find.text('Ainda não há planta neste espaço.'), findsOneWidget);
    });

    testWidgets('Luma: carregamento, vazio e erro com tentar outra vez', (
      tester,
    ) async {
      final completer = Completer<List<LumaProposal>>();
      await tester.pumpWidget(
        scoped(
          localized(child: const LumaScreen()),
          auth: FakeAuth(signedIn: true),
          members: FakeSpaceMembers(admin),
          luma: _SlowLuma(completer),
        ),
      );
      await _selectSpace(tester, LumaScreen);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      completer.complete(const <LumaProposal>[]);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('luma-empty')), findsOneWidget);

      final flaky = _FlakyLuma();
      await tester.pumpWidget(
        KeyedSubtree(
          key: UniqueKey(),
          child: scoped(
            localized(child: const LumaScreen()),
            auth: FakeAuth(signedIn: true),
            members: FakeSpaceMembers(admin),
            luma: flaky,
          ),
        ),
      );
      await _selectSpace(tester, LumaScreen);
      await tester.pumpAndSettle();
      expect(find.text('Não deu para carregar as propostas.'), findsOneWidget);
      await tester.tap(find.text('Tentar outra vez'));
      await tester.pumpAndSettle();
      expect(flaky.attempts, 2);
      expect(find.byKey(const Key('luma-empty')), findsOneWidget);
    });

    testWidgets('Painel: carregamento e erro com tentar outra vez', (
      tester,
    ) async {
      final rpc = FakeDashRpc()..gate = Completer<void>();
      await tester.pumpWidget(
        scoped(
          localized(child: const DashboardScreen()),
          auth: FakeAuth(signedIn: true),
          rpc: rpc,
        ),
      );
      await _selectSpace(tester, DashboardScreen);
      expect(find.byType(LuminaSkeletonList), findsOneWidget);
      rpc.errors['my_dashboard'] = Exception('boom');
      rpc.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Não deu para carregar o painel.'), findsOneWidget);
      expect(find.text('Tentar outra vez'), findsOneWidget);
    });

    testWidgets(
      'Convite: código inválido e erro mostram mensagem e permitem tentar',
      (tester) async {
        await tester.pumpWidget(
          scoped(
            localized(child: const InviteScreen(token: 'curto')),
            auth: FakeAuth(signedIn: true),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('invite-accept')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('invite-error')), findsOneWidget);
        expect(find.byKey(const Key('invite-go-spaces')), findsOneWidget);

        final flaky = _FlakyInvites();
        await tester.pumpWidget(
          scoped(
            localized(child: const InviteScreen(token: 'abcd1234efgh5678')),
            auth: FakeAuth(signedIn: true),
            invites: flaky,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('invite-accept')));
        await tester.pumpAndSettle();
        expect(flaky.attempts, 1);
        expect(find.byKey(const Key('invite-error')), findsOneWidget);
        await tester.tap(find.byKey(const Key('invite-accept')));
        await tester.pumpAndSettle();
        expect(flaky.attempts, 2);
      },
    );
  });
}
