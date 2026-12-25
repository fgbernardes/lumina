import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/current_space_store.dart';
import 'package:lumina/data/repositories/providers.dart';

import 'fakes.dart';

const _noSpace = 'Ainda não escolheste um espaço.';

/// Abre a app diretamente em [location], como um F5 na Web.
Future<ProviderContainer> _open(
  WidgetTester tester,
  String location, {
  required FakeAuth auth,
  required FakeSpaces spaces,
  required MemoryCurrentSpaceStore store,
}) async {
  final refresh = StreamListenable(auth.authChanges());
  addTearDown(refresh.dispose);
  await tester.pumpWidget(
    scoped(
      MaterialApp.router(
        locale: const Locale('pt', 'PT'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: buildRouter(
          isLoggedIn: () => auth.isSignedIn,
          isPasswordRecovery: () => auth.isPasswordRecovery,
          initial: location,
          refreshListenable: refresh,
        ),
      ),
      auth: auth,
      spaces: spaces,
      store: store,
    ),
  );
  await tester.pump();
  return ProviderScope.containerOf(tester.element(find.byType(Navigator)));
}

void main() {
  group('F5: abrir uma rota diretamente', () {
    for (final route in [AppRoutes.tasks, AppRoutes.luma, AppRoutes.members]) {
      testWidgets('$route repõe o espaço gravado sem navegar', (tester) async {
        final spaces = FakeSpaces([casa]);
        final c = await _open(
          tester,
          route,
          auth: FakeAuth(signedIn: true),
          spaces: spaces,
          store: MemoryCurrentSpaceStore()..values['u1'] = 's1',
        );
        await tester.pumpAndSettle();
        expect(c.read(currentSpaceProvider), 's1');
        expect(find.text(_noSpace), findsNothing);
        expect(find.text('Painel'), findsNothing);
      });
    }

    testWidgets('quem já não é membro não recupera o espaço', (tester) async {
      final store = MemoryCurrentSpaceStore()..values['u1'] = 's9';
      final c = await _open(
        tester,
        AppRoutes.tasks,
        auth: FakeAuth(signedIn: true),
        spaces: FakeSpaces([casa]),
        store: store,
      );
      await tester.pumpAndSettle();
      expect(c.read(currentSpaceProvider), isNull);
      expect(store.values, isEmpty);
      expect(find.text(_noSpace), findsOneWidget);
    });

    testWidgets('sem rede mantém o gravado e não insiste', (tester) async {
      final store = MemoryCurrentSpaceStore()..values['u1'] = 's1';
      final spaces = FakeSpaces([casa])..listError = Exception('rede');
      await _open(
        tester,
        AppRoutes.tasks,
        auth: FakeAuth(signedIn: true),
        spaces: spaces,
        store: store,
      );
      await tester.pumpAndSettle();
      expect(store.values, {'u1': 's1'});
      expect(spaces.listCalls, 1);
      expect(find.text(_noSpace), findsOneWidget);
    });

    testWidgets('uma escolha durante a reposição não é substituída', (
      tester,
    ) async {
      final store = MemoryCurrentSpaceStore()..values['u1'] = 's1';
      final spaces = FakeSpaces([casa, garagem])..gate = Completer<void>();
      final c = await _open(
        tester,
        AppRoutes.tasks,
        auth: FakeAuth(signedIn: true),
        spaces: spaces,
        store: store,
      );
      expect(spaces.listCalls, 1);
      await c.read(currentSpaceProvider.notifier).select('s2');
      spaces.gate!.complete();
      await tester.pumpAndSettle();
      expect(c.read(currentSpaceProvider), 's2');
      expect(store.values, {'u1': 's2'});
    });

    testWidgets('sair durante a reposição não volta a repor', (tester) async {
      final store = MemoryCurrentSpaceStore()..values['u1'] = 's1';
      final auth = FakeAuth(signedIn: true);
      final spaces = FakeSpaces([casa])..gate = Completer<void>();
      final c = await _open(
        tester,
        AppRoutes.tasks,
        auth: auth,
        spaces: spaces,
        store: store,
      );
      await c.read(currentSpaceProvider.notifier).select(null);
      await auth.signOut();
      spaces.gate!.complete();
      await tester.pumpAndSettle();
      expect(c.read(currentSpaceProvider), isNull);
      expect(store.values, isEmpty);
    });

    testWidgets('/invite e /reset-password não repõem o espaço', (
      tester,
    ) async {
      for (final route in ['/invite/abc', AppRoutes.resetPassword]) {
        await tester.pumpWidget(const SizedBox());
        final spaces = FakeSpaces([casa]);
        await _open(
          tester,
          route,
          auth: FakeAuth(
            signedIn: true,
            passwordRecovery: route == AppRoutes.resetPassword,
          ),
          spaces: spaces,
          store: MemoryCurrentSpaceStore()..values['u1'] = 's1',
        );
        await tester.pumpAndSettle();
        expect(spaces.listCalls, 0, reason: route);
      }
    });
  });

  testWidgets('/start só consulta os espaços uma vez para repor', (
    tester,
  ) async {
    final spaces = FakeSpaces([casa])..gate = Completer<void>();
    await _open(
      tester,
      AppRoutes.start,
      auth: FakeAuth(signedIn: true),
      spaces: spaces,
      store: MemoryCurrentSpaceStore()..values['u1'] = 's1',
    );
    await tester.pump();
    expect(spaces.listCalls, 1);
    spaces.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('sair esquece a lista de espaços da conta anterior', (
    tester,
  ) async {
    final auth = FakeAuth(signedIn: true);
    final spaces = FakeSpaces([casa]);
    final c = await _open(
      tester,
      AppRoutes.spaces,
      auth: auth,
      spaces: spaces,
      store: MemoryCurrentSpaceStore(),
    );
    await tester.pumpAndSettle();
    expect(find.text('Casa da Graça'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.logout));
    await tester.pumpAndSettle();
    expect(auth.calls, ['signOut']);
    expect(c.read(mySpacesProvider).value, isEmpty);

    // Entra outra conta, com a resposta da rede ainda por chegar.
    spaces
      ..spaces = [garagem]
      ..gate = Completer<void>();
    final before = spaces.listCalls;
    await auth.signIn(email: 'rui@exemplo.pt', password: 'x');
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Casa da Graça'), findsNothing);
    spaces.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Casa da Graça'), findsNothing);
    expect(find.text('Arrumos'), findsOneWidget);
    expect(spaces.listCalls, greaterThan(before));
  });

  test('index.html repõe o caminho do 404.html antes de arrancar a app', () {
    final html = File('web/index.html').readAsStringSync();
    final read = html.indexOf("getItem('lumina_spa_redirect')");
    final remove = html.indexOf("removeItem('lumina_spa_redirect')");
    final replace = html.indexOf('history.replaceState');
    final boot = html.indexOf('src="flutter_bootstrap.js"');
    expect(read, greaterThan(0));
    expect(remove, greaterThan(read));
    expect(replace, greaterThan(remove));
    expect(boot, greaterThan(replace));
  });

  testWidgets(
    'Sessão expirada: a conta seguinte não vê os espaços da anterior',
    (tester) async {
      final auth = FakeAuth(signedIn: true);
      final spaces = FakeSpaces([casa]);
      final c = await _open(
        tester,
        AppRoutes.spaces,
        auth: auth,
        spaces: spaces,
        store: MemoryCurrentSpaceStore(),
      );
      await tester.pumpAndSettle();
      expect(find.text('Casa da Graça'), findsOneWidget);

      // A sessão expira ou é revogada sem passar por «Terminar sessão».
      await auth.signOut();
      await tester.pumpAndSettle();
      expect(c.read(mySpacesProvider).value ?? const [], isEmpty);

      // Entra outra conta, com a resposta da rede ainda por chegar.
      spaces
        ..spaces = [garagem]
        ..gate = Completer<void>();
      await auth.signIn(email: 'rui@exemplo.pt', password: 'x');
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Casa da Graça'), findsNothing);
      spaces.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Casa da Graça'), findsNothing);
      expect(find.text('Arrumos'), findsOneWidget);
    },
  );
}
