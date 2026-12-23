import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/router/app_router.dart';

import 'fakes.dart';

Widget _app(bool loggedIn, String initial) => scoped(
  MaterialApp.router(
    locale: const Locale('pt', 'PT'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    routerConfig: buildRouter(isLoggedIn: () => loggedIn, initial: initial),
  ),
  auth: FakeAuth(signedIn: loggedIn),
);

void main() {
  group('authRedirect', () {
    test('sem sessão manda rotas privadas para /auth', () {
      expect(authRedirect(loggedIn: false, location: '/tasks'), '/auth');
      expect(authRedirect(loggedIn: false, location: '/start'), '/auth');
      expect(authRedirect(loggedIn: false, location: '/auth'), isNull);
    });

    test(
      'ADR-032 e ADR-033: /onboarding e /admin-panel redirecionam na 1.0',
      () {
        expect(authRedirect(loggedIn: false, location: '/onboarding'), '/auth');
        expect(authRedirect(loggedIn: true, location: '/onboarding'), '/start');
        expect(
          authRedirect(loggedIn: false, location: '/admin-panel'),
          '/auth',
        );
        expect(
          authRedirect(loggedIn: true, location: '/admin-panel'),
          '/start',
        );
      },
    );

    test('com sessão, /auth vai para o arranque', () {
      expect(authRedirect(loggedIn: true, location: '/auth'), '/start');
      expect(authRedirect(loggedIn: true, location: '/luma'), isNull);
    });

    test('deep link de convite reescreve-se para /invite/<código>', () {
      final uri = Uri.parse('com.culturagratis.lumina://invite/tok-xyz');
      expect(
        authRedirect(loggedIn: false, location: '/tok-xyz', uri: uri),
        '/invite/tok-xyz',
      );
      expect(
        authRedirect(loggedIn: true, location: '/tok-xyz', uri: uri),
        '/invite/tok-xyz',
      );
      expect(
        authRedirect(loggedIn: false, location: '/invite/tok-xyz'),
        isNull,
      );
    });

    test('depois de entrar, /auth?from=/invite/... volta ao convite', () {
      expect(
        authRedirect(
          loggedIn: true,
          location: '/auth',
          uri: Uri.parse(
            '/auth?from=${Uri.encodeComponent('/invite/tok-xyz')}',
          ),
        ),
        '/invite/tok-xyz',
      );
      expect(authRedirect(loggedIn: true, location: '/auth'), '/start');
    });
  });

  testWidgets('sem sessão mostra o ecrã Entrar', (tester) async {
    await tester.pumpWidget(_app(false, '/expenses'));
    await tester.pumpAndSettle();
    expect(find.text('Entrar na Lumina'), findsOneWidget);
  });

  testWidgets('com sessão abre cada feature da 1.0', (tester) async {
    const expected = {
      '/spaces': 'Espaços',
      '/members': 'Membros',
      '/floorplan': 'Planta',
      '/tasks': 'Tarefas',
      '/shopping': 'Compras',
      '/expenses': 'Despesas',
      '/dashboard': 'Painel',
      '/luma': 'Luma',
      '/privacy': 'Os teus dados',
    };
    for (final e in expected.entries) {
      await tester.pumpWidget(_app(true, e.key));
      await tester.pumpAndSettle();
      expect(find.text(e.value), findsAtLeastNWidgets(1), reason: e.key);
    }
  });

  testWidgets('sem sessão, /invite mostra o pedido para entrar', (
    tester,
  ) async {
    await tester.pumpWidget(_app(false, '/invite/tok-xyz'));
    await tester.pumpAndSettle();
    expect(find.text('Convite para um espaço'), findsOneWidget);
    expect(find.byKey(const Key('invite-login')), findsOneWidget);
    expect(find.text('Entrar na Lumina'), findsNothing);
  });

  testWidgets('com sessão, /invite mostra aceitar convite', (tester) async {
    await tester.pumpWidget(_app(true, '/invite/tok-xyz'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('invite-accept')), findsOneWidget);
    expect(find.byKey(const Key('invite-token')), findsOneWidget);
    expect(find.text('tok-xyz'), findsOneWidget);
  });
}
