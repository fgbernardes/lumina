import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/domain/models/enums.dart';

import 'hardening_support.dart';

/// Primeiro uso: um espaço novo diz sempre qual é o passo seguinte.
void main() {
  Future<AuditHousehold> open(
    WidgetTester tester,
    String route, {
    SpaceRole role = SpaceRole.admin,
    bool full = false,
    void Function(AuditHousehold home)? set,
  }) async {
    final home = AuditHousehold(full: full, role: role);
    set?.call(home);
    await openLumina(tester, home, size: commonPhone, route: route);
    return home;
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('criar um espaço abre logo o painel dele', (tester) async {
    await open(tester, AppRoutes.spaces);
    await tapKey(tester, 'space-create');
    await tester.enterText(find.byKey(const Key('space-name')), 'Praia');
    await tapKey(tester, 'space-create-submit');
    expect(find.byKey(const Key('my-all-clear')), findsOneWidget);
    expect(find.byKey(const Key('space-create')), findsNothing);
  });

  testWidgets('espaço vazio: quem é admin cria a planta ou convida', (
    tester,
  ) async {
    await open(tester, AppRoutes.dashboard);
    await openTab(tester, 'O nosso espaço');
    expect(find.byKey(const Key('zones-empty')), findsOneWidget);
    await tapKey(tester, 'zones-empty-floorplan');
    expect(find.text('Ainda não há planta neste espaço.'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapKey(tester, 'zones-empty-invite');
    expect(find.byKey(const Key('members-invite')), findsOneWidget);
  });

  testWidgets('espaço vazio: quem não é admin só vê o que esperar', (
    tester,
  ) async {
    await open(tester, AppRoutes.dashboard, role: SpaceRole.member);
    await openTab(tester, 'O nosso espaço');
    expect(find.byKey(const Key('zones-empty')), findsOneWidget);
    expect(find.byKey(const Key('zones-empty-floorplan')), findsNothing);
    expect(find.byKey(const Key('zones-empty-invite')), findsNothing);
  });

  testWidgets('Luma sem regras: os dois separadores levam à primeira', (
    tester,
  ) async {
    await open(tester, AppRoutes.luma);
    await tapKey(tester, 'luma-empty-add-rule');
    expect(find.byKey(const Key('luma-rule-title')), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tapKey(tester, 'luma-rules-empty-add');
    expect(find.byKey(const Key('luma-rule-title')), findsOneWidget);
  });

  testWidgets('Luma com regras mas sem propostas: basta pedir uma', (
    tester,
  ) async {
    await open(
      tester,
      AppRoutes.luma,
      full: true,
      set: (home) => home.luma.proposals.clear(),
    );
    expect(find.text('Escolhe o período e pede uma à Luma.'), findsOneWidget);
    expect(find.byKey(const Key('luma-empty-add-rule')), findsNothing);
  });

  testWidgets('«Tenho um convite» lê-se com e sem espaços', (tester) async {
    for (final full in [false, true]) {
      await tester.pumpWidget(const SizedBox());
      await open(
        tester,
        AppRoutes.spaces,
        full: full,
        set: (home) {
          if (!full) home.spaces.spaces = [];
        },
      );
      expect(find.text('Tenho um convite'), findsOneWidget);
      await tapKey(tester, 'space-accept-invite');
      expect(find.byKey(const Key('space-accept-token')), findsOneWidget);
    }
  });

  group('convite', () {
    const route = '${AppRoutes.invite}/codigo-secreto';

    testWidgets('mostra o espaço e nunca o código', (tester) async {
      await open(
        tester,
        route,
        set: (home) => home.invites.invitedTo = 'Casa da Ana',
      );
      expect(
        find.text('Tens um convite para o espaço «Casa da Ana».'),
        findsOneWidget,
      );
      expect(find.textContaining('codigo-secreto'), findsNothing);
    });

    testWidgets('se o servidor não disser o nome, fica o texto neutro', (
      tester,
    ) async {
      for (final error in [null, StateError('função por criar')]) {
        await tester.pumpWidget(const SizedBox());
        await open(
          tester,
          route,
          set: (home) => home.invites.spaceNameError = error,
        );
        expect(find.byKey(const Key('invite-space-name')), findsNothing);
        expect(
          find.text('Aceita este convite para entrares no espaço.'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('invite-accept')), findsOneWidget);
      }
    });

    testWidgets('sem sessão nem sequer pergunta o nome', (tester) async {
      await open(
        tester,
        route,
        set: (home) {
          home.auth.signedIn = false;
          home.invites.invitedTo = 'Casa da Ana';
        },
      );
      expect(find.textContaining('Casa da Ana'), findsNothing);
      expect(find.byKey(const Key('invite-login')), findsOneWidget);
    });
  });
}
