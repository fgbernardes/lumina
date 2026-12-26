import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fakes.dart';

final _resend = find.byKey(const Key('auth-resend'));
final _submit = find.byKey(const Key('auth-submit'));

/// Relógio que só anda quando o teste manda.
class _Clock {
  DateTime now = DateTime(2026, 12, 26, 12);

  Future<void> advance(WidgetTester tester, int seconds) async {
    now = now.add(Duration(seconds: seconds));
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<void> _pumpAuth(
  WidgetTester tester, {
  required FakeAuth auth,
  required _Clock clock,
  String initial = AppRoutes.auth,
  Size size = const Size(412, 1400),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = buildRouter(
    isLoggedIn: () => auth.isSignedIn,
    initial: initial,
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    scoped(
      MaterialApp.router(
        theme: LuminaTheme.light(),
        locale: const Locale('pt', 'PT'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        routerConfig: router,
      ),
      auth: auth,
      clock: () => clock.now,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _send(WidgetTester tester, String email) async {
  await tester.enterText(find.byKey(const Key('auth-email')), email);
  await tester.enterText(find.byKey(const Key('auth-password')), 'segredo1');
  await tester.ensureVisible(_submit);
  await tester.pumpAndSettle();
  await tester.tap(_submit);
  await tester.pumpAndSettle();
}

Future<void> _register(WidgetTester tester, String email) async {
  await tester.ensureVisible(find.text('Criar conta').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Criar conta').first);
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('auth-name')), 'Ana');
  await _send(tester, email);
}

bool _enabled(WidgetTester tester) =>
    tester.widget<OutlinedButton>(_resend).onPressed != null;

void main() {
  final t = AppLocalizationsPtPt();

  group('R-54: reenviar o email de confirmação', () {
    testWidgets('só aparece com uma conta por confirmar', (tester) async {
      final auth = FakeAuth()..failWith = AuthFailure.invalidCredentials;
      await _pumpAuth(tester, auth: auth, clock: _Clock());
      expect(_resend, findsNothing);
      await _send(tester, 'ana@exemplo.pt');
      expect(_resend, findsNothing);

      auth.failWith = AuthFailure.emailNotConfirmed;
      await _send(tester, 'ana@exemplo.pt');
      expect(find.text(t.authErrEmailNotConfirmed), findsOneWidget);
      expect(find.text('Reenviar email de confirmação'), findsOneWidget);
      expect(_enabled(tester), isTrue);

      // No separador de criar conta não faz sentido.
      await tester.tap(find.text('Criar conta').first);
      await tester.pumpAndSettle();
      expect(_resend, findsNothing);
    });

    testWidgets('depois do registo espera, reenvia e volta a esperar', (
      tester,
    ) async {
      final clock = _Clock();
      final auth = FakeAuth()..signUpOutcome = SignUpOutcome.confirmEmail;
      await _pumpAuth(
        tester,
        auth: auth,
        clock: clock,
        initial: '/auth?from=%2Finvite%2Fabc',
      );
      await _register(tester, 'ana@exemplo.pt');
      auth.calls.clear();

      expect(find.text(t.authConfirmEmail), findsOneWidget);
      expect(find.text('Reenviar daqui a 60 s'), findsOneWidget);
      expect(_enabled(tester), isFalse);
      await clock.advance(tester, 59);
      expect(find.text('Reenviar daqui a 1 s'), findsOneWidget);
      expect(_enabled(tester), isFalse);
      await clock.advance(tester, 1);
      expect(_enabled(tester), isTrue);

      // O endereço é o do registo, mesmo que se mexa no campo entretanto.
      await tester.enterText(find.byKey(const Key('auth-email')), 'outro');
      await tester.tap(_resend);
      await tester.pumpAndSettle();
      expect(auth.calls, ['resend:ana@exemplo.pt:/invite/abc']);
      expect(find.text(t.authResendSent('ana@exemplo.pt')), findsOneWidget);
      expect(_enabled(tester), isFalse);
      expect(find.text(t.authResendWait(60)), findsOneWidget);
    });

    testWidgets('mostra que está a enviar e ignora cliques repetidos', (
      tester,
    ) async {
      final auth = FakeAuth()
        ..failWith = AuthFailure.emailNotConfirmed
        ..resendGate = Completer<void>();
      await _pumpAuth(tester, auth: auth, clock: _Clock());
      await _send(tester, 'ana@exemplo.pt');
      auth.calls.clear();

      await tester.tap(_resend);
      await tester.tap(_resend);
      await tester.pump();
      await tester.tap(_resend);
      await tester.pump();
      expect(auth.calls, ['resend:ana@exemplo.pt']);
      expect(find.text(t.authResendSending), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(tester.widget<FilledButton>(_submit).onPressed, isNull);

      auth.resendGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.widget<FilledButton>(_submit).onPressed, isNotNull);
    });

    testWidgets('erros em pt-PT: só o limite do servidor obriga a esperar', (
      tester,
    ) async {
      final auth = FakeAuth()..failWith = AuthFailure.emailNotConfirmed;
      await _pumpAuth(tester, auth: auth, clock: _Clock());
      await _send(tester, 'ana@exemplo.pt');

      for (final (error, text) in <(Object, String)>[
        (http.ClientException('Failed to fetch'), t.authResendError),
        (const AuthError(AuthFailure.unknown), t.authResendError),
        (const AuthError(AuthFailure.emailNotSent), t.authErrEmailNotSent),
      ]) {
        auth.resendError = error;
        await tester.tap(_resend);
        await tester.pumpAndSettle();
        expect(find.text(text), findsOneWidget, reason: '$error');
        expect(_enabled(tester), isTrue, reason: '$error');
      }

      auth.resendError = const AuthError(AuthFailure.tooManyRequests);
      await tester.tap(_resend);
      await tester.pumpAndSettle();
      expect(find.text(t.authErrTooManyRequests), findsOneWidget);
      expect(_enabled(tester), isFalse);
    });

    testWidgets('voltar a tentar entrar não salta a espera', (tester) async {
      final auth = FakeAuth()..failWith = AuthFailure.emailNotConfirmed;
      await _pumpAuth(tester, auth: auth, clock: _Clock());
      await _send(tester, 'ana@exemplo.pt');
      await tester.tap(_resend);
      await tester.pumpAndSettle();
      await _send(tester, 'ana@exemplo.pt');
      expect(_resend, findsOneWidget);
      expect(_enabled(tester), isFalse);
    });

    testWidgets('acessível, e cabe em 360x640 com o texto a 200%', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final auth = FakeAuth()..signUpOutcome = SignUpOutcome.confirmEmail;
      await _pumpAuth(
        tester,
        auth: auth,
        clock: _Clock(),
        size: const Size(360, 640),
        textScale: 2,
      );
      await _register(tester, 'ana@exemplo.pt');
      await tester.ensureVisible(_resend);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(_resend).height, greaterThanOrEqualTo(48));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    test('limites do servidor têm mensagem própria', () {
      for (final code in [
        'over_email_send_rate_limit',
        'over_request_rate_limit',
      ]) {
        expect(mapAuthCode(code, ''), AuthFailure.tooManyRequests);
      }
    });

    test('o repositório pede o reenvio do registo e traduz a recusa', () async {
      final asked = <http.Request>[];
      var status = 200;
      final client = SupabaseClient(
        'http://localhost',
        'chave-de-teste',
        authOptions: const AuthClientOptions(
          autoRefreshToken: false,
          authFlowType: AuthFlowType.implicit,
        ),
        httpClient: MockClient((r) async {
          asked.add(r);
          return http.Response(
            status == 200
                ? '{}'
                : '{"code":"over_email_send_rate_limit","message":"wait"}',
            status,
            headers: {
              'content-type': 'application/json',
              'x-supabase-api-version': '2024-01-01',
            },
            request: r,
          );
        }),
      );
      final repo = SupabaseAuthRepository(client);
      addTearDown(() async {
        repo.dispose();
        await client.dispose();
      });
      await repo.resendConfirmation(email: 'ana@exemplo.pt');
      expect(asked.single.url.path, '/auth/v1/resend');
      expect(
        jsonDecode(asked.single.body),
        allOf(
          containsPair('type', 'signup'),
          containsPair('email', 'ana@exemplo.pt'),
        ),
      );

      status = 429;
      await expectLater(
        repo.resendConfirmation(email: 'ana@exemplo.pt'),
        throwsA(
          isA<AuthError>().having(
            (e) => e.failure,
            'failure',
            AuthFailure.tooManyRequests,
          ),
        ),
      );
    });
  });
}
