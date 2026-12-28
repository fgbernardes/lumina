import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lumina/core/errors/friendly_error.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/core/network/deadline.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/data/repositories/shopping_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import 'hardening_support.dart';

/// Um servidor que recebe os pedidos e nunca responde.
http.Client _silent([List<http.BaseRequest>? seen]) =>
    MockClient.streaming((request, _) {
      seen?.add(request);
      return Completer<http.StreamedResponse>().future;
    });

SupabaseClient _supabase(http.Client client) => SupabaseClient(
  'http://localhost',
  'chave-de-teste',
  httpClient: DeadlineHttpClient(inner: client),
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

void main() {
  final t = AppLocalizationsPtPt();
  setUpAll(loadLuminaFonts);

  test('o limite são 15 segundos, e a mensagem diz o mesmo', () {
    expect(networkDeadline, const Duration(seconds: 15));
    expect(t.errorTimeout, contains('15 segundos'));
  });

  group('DeadlineHttpClient', () {
    testWidgets('desiste ao fim de 15 segundos e larga o pedido', (
      tester,
    ) async {
      final seen = <http.BaseRequest>[];
      Object? error;
      unawaited(
        DeadlineHttpClient(inner: _silent(seen))
            .get(Uri.parse('http://localhost/x'))
            .then<void>((_) {}, onError: (Object e) => error = e),
      );
      var dropped = false;
      await tester.pump();
      unawaited(
        (seen.single as http.Abortable).abortTrigger!.then(
          (_) => dropped = true,
        ),
      );
      await tester.pump(const Duration(seconds: 14));
      expect(error, isNull);
      expect(dropped, isFalse);
      await tester.pump(const Duration(seconds: 1));
      expect(error, isA<TimeoutException>());
      expect(dropped, isTrue);
    });

    testWidgets('conta também o tempo de receber o corpo', (tester) async {
      final body = StreamController<List<int>>();
      addTearDown(body.close);
      Object? error;
      unawaited(
        DeadlineHttpClient(
              inner: MockClient.streaming((_, _) async {
                body.add(utf8.encode('['));
                return http.StreamedResponse(body.stream, 200);
              }),
            )
            .get(Uri.parse('http://localhost/x'))
            .then<void>((_) {}, onError: (Object e) => error = e),
      );
      await tester.pump(const Duration(seconds: 16));
      expect(error, isA<TimeoutException>());
    });

    test('uma resposta a tempo passa inteira', () async {
      final response =
          await DeadlineHttpClient(
            inner: MockClient((request) async {
              expect(request.headers['x-teste'], 'sim');
              expect(request.body, 'olá');
              return http.Response('certo', 201, headers: {'x-volta': '1'});
            }),
          ).post(
            Uri.parse('http://localhost/x'),
            headers: {'x-teste': 'sim'},
            body: 'olá',
          );
      expect(response.statusCode, 201);
      expect(response.body, 'certo');
      expect(response.headers['x-volta'], '1');
    });
  });

  testWidgets('guardar sem resposta avisa que pode ter ficado guardado', (
    tester,
  ) async {
    Object? error;
    unawaited(
      SupabaseShoppingRepository(_supabase(_silent()))
          .create(spaceId: 's1', name: 'Pão')
          .then<void>((_) {}, onError: (Object e) => error = e),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    expect(mayHaveBeenSaved(error!), isTrue);
    expect(friendlyErrorMessage(t, error!, creating: true), t.errorMaybeSaved);
    // Ao mudar uma coisa que já existe, repetir não faz mal.
    expect(friendlyErrorMessage(t, error!), t.errorTimeout);
  });

  test('sem rede nada foi guardado, e a mensagem não o insinua', () {
    final error = http.ClientException('Failed host lookup: localhost');
    expect(mayHaveBeenSaved(error), isFalse);
    expect(friendlyErrorMessage(t, error, creating: true), t.errorNetwork);
  });

  group('entrar', () {
    Future<Object?> signIn(WidgetTester tester, http.Client client) async {
      Object? error;
      unawaited(
        SupabaseAuthRepository(_supabase(client))
            .signIn(email: 'a@exemplo.pt', password: 'segredo1')
            .then<void>((_) {}, onError: (Object e) => error = e),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 15));
      return error;
    }

    testWidgets('sem resposta e sem rede têm mensagens próprias', (
      tester,
    ) async {
      expect(
        await signIn(tester, _silent()),
        isA<AuthError>().having((e) => e.failure, 'causa', AuthFailure.timeout),
      );
      expect(
        await signIn(
          tester,
          MockClient((_) => throw http.ClientException('Failed to fetch')),
        ),
        isA<AuthError>().having((e) => e.failure, 'causa', AuthFailure.offline),
      );
    });
  });

  test('um provider desiste, e larga o relógio quando ninguém o vê', () async {
    final hangs = FutureProvider.autoDispose<int>(
      (ref) => ref.withDeadline(() => Completer<int>().future),
      retry: (_, _) => null,
    );
    final answers = FutureProvider.autoDispose<int>(
      (ref) => ref.withDeadline(() async => 7),
      retry: (_, _) => null,
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(await container.read(answers.future), 7);
    container.listen(hangs, (_, _) {}).close();
  });

  group('C4: sem resposta, cada ecrã dá uma saída em 15 segundos', () {
    final hang = <String, void Function(AuditHousehold home, Completer<void>)>{
      AppRoutes.dashboard: (home, gate) => home.rpc.gate = gate,
      AppRoutes.tasks: (home, gate) => home.tasks.gate = gate,
      AppRoutes.shopping: (home, gate) => home.shopping.gate = gate,
      AppRoutes.expenses: (home, gate) => home.expenses.gate = gate,
      AppRoutes.floorplan: (home, gate) => home.floorplan.gate = gate,
      AppRoutes.luma: (home, gate) => home.luma.gate = gate,
      AppRoutes.members: (home, gate) => home.members.gate = gate,
    };
    for (final MapEntry(key: route, value: hold) in hang.entries) {
      testWidgets(route, (tester) async {
        final home = AuditHousehold();
        final gate = Completer<void>();
        hold(home, gate);
        await openLumina(tester, home, route: route, settle: false);
        final retry = find.text(t.retry);
        expect(retry, findsNothing);
        await tester.pump(networkDeadline);
        await tester.pumpAndSettle();
        expect(retry, findsWidgets);
        expect(find.textContaining(t.errorTimeout), findsWidgets);
        // A rede volta e o ecrã recupera sem sair dele.
        gate.complete();
        for (var i = 0; i < 6 && retry.evaluate().isNotEmpty; i++) {
          await tester.ensureVisible(retry.first);
          await tester.tap(retry.first);
          await tester.pumpAndSettle();
        }
        expect(retry, findsNothing);
      });
    }
  });
}
