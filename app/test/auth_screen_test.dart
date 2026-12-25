import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/features/auth/auth_screen.dart';
import 'package:lumina/features/auth/reset_password_screen.dart';

import 'fakes.dart';

Widget _authApp(
  Widget child, {
  required FakeAuth auth,
  double textScale = 1.0,
}) => scoped(
  MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
    child: Theme(
      data: LuminaTheme.light(),
      child: localized(child: child),
    ),
  ),
  auth: auth,
);

Future<void> _fill(WidgetTester tester, String email, String pw) async {
  await tester.enterText(find.byKey(const Key('auth-email')), email);
  await tester.enterText(find.byKey(const Key('auth-password')), pw);
  await tester.ensureVisible(find.byKey(const Key('auth-submit')));
  await tester.tap(find.byKey(const Key('auth-submit')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('valida email e palavra-passe antes de chamar o Auth', (
    tester,
  ) async {
    final auth = FakeAuth();
    await tester.pumpWidget(_authApp(const AuthScreen(), auth: auth));
    expect(find.text('Entrar na Lumina'), findsOneWidget);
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
    await tester.pumpWidget(_authApp(const AuthScreen(), auth: auth));
    await _fill(tester, ' ana@exemplo.pt ', 'segredo1');
    expect(auth.calls, ['signIn:ana@exemplo.pt']);
    expect(auth.isSignedIn, isTrue);
  });

  testWidgets('mostra erro de credenciais em PT-PT', (tester) async {
    final auth = FakeAuth()..failWith = AuthFailure.invalidCredentials;
    await tester.pumpWidget(_authApp(const AuthScreen(), auth: auth));
    await _fill(tester, 'ana@exemplo.pt', 'errada12');
    expect(find.text('Email ou palavra-passe errados.'), findsOneWidget);
  });

  for (final (failure, text) in [
    (
      AuthFailure.emailNotSent,
      'Não conseguimos enviar-te o email. O problema é do nosso lado, '
          'tenta mais tarde.',
    ),
    (AuthFailure.unknown, 'Não deu para criar a conta. Tenta outra vez.'),
  ]) {
    testWidgets('registo falhado ($failure) não diz que falhou a entrada', (
      tester,
    ) async {
      final auth = FakeAuth()..failWith = failure;
      await tester.pumpWidget(_authApp(const AuthScreen(), auth: auth));
      await tester.tap(find.text('Criar conta').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('auth-name')), 'Ana');
      await _fill(tester, 'ana@exemplo.pt', 'segredo1');
      expect(auth.calls, ['signUp:ana@exemplo.pt:Ana']);
      expect(find.text(text), findsOneWidget);
      expect(find.textContaining('Não deu para entrar'), findsNothing);
    });
  }

  testWidgets('registo pede nome e avisa para confirmar o email', (
    tester,
  ) async {
    final auth = FakeAuth()..signUpOutcome = SignUpOutcome.confirmEmail;
    await tester.pumpWidget(_authApp(const AuthScreen(), auth: auth));
    await tester.tap(find.text('Criar conta').first);
    await tester.pumpAndSettle();
    await _fill(tester, 'ana@exemplo.pt', 'segredo1');
    expect(find.text('Diz-nos como te chamas.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('auth-name')), 'Ana');
    await tester.ensureVisible(find.byKey(const Key('auth-submit')));
    await tester.tap(find.byKey(const Key('auth-submit')));
    await tester.pumpAndSettle();
    expect(auth.calls, ['signUp:ana@exemplo.pt:Ana']);
    expect(
      find.text(
        'Se este email ainda não tiver conta, enviámos um link para o confirmares. Se já tiveres conta, entra ou recupera a palavra-passe.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('alterna visibilidade da palavra-passe e cumpre 48x48 dp', (
    tester,
  ) async {
    final auth = FakeAuth();
    await tester.pumpWidget(_authApp(const AuthScreen(), auth: auth));

    final toggle = find.byKey(const Key('auth-toggle-password'));
    final submit = find.byKey(const Key('auth-submit'));
    final forgot = find.byKey(const Key('auth-forgot'));

    expect(tester.getSize(toggle).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(submit).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(forgot).height, greaterThanOrEqualTo(48));

    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
  });

  testWidgets('recuperar palavra-passe chama resetPassword e confirma', (
    tester,
  ) async {
    final auth = FakeAuth();
    await tester.pumpWidget(_authApp(const AuthScreen(), auth: auth));
    await tester.enterText(
      find.byKey(const Key('auth-email')),
      'rita@exemplo.pt',
    );
    await tester.ensureVisible(find.byKey(const Key('auth-forgot')));
    await tester.tap(find.byKey(const Key('auth-forgot')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('auth-reset-email')), findsOneWidget);
    await tester.tap(find.byKey(const Key('auth-reset-submit')));
    await tester.pumpAndSettle();
    expect(auth.calls, ['resetPassword:rita@exemplo.pt']);
    expect(
      find.text(
        'Se existir conta para este email, enviámos uma ligação de recuperação.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('em producao oculta diagnostico tecnico de SUPABASE_URL', (
    tester,
  ) async {
    final auth = FakeAuth();
    await tester.pumpWidget(
      _authApp(
        const AuthScreen(
          isConfiguredOverride: false,
          showTechnicalDiagnostics: false,
        ),
        auth: auth,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('SUPABASE_URL'), findsNothing);
    expect(
      find.text(
        'O serviço está temporariamente indisponível. Tenta novamente dentro de momentos.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'suporta ampliação de texto 2.0x, teclado aberto e 360/412/1280',
    (tester) async {
      final auth = FakeAuth();
      for (final size in const [
        Size(360, 640),
        Size(412, 892),
        Size(1280, 800),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          scoped(
            MaterialApp(
              theme: LuminaTheme.light(),
              locale: const Locale('pt', 'PT'),
              supportedLocales:
                  localized(child: const SizedBox()).runtimeType == MaterialApp
                  ? (localized(
                      child: const SizedBox(),
                    ) as MaterialApp).supportedLocales
                  : const [Locale('pt', 'PT')],
              localizationsDelegates: (localized(
                child: const SizedBox(),
              ) as MaterialApp).localizationsDelegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(2.0),
                  viewInsets: const EdgeInsets.only(bottom: 240),
                ),
                child: child!,
              ),
              home: const AuthScreen(isConfiguredOverride: true),
            ),
            auth: auth,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'overflow em $size');
      }
    },
  );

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
    expect(
      mapAuthCode('unexpected_failure', 'Error sending confirmation email'),
      AuthFailure.emailNotSent,
    );
    expect(mapAuthCode(null, 'boom'), AuthFailure.unknown);
  });

  test('R-26: redirect de passwordRecovery abre /reset-password', () {
    expect(
      authRedirect(
        loggedIn: true,
        location: AppRoutes.start,
        isPasswordRecovery: true,
      ),
      AppRoutes.resetPassword,
    );
    expect(
      authRedirect(
        loggedIn: true,
        location: AppRoutes.resetPassword,
        isPasswordRecovery: true,
      ),
      isNull,
    );
  });

  testWidgets('R-26: definir nova palavra-passe valida, guarda e trata erro', (
    tester,
  ) async {
    final auth = FakeAuth(signedIn: true, passwordRecovery: true);
    final router = buildRouter(
      isLoggedIn: () => auth.isSignedIn,
      isPasswordRecovery: () => auth.isPasswordRecovery,
      initial: AppRoutes.resetPassword,
    );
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
          routerConfig: router,
        ),
        auth: auth,
        spaces: FakeSpaces(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ResetPasswordScreen), findsOneWidget);

    // Validação < 6 chars e confirmação diferente
    await tester.enterText(find.byKey(const Key('reset-new-password')), '123');
    await tester.enterText(
      find.byKey(const Key('reset-confirm-password')),
      '456',
    );
    await tester.tap(find.byKey(const Key('reset-save')));
    await tester.pump();
    expect(
      find.text('A palavra-passe tem de ter pelo menos 6 caracteres.'),
      findsOneWidget,
    );
    expect(find.text('As palavras-passe não coincidem.'), findsOneWidget);

    // Erro do repositório traduzido em pt-PT
    auth.failWith = AuthFailure.weakPassword;
    await tester.enterText(
      find.byKey(const Key('reset-new-password')),
      'segredo123',
    );
    await tester.enterText(
      find.byKey(const Key('reset-confirm-password')),
      'segredo123',
    );
    await tester.tap(find.byKey(const Key('reset-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('demasiado fraca'), findsOneWidget);

    // Sucesso guarda e sai do modo de recuperação
    auth.failWith = null;
    await tester.tap(find.byKey(const Key('reset-save')));
    await tester.pumpAndSettle();
    expect(auth.calls, contains('updatePassword'));
    expect(auth.isPasswordRecovery, isFalse);
  });
}
