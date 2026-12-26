import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lumina/core/errors/friendly_error.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/data/repositories/account_repository.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/features/account/account_screen.dart';
import 'package:lumina/features/auth/auth_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fakes.dart';

final _open = find.byKey(const Key('account-delete'));
final _confirm = find.byKey(const Key('account-delete-confirm'));
final _cancel = find.byKey(const Key('account-delete-cancel'));

/// A sessão não chega a terminar neste dispositivo.
class _StuckSignOut extends FakeAuth {
  _StuckSignOut() : super(signedIn: true);

  @override
  Future<void> signOut() async => throw StateError('armazenamento');
}

/// App com o router real, aberta em «A minha conta» por cima dos espaços.
Future<ProviderContainer> _pumpAccount(
  WidgetTester tester, {
  required FakeAuth auth,
  required FakeAccount account,
  ThemeData? theme,
  Size size = const Size(412, 1400),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final refresh = StreamListenable(auth.authChanges());
  addTearDown(refresh.dispose);
  final router = buildRouter(
    isLoggedIn: () => auth.isSignedIn,
    initial: AppRoutes.spaces,
    refreshListenable: refresh,
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    scoped(
      MaterialApp.router(
        theme: theme ?? LuminaTheme.light(),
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
      account: account,
      spaces: FakeSpaces([casa]),
    ),
  );
  await tester.pumpAndSettle();
  final context = tester.element(find.byType(Scaffold).first);
  final container = ProviderScope.containerOf(context, listen: false);
  await container.read(currentSpaceProvider.notifier).select('s1');
  unawaited(GoRouter.of(context).push(AppRoutes.account));
  await tester.pumpAndSettle();
  expect(find.byType(AccountScreen), findsOneWidget);
  return container;
}

Future<void> _openDialog(WidgetTester tester) async {
  await tester.ensureVisible(_open);
  await tester.pumpAndSettle();
  await tester.tap(_open);
  await tester.pumpAndSettle();
}

void main() {
  final t = AppLocalizationsPtPt();

  group('R-25: eliminar a conta', () {
    testWidgets('avisa que é irreversível e cancelar não apaga nada', (
      tester,
    ) async {
      final auth = FakeAuth(signedIn: true);
      final account = FakeAccount();
      await _pumpAccount(tester, auth: auth, account: account);
      await _openDialog(tester);

      expect(find.text('Eliminar a tua conta?'), findsOneWidget);
      expect(find.textContaining('irreversível'), findsOneWidget);
      expect(find.textContaining('«Membro removido»'), findsOneWidget);
      final scheme = Theme.of(tester.element(_confirm)).colorScheme;
      final style = tester.widget<FilledButton>(_confirm).style!;
      expect(style.backgroundColor!.resolve({}), scheme.error);

      // Tocar fora não fecha: só os botões decidem.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(_confirm, findsOneWidget);

      await tester.tap(_cancel);
      await tester.pumpAndSettle();
      expect(_confirm, findsNothing);
      expect(account.deleteCalls, 0);
      expect(auth.isSignedIn, isTrue);
      expect(tester.widget<OutlinedButton>(_open).onPressed, isNotNull);
    });

    testWidgets('sucesso termina a sessão, limpa o espaço e volta à entrada', (
      tester,
    ) async {
      final auth = FakeAuth(signedIn: true);
      final account = FakeAccount();
      final c = await _pumpAccount(tester, auth: auth, account: account);
      await _openDialog(tester);
      await tester.tap(_confirm);
      await tester.pumpAndSettle();

      expect(account.deleteCalls, 1);
      expect(auth.calls, ['signOut']);
      expect(c.read(currentSpaceProvider), isNull);
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(find.byType(AccountScreen), findsNothing);
      expect(find.text(t.accountDeleted), findsOneWidget);
    });

    testWidgets('cliques repetidos só fazem um pedido', (tester) async {
      final auth = FakeAuth(signedIn: true);
      final account = FakeAccount()..deleteGate = Completer<void>();
      await _pumpAccount(tester, auth: auth, account: account);

      // Dois toques seguidos abrem um só diálogo.
      await tester.ensureVisible(_open);
      await tester.tap(_open);
      await tester.tap(_open, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(_confirm, findsOneWidget);

      // Sem redesenhar o ecrã entre toques, e outra vez já com ele desativado.
      await tester.tap(_confirm);
      await tester.tap(_confirm);
      await tester.pump();
      await tester.tap(_confirm);
      await tester.pump();
      expect(account.deleteCalls, 1);
      expect(tester.widget<FilledButton>(_confirm).onPressed, isNull);
      expect(tester.widget<TextButton>(_cancel).onPressed, isNull);

      // A meio, o botão de voltar do telemóvel não fecha o diálogo.
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(seconds: 1));
      expect(_confirm, findsOneWidget);

      account.deleteGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AuthScreen), findsOneWidget);
    });

    testWidgets('sem rede mostra o erro no diálogo e deixa tentar de novo', (
      tester,
    ) async {
      final auth = FakeAuth(signedIn: true);
      final account = FakeAccount()
        ..deleteError = http.ClientException('Failed to fetch');
      await _pumpAccount(tester, auth: auth, account: account);
      await _openDialog(tester);
      await tester.tap(_confirm);
      await tester.pumpAndSettle();
      expect(find.text(t.errorNetwork), findsOneWidget);
      expect(auth.isSignedIn, isTrue);

      account.deleteError = null;
      await tester.tap(_confirm);
      await tester.pumpAndSettle();
      expect(account.deleteCalls, 2);
      expect(find.byType(AuthScreen), findsOneWidget);
    });

    testWidgets('se a sessão não terminar, diz que a conta já foi eliminada', (
      tester,
    ) async {
      await _pumpAccount(tester, auth: _StuckSignOut(), account: FakeAccount());
      await _openDialog(tester);
      await tester.tap(_confirm);
      await tester.pumpAndSettle();
      expect(find.text(t.accountDeletedSignOutError), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const Key('account-sign-out')))
            .onPressed,
        isNotNull,
      );
    });

    for (final (name, theme) in [
      ('claro', LuminaTheme.light()),
      ('escuro', LuminaTheme.dark()),
    ]) {
      testWidgets('diálogo acessível no tema $name', (tester) async {
        final handle = tester.ensureSemantics();
        await _pumpAccount(
          tester,
          auth: FakeAuth(signedIn: true),
          account: FakeAccount(),
          theme: theme,
        );
        await _openDialog(tester);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }

    testWidgets('cabe em 360x640 com o texto a 200%', (tester) async {
      final account = FakeAccount()
        ..deleteError = const PostgrestException(message: '', code: '42501');
      await _pumpAccount(
        tester,
        auth: FakeAuth(signedIn: true),
        account: account,
        size: const Size(360, 640),
        textScale: 2,
      );
      await tester.scrollUntilVisible(
        _open,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _openDialog(tester);
      await tester.tap(_confirm);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(t.accountDeleteRefused), findsOneWidget);
    });

    test('mensagens de erro em pt-PT, sem texto técnico', () {
      String of(Object e) => accountDeleteErrorMessage(t, e);
      PostgrestException db(String code) =>
          PostgrestException(message: 'SEGREDO', code: code);
      expect(of(TimeoutException('x')), t.errorNetwork);
      expect(of(db('28000')), t.errorSessionExpired);
      expect(of(const AuthException('jwt')), t.errorSessionExpired);
      for (final code in ['42501', 'P0001', '23503', '23514']) {
        expect(of(db(code)), t.accountDeleteRefused, reason: code);
      }
      expect(of(db('57014')), t.accountDeleteError);
      expect(of(StateError('SEGREDO')), t.accountDeleteError);
    });

    test('o repositório chama a função delete_my_account', () async {
      final asked = <String>[];
      var status = 204;
      final client = SupabaseClient(
        'http://localhost',
        'chave-de-teste',
        httpClient: MockClient((r) async {
          asked.add('${r.method} ${r.url.path}');
          return http.Response(
            status == 204
                ? ''
                : '{"code":"28000","message":"Sessao necessaria"}',
            status,
            headers: {'content-type': 'application/json'},
            request: r,
          );
        }),
      );
      addTearDown(client.dispose);
      final repo = SupabaseAccountRepository(client);
      await repo.deleteAccount();
      expect(asked, ['POST /rest/v1/rpc/delete_my_account']);

      status = 403;
      await expectLater(
        repo.deleteAccount(),
        throwsA(
          isA<PostgrestException>().having((e) => e.code, 'code', '28000'),
        ),
      );
    });
  });
}
