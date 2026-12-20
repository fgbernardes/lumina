import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/features/privacy/privacy_screen.dart';

import 'fakes.dart';

void main() {
  testWidgets('mostra o texto honesto de privacidade', (tester) async {
    await tester.pumpWidget(localized(child: const PrivacyScreen()));
    expect(find.text('Os teus dados'), findsOneWidget);
    expect(find.byKey(const Key('privacy-body')), findsOneWidget);
    expect(find.textContaining('União Europeia'), findsOneWidget);
    expect(find.textContaining('eu-west-1'), findsOneWidget);
    expect(find.textContaining('RLS'), findsOneWidget);
    expect(find.textContaining('cifra ponta a ponta'), findsOneWidget);
    expect(find.textContaining('exportar os teus dados'), findsOneWidget);
    expect(find.textContaining('apagar a conta'), findsOneWidget);
    expect(find.textContaining('ainda não está disponível'), findsOneWidget);
  });
}
