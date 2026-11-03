import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/features/auth/auth_screen.dart';

import 'fakes.dart';

Future<void> _fill(WidgetTester tester, String email, String pw) async {
  await tester.enterText(find.byKey(const Key('auth-email')), email);
  await tester.enterText(find.byKey(const Key('auth-password')), pw);
  await tester.tap(find.byKey(const Key('auth-submit')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('valida email e palavra-passe antes de chamar o Auth', (
    tester,
  ) async {
    final auth = FakeAuth();
    await tester.pumpWidget(
      scoped(localized(child: const AuthScreen()), auth: auth),
    );
    await _fill(tester, 'nao-email', '123');
    expect(find.text('Escreve um email válido.'), findsOneWidget);
    expect(
      find.text('A palavra-passe tem de ter pelo menos 6 caracteres.'),
      findsOneWidget,
    );
    expect(auth.calls, isEmpty);
  });

  testWidgets('entra com email e palavra-passe', (tester) async {
    final auth = FakeAuth();
    await tester.pumpWidget(
      scoped(localized(child: const AuthScreen()), auth: auth),
    );
    await _fill(tester, ' ana@exemplo.pt ', 'segredo1');
    expect(auth.calls, ['signIn:ana@exemplo.pt']);
    expect(auth.isSignedIn, isTrue);
  });

  testWidgets('mostra erro de credenciais em PT-PT', (tester) async {
    final auth = FakeAuth()..failWith = AuthFailure.invalidCredentials;
    await tester.pumpWidget(
      scoped(localized(child: const AuthScreen()), auth: auth),
    );
    await _fill(tester, 'ana@exemplo.pt', 'errada12');
    expect(find.text('Email ou palavra-passe errados.'), findsOneWidget);
  });

  testWidgets('registo pede nome e avisa para confirmar o email', (
    tester,
  ) async {
    final auth = FakeAuth()..signUpOutcome = SignUpOutcome.confirmEmail;
    await tester.pumpWidget(
      scoped(localized(child: const AuthScreen()), auth: auth),
    );
    await tester.tap(find.text('Criar conta').first);
    await tester.pumpAndSettle();
    await _fill(tester, 'ana@exemplo.pt', 'segredo1');
    expect(find.text('Diz-nos como te chamas.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('auth-name')), 'Ana');
    await tester.tap(find.byKey(const Key('auth-submit')));
    await tester.pumpAndSettle();
    expect(auth.calls, ['signUp:ana@exemplo.pt:Ana']);
    expect(
      find.text('Conta criada. Confirma o email e depois entra.'),
      findsOneWidget,
    );
  });

  test('mapAuthCode', () {
    expect(
      mapAuthCode('invalid_credentials', ''),
      AuthFailure.invalidCredentials,
    );
    expect(mapAuthCode('user_already_exists', ''), AuthFailure.userExists);
    expect(mapAuthCode('weak_password', ''), AuthFailure.weakPassword);
    expect(
      mapAuthCode(null, 'Email not confirmed'),
      AuthFailure.emailNotConfirmed,
    );
    expect(mapAuthCode(null, 'boom'), AuthFailure.unknown);
  });
}
