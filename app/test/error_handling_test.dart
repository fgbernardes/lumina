import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/errors/error_screen.dart';
import 'package:lumina/core/errors/friendly_error.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/data/repositories/space_members_repository.dart';
import 'package:lumina/data/repositories/tasks_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fakes.dart';

class _ExplodingWidget extends StatelessWidget {
  const _ExplodingWidget();

  @override
  Widget build(BuildContext context) {
    throw StateError('boom técnico interno');
  }
}

void main() {
  final t = AppLocalizationsPtPt();

  test(
    'friendlyErrorMessage traduz rede, RLS, RPC, Auth e nunca expõe toString()',
    () {
      expect(
        friendlyErrorMessage(t, TimeoutException('timeout')),
        t.errorNetwork,
      );
      expect(
        friendlyErrorMessage(
          t,
          Exception('SocketException: Failed host lookup'),
        ),
        t.errorNetwork,
      );
      expect(
        friendlyErrorMessage(t, const NoRowUpdatedException()),
        t.errorPermission,
      );
      expect(
        friendlyErrorMessage(
          t,
          const PostgrestException(message: 'denied', code: '42501'),
        ),
        t.errorPermission,
      );
      expect(
        friendlyErrorMessage(
          t,
          const PostgrestException(message: 'dup', code: '23505'),
        ),
        t.errorDuplicate,
      );
      expect(
        friendlyErrorMessage(
          t,
          const PostgrestException(message: 'check', code: '22023'),
        ),
        t.errorInvalidData,
      );
      expect(
        friendlyErrorMessage(
          t,
          const PostgrestException(message: 'missing', code: 'PGRST116'),
        ),
        t.errorNotFound,
      );
      expect(
        friendlyErrorMessage(t, const AuthException('jwt expired')),
        t.errorSessionExpired,
      );
      final unknown = friendlyErrorMessage(
        t,
        StateError('SEGREDO_TECNICO_123'),
        fallback: t.tasksDetailsError,
      );
      expect(unknown, t.tasksDetailsError);
      expect(unknown.contains('SEGREDO_TECNICO_123'), isFalse);
    },
  );

  test(
    'M4: ensureRowUpdated lança NoRowUpdatedException quando lista está vazia',
    () {
      expect(
        () => ensureRowUpdated(const []),
        throwsA(isA<NoRowUpdatedException>()),
      );
      expect(
        () => ensureRowUpdated([
          {'id': 't1'},
        ]),
        returnsNormally,
      );
    },
  );

  test('S12: payloads parciais mandam só a coluna que mudou', () {
    expect(
      updateTaskDetailsPayload(
        zoneId: 'z1',
        updateZone: true,
        updateDue: false,
      ),
      {'zone_id': 'z1'},
    );
    expect(
      updateTaskDetailsPayload(dueAt: null, updateZone: false, updateDue: true),
      {'due_at': null},
    );
    expect(setVisibilityPayload(canSeeExpenses: false), {
      'can_see_expenses': false,
    });
    expect(setVisibilityPayload(canSeeOthersTasks: true), {
      'can_see_others_tasks': true,
    });
  });

  testWidgets(
    'R-33: LuminaErrorScreen mostra mensagem amigável e chama Tentar outra vez',
    (tester) async {
      var retried = false;
      await tester.pumpWidget(
        localized(child: LuminaErrorScreen(onRetry: () => retried = true)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lumina-error-title')), findsOneWidget);
      expect(find.text(t.errorUnexpectedTitle), findsOneWidget);
      await tester.tap(find.byKey(const Key('lumina-error-retry')));
      expect(retried, isTrue);
    },
  );

  testWidgets('R-33: exceção num widget mostra ecrã amigável sem stacktrace', (
    tester,
  ) async {
    final prevBuilder = ErrorWidget.builder;
    ErrorWidget.builder = (_) => const LuminaErrorScreen();
    try {
      await tester.pumpWidget(localized(child: const _ExplodingWidget()));
      final err = tester.takeException();
      expect(err, isA<StateError>());
      expect(find.byType(LuminaErrorScreen), findsOneWidget);
      expect(find.textContaining('boom técnico interno'), findsNothing);
    } finally {
      ErrorWidget.builder = prevBuilder;
    }
  });
}
