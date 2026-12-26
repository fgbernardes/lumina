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

/// Regras do ficheiro `_headers`: caminho e linhas indentadas que lhe seguem.
Map<String, List<String>> _headerRules(List<String> lines) {
  final rules = <String, List<String>>{};
  var path = '';
  for (final line in lines.where((l) => l.trim().isNotEmpty)) {
    if (line.startsWith(' ')) {
      rules[path]!.add(line.trim());
    } else {
      path = line.trim();
      rules[path] = [];
    }
  }
  return rules;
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

  group('a sessão muda sem passar por «Terminar sessão»', () {
    testWidgets('sessão expirada esquece o espaço, mas o gravado fica', (
      tester,
    ) async {
      final auth = FakeAuth(signedIn: true);
      final store = MemoryCurrentSpaceStore()..values['u1'] = 's1';
      final c = await _open(
        tester,
        AppRoutes.tasks,
        auth: auth,
        spaces: FakeSpaces([casa]),
        store: store,
      );
      await tester.pumpAndSettle();
      expect(c.read(currentSpaceProvider), 's1');

      await auth.signOut();
      await tester.pumpAndSettle();
      expect(c.read(currentSpaceProvider), isNull);
      expect(store.values, {'u1': 's1'});

      // A mesma conta volta a entrar e recupera o espaço.
      await auth.signIn(email: 'ana@exemplo.pt', password: 'x');
      await tester.pumpAndSettle();
      expect(c.read(currentSpaceProvider), 's1');
    });

    testWidgets('outra conta sem rede não herda o espaço da anterior', (
      tester,
    ) async {
      final auth = FakeAuth(signedIn: true);
      final spaces = FakeSpaces([casa]);
      final store = MemoryCurrentSpaceStore()
        ..values.addAll({'u1': 's1', 'u2': 's2'});
      final c = await _open(
        tester,
        AppRoutes.tasks,
        auth: auth,
        spaces: spaces,
        store: store,
      );
      await tester.pumpAndSettle();
      expect(c.read(currentSpaceProvider), 's1');

      await auth.signOut();
      await tester.pumpAndSettle();
      auth.uid = 'u2';
      spaces.listError = Exception('rede');
      await auth.signIn(email: 'rui@exemplo.pt', password: 'x');
      await tester.pumpAndSettle();
      expect(c.read(currentSpaceProvider), isNull);
      expect(store.values, {'u1': 's1', 'u2': 's2'});
    });

    testWidgets('troca direta de conta passa para o espaço da nova', (
      tester,
    ) async {
      final auth = FakeAuth(signedIn: true);
      final spaces = FakeSpaces([casa]);
      final store = MemoryCurrentSpaceStore()
        ..values.addAll({'u1': 's1', 'u2': 's2'});
      final c = await _open(
        tester,
        AppRoutes.tasks,
        auth: auth,
        spaces: spaces,
        store: store,
      );
      await tester.pumpAndSettle();
      expect(c.read(currentSpaceProvider), 's1');

      // A resposta da rede para a conta nova ainda está por chegar.
      spaces
        ..spaces = [garagem]
        ..gate = Completer<void>();
      auth.switchTo('u2');
      await tester.pump();
      await tester.pump();
      expect(c.read(currentSpaceProvider), isNull);
      expect(find.text(_noSpace), findsOneWidget);

      spaces.gate!.complete();
      await tester.pumpAndSettle();
      expect(c.read(currentSpaceProvider), 's2');
      expect(store.values, {'u1': 's1', 'u2': 's2'});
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

  test('404.html segue para a app mesmo com o sessionStorage bloqueado', () {
    final html = File('web/404.html').readAsStringSync();
    expect(
      html,
      matches(
        RegExp(
          r"try \{[^}]*sessionStorage\.setItem\('lumina_spa_redirect', target\);"
          r'\s*\} catch \(e\) \{[^}]*\}'
          r"\s*window\.location\.replace\('/'\);",
        ),
      ),
    );
  });

  group('_headers', () {
    final rules = _headerRules(File('web/_headers').readAsLinesSync());

    test('define os cabeçalhos de segurança em todas as rotas', () {
      expect(
        rules['/*'],
        containsAll([
          'X-Content-Type-Options: nosniff',
          'X-Frame-Options: DENY',
          'Referrer-Policy: strict-origin-when-cross-origin',
          'Permissions-Policy: camera=(), microphone=(), geolocation=()',
          "Content-Security-Policy: frame-ancestors 'none'",
        ]),
      );
    });

    test('os convites não enviam o código no Referer', () {
      // O Cloudflare junta os valores das regras que coincidem: sem o «!»
      // a resposta levava também a política geral.
      expect(rules['/invite/*'], [
        '! Referrer-Policy',
        'Referrer-Policy: no-referrer',
      ]);
    });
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
