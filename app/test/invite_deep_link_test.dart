import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/app.dart';
import 'package:lumina/features/auth/auth_screen.dart';
import 'package:lumina/features/spaces/invite_screen.dart';

import 'fakes.dart';

Future<StreamController<Uri>> _pump(
  WidgetTester tester, {
  bool signedIn = false,
}) async {
  final links = StreamController<Uri>();
  addTearDown(() => unawaited(links.close()));
  await tester.pumpWidget(
    scoped(
      const LuminaApp(),
      auth: FakeAuth(signedIn: signedIn),
      deepLinks: links.stream,
    ),
  );
  await tester.pumpAndSettle();
  return links;
}

void main() {
  for (final signedIn in [false, true]) {
    testWidgets('a ligação de convite abre o convite (sessão: $signedIn)', (
      tester,
    ) async {
      final links = await _pump(tester, signedIn: signedIn);
      links.add(Uri.parse('pt.indole.lumina://invite/tok-xyz'));
      await tester.pumpAndSettle();
      expect(find.byType(InviteScreen), findsOneWidget);
      expect(find.byKey(const Key('invite-message')), findsOneWidget);
    });
  }

  testWidgets('outras ligações não mudam de ecrã', (tester) async {
    final links = await _pump(tester);
    links.add(Uri.parse('pt.indole.lumina://login-callback?code=x'));
    links.add(Uri.parse('https://exemplo.pt/invite/tok-xyz'));
    await tester.pumpAndSettle();
    expect(find.byType(AuthScreen), findsOneWidget);
  });
}
