import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/features/auth/auth_screen.dart';
import 'package:lumina/features/privacy/privacy_policy_link.dart';
import 'package:lumina/features/privacy/privacy_screen.dart';

import 'fakes.dart';

Widget _app(Widget screen, Future<bool> Function(Uri) opener) => scoped(
  ProviderScope(
    overrides: [linkOpenerProvider.overrideWithValue(opener)],
    child: localized(child: screen),
  ),
  auth: FakeAuth(),
);

void main() {
  final link = find.byKey(const Key('privacy-policy-link'));

  for (final (name, screen) in <(String, Widget)>[
    ('entrada', const AuthScreen()),
    ('Os teus dados', const PrivacyScreen()),
  ]) {
    testWidgets('$name: abre a política de privacidade', (tester) async {
      final opened = <Uri>[];
      await tester.pumpWidget(
        _app(screen, (uri) async {
          opened.add(uri);
          return true;
        }),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(opened, [Uri.parse('https://lumina.indole.pt/privacidade')]);
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  testWidgets('se não abrir, mostra o endereço', (tester) async {
    await tester.pumpWidget(_app(const AuthScreen(), (_) async => false));
    await tester.pumpAndSettle();
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.textContaining(kPrivacyPolicyUrl), findsOneWidget);
  });

  test('a página existe na Web e tem o contacto', () {
    final name = Uri.parse(kPrivacyPolicyUrl).pathSegments.single;
    final html = File('web/$name.html').readAsStringSync();
    expect(html, contains('mailto:lumina@indole.pt'));
    expect(html, contains('Se entrares com o Google'));
    expect(
      File('web/index.html').readAsStringSync(),
      contains('href="/$name"'),
    );
  });

  test('_redirects serve as páginas legais e não tem o fallback da app', () {
    final rules = File('web/_redirects')
        .readAsLinesSync()
        .where((r) => r.trim().isNotEmpty)
        .toList();
    final path = Uri.parse(kPrivacyPolicyUrl).path;
    // O fallback /* /index.html 200 saiu: o modo SPA do Worker já o serve e o
    // Wrangler rejeita essa linha nos deploys diretos.
    expect(rules.where((r) => r.startsWith('/* ')), isEmpty);
    for (final page in [path, '/termos']) {
      for (final from in [page, '$page/']) {
        // O destino não leva .html: o Cloudflare redireciona /privacidade.html
        // para /privacidade e a regra entrava em ciclo.
        expect(rules, contains('$from $page 200'), reason: from);
      }
    }
  });

  group('AndroidManifest', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();

    test('deixa abrir ligações https no Android 11 ou superior', () {
      final queries = manifest.substring(
        manifest.indexOf('<queries>'),
        manifest.indexOf('</queries>'),
      );
      expect(
        queries,
        matches(
          RegExp(
            r'<intent>\s*<action android:name="android\.intent\.action\.VIEW"\s*/>'
            r'\s*<data android:scheme="https"\s*/>\s*</intent>',
          ),
        ),
      );
    });

    test('não envia os dados da app para as cópias do Android', () {
      final application = RegExp(r'<application[^>]*>')
          .firstMatch(manifest)!
          .group(0)!;
      expect(application, contains('android:allowBackup="false"'));
    });
  });
}
