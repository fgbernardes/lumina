import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/features/spaces/invite_screen.dart';

import 'fakes.dart';

Widget _app({
  required bool signedIn,
  required FakeSpaceInvites invites,
  String initial = '/invite/tok-xyz',
}) {
  return scoped(
    MaterialApp.router(
      locale: const Locale('pt', 'PT'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: buildRouter(isLoggedIn: () => signedIn, initial: initial),
    ),
    auth: FakeAuth(signedIn: signedIn),
    invites: invites,
  );
}

void main() {
  testWidgets('com sessão aceita o convite e vai ao painel', (tester) async {
    final invites = FakeSpaceInvites(acceptResult: 's-inv');
    await tester.pumpWidget(_app(signedIn: true, invites: invites));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('invite-accept')));
    await tester.pump();
    await tester.pump();
    expect(invites.calls, contains('accept:tok-xyz'));
    expect(find.text('Painel'), findsOneWidget);
  });

  testWidgets('código inválido mostra erro e não chama o repositório', (
    tester,
  ) async {
    final invites = FakeSpaceInvites();
    await tester.pumpWidget(
      scoped(
        const MaterialApp(
          locale: Locale('pt', 'PT'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: InviteScreen(token: '   '),
        ),
        auth: FakeAuth(signedIn: true),
        invites: invites,
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('invite-accept')));
    await tester.pump();
    expect(find.byKey(const Key('invite-error')), findsOneWidget);
    expect(invites.calls, isEmpty);
  });

  testWidgets('erro do repositório fica no ecrã', (tester) async {
    final invites = FakeSpaceInvites()..acceptError = Exception('nope');
    await tester.pumpWidget(_app(signedIn: true, invites: invites));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('invite-accept')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('invite-error')), findsOneWidget);
    expect(find.text('Painel'), findsNothing);
  });

  testWidgets('R-23 / S14: convite inválido mostra botão Ir para Espaços', (
    tester,
  ) async {
    final invites = FakeSpaceInvites()..acceptError = Exception('nope');
    await tester.pumpWidget(_app(signedIn: true, invites: invites));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('invite-accept')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('invite-error')), findsOneWidget);
    expect(find.byKey(const Key('invite-go-spaces')), findsOneWidget);
    await tester.tap(find.byKey(const Key('invite-go-spaces')));
    await tester.pumpAndSettle();
    expect(find.text('Espaços'), findsOneWidget);
  });
}
