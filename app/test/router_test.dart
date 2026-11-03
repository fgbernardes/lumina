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
);

void main() {
  group('authRedirect', () {
    test('sem sessão manda rotas privadas para /auth', () {
      expect(authRedirect(loggedIn: false, location: '/tasks'), '/auth');
      expect(authRedirect(loggedIn: false, location: '/start'), '/auth');
      expect(authRedirect(loggedIn: false, location: '/auth'), isNull);
      expect(authRedirect(loggedIn: false, location: '/onboarding'), isNull);
    });
    test('com sessão, /auth vai para o arranque', () {
      expect(authRedirect(loggedIn: true, location: '/auth'), '/start');
      expect(authRedirect(loggedIn: true, location: '/luma'), isNull);
    });
  });

  testWidgets('sem sessão mostra o ecrã Entrar', (tester) async {
    await tester.pumpWidget(_app(false, '/expenses'));
    await tester.pumpAndSettle();
    expect(find.text('Entrar no Lumina'), findsOneWidget);
  });

  testWidgets('com sessão abre cada feature', (tester) async {
    const expected = {
      '/spaces': 'Espaços',
      '/members': 'Membros',
      '/floorplan': 'Planta',
      '/tasks': 'Tarefas',
      '/shopping': 'Compras',
      '/expenses': 'Despesas',
      '/dashboard': 'Painel',
      '/luma': 'Luma',
      '/admin-panel': 'Administração',
    };
    for (final e in expected.entries) {
      await tester.pumpWidget(_app(true, e.key));
      await tester.pumpAndSettle();
      expect(find.text(e.value), findsOneWidget, reason: e.key);
    }
  });
}
