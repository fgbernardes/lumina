import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/config/auth_redirect.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, AuthException, SupabaseClient;

import 'fakes.dart';

Widget _app(FakeAuth auth, {String initial = AppRoutes.auth}) => scoped(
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
      initial: initial,
    ),
  ),
  auth: auth,
);

const _google = Key('auth-google');
const _spotify = Key('auth-spotify');

void main() {
  testWidgets('sem contas externas ligadas não mostra botões', (tester) async {
    await tester.pumpWidget(_app(FakeAuth()));
    await tester.pumpAndSettle();
    expect(find.byKey(_google), findsNothing);
    expect(find.byKey(_spotify), findsNothing);
    expect(find.text('ou'), findsNothing);
  });

  testWidgets('mostra só as contas ligadas no Supabase, com 48 dp', (
    tester,
  ) async {
    final auth = FakeAuth()..socialProviders = {SocialProvider.google};
    await tester.pumpWidget(_app(auth));
    await tester.pumpAndSettle();
    expect(find.byKey(_google), findsOneWidget);
    expect(find.byKey(_spotify), findsNothing);
    expect(
      tester.getSize(find.byKey(_google)).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('entra com cada conta sem exigir email preenchido', (
    tester,
  ) async {
    final auth = FakeAuth()..socialProviders = SocialProvider.values.toSet();
    await tester.pumpWidget(_app(auth));
    await tester.pumpAndSettle();
    for (final key in [_google, _spotify]) {
      await tester.ensureVisible(find.byKey(key));
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
    }
    expect(auth.calls, [
      'signInWithProvider:google:null',
      'signInWithProvider:spotify:null',
    ]);
    expect(find.text('Escreve um email válido.'), findsNothing);
  });

  testWidgets('leva o convite de onde se veio, e mais nada', (tester) async {
    for (final (from, sent) in [
      ('/invite/abc', '/invite/abc'),
      ('/tasks', 'null'),
    ]) {
      final auth = FakeAuth()..socialProviders = {SocialProvider.google};
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(auth, initial: '/auth?from=${Uri.encodeComponent(from)}'),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(_google));
      await tester.tap(find.byKey(_google));
      await tester.pumpAndSettle();
      expect(auth.calls, ['signInWithProvider:google:$sent']);
    }
  });

  testWidgets('Web: um erro no regresso abre a entrada e explica-o', (
    tester,
  ) async {
    final auth = FakeAuth()..callbackFailure = AuthFailure.socialEmailInUse;
    await tester.pumpWidget(
      _app(auth, initial: '/?error=access_denied&error_code=x'),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Já existe uma conta com esse email. Entra com o email e a palavra-passe.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('um link de email expirado explica como pedir outro', (
    tester,
  ) async {
    final auth = FakeAuth()..callbackFailure = AuthFailure.linkExpired;
    await tester.pumpWidget(
      _app(auth, initial: '/?error=access_denied&error_code=otp_expired'),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Este link expirou ou já foi usado.'), findsOne);
    expect(find.byKey(const Key('auth-forgot')), findsOne);
  });

  test('com sessão iniciada, um link expirado não deixa aviso', () async {
    for (final signedIn in [false, true]) {
      final client = SupabaseClient(
        'http://localhost',
        'chave',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      final repo = SupabaseAuthRepository(client);
      if (signedIn) {
        await client.auth.setInitialSession(
          '{"access_token":"a","token_type":"bearer","refresh_token":"r",'
          '"user":{"id":"u1","aud":"authenticated","app_metadata":{},'
          '"user_metadata":{},"created_at":"2026-12-01T10:00:00Z"}}',
        );
      }
      expect(repo.isSignedIn, signedIn);
      // ignore: invalid_use_of_internal_member
      client.auth.notifyException(
        const AuthException(
          'Email link is invalid or has expired',
          code: 'access_denied',
          statusCode: 'otp_expired',
        ),
      );
      await pumpEventQueue();
      expect(
        repo.takeCallbackFailure(),
        signedIn ? isNull : AuthFailure.linkExpired,
      );
      repo.dispose();
      await client.dispose();
    }
  });

  testWidgets('Android: o erro aparece com a app já aberta', (tester) async {
    final auth = FakeAuth();
    await tester.pumpWidget(_app(auth));
    await tester.pumpAndSettle();
    auth.failCallback(AuthFailure.socialCancelled);
    await tester.pumpAndSettle();
    expect(find.text('A entrada foi cancelada.'), findsOneWidget);
  });

  test('lê as contas ligadas da resposta do Supabase', () {
    expect(
      socialProvidersFromSettings({
        'external': {'google': true, 'spotify': false, 'github': true},
      }),
      {SocialProvider.google},
    );
    expect(socialProvidersFromSettings({'external': null}), isEmpty);
    expect(socialProvidersFromSettings('erro'), isEmpty);
  });

  test('traduz os erros do endereço de regresso', () {
    AuthFailure? map(String? error, String? code, [String msg = '']) =>
        mapCallbackError(AuthException(msg, code: error, statusCode: code));
    expect(map('access_denied', null), AuthFailure.socialCancelled);
    expect(
      map(
        'access_denied',
        'provider_email_needs_verification',
        'Unverified email with spotify. A confirmation email has been sent to your spotify email',
      ),
      AuthFailure.socialConfirmEmail,
    );
    expect(
      map(
        'access_denied',
        'provider_email_needs_verification',
        'Unverified email with spotify. Verify the email with spotify in order to sign in',
      ),
      AuthFailure.socialEmailInUse,
    );
    expect(map('access_denied', 'user_banned'), AuthFailure.socialFailed);
    expect(map('server_error', 'unexpected_failure'), AuthFailure.socialFailed);
    expect(map('access_denied', 'otp_expired'), AuthFailure.linkExpired);
    expect(map('refresh_token_not_found', '400'), isNull);
  });

  test('na Web o regresso guarda o convite; no Android usa o deep link', () {
    const origin = 'https://lumina.exemplo.pt';
    expect(authReturnTo(isWeb: true, webOrigin: origin), origin);
    expect(
      authReturnTo(isWeb: true, webOrigin: origin, from: '/invite/a b'),
      '$origin/auth?from=%2Finvite%2Fa%20b',
    );
    expect(
      authReturnTo(isWeb: false, from: '/invite/abc'),
      kAppAuthRedirectUri,
    );
  });
}
