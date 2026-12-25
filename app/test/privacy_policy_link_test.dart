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
}
