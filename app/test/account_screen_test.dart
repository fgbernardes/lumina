import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/features/account/account_screen.dart';

import 'fakes.dart';

void main() {
  testWidgets(
    'R-25: mostra email, valida e guarda nome (1..60) e termina sessão limpando espaço',
    (tester) async {
      final auth = FakeAuth(signedIn: true, email: 'filipe@indole.pt');
      final account = FakeAccount(displayName: 'Filipe');
      await tester.pumpWidget(
        scoped(
          localized(child: const AccountScreen()),
          auth: auth,
          account: account,
        ),
      );
      final ctx = tester.element(find.byType(AccountScreen));
      await ProviderScope.containerOf(ctx)
          .read(currentSpaceProvider.notifier)
          .select('s1');
      await tester.pumpAndSettle();

      expect(find.text('filipe@indole.pt'), findsOneWidget);
      expect(find.text('Filipe'), findsOneWidget);

      // Nome vazio recusado
      await tester.enterText(find.byKey(const Key('account-name')), '   ');
      await tester.tap(find.byKey(const Key('account-save')));
      await tester.pump();
      expect(
        find.text('O nome tem de ter entre 1 e 60 caracteres.'),
        findsOneWidget,
      );

      // Nome válido guarda
      await tester.enterText(
        find.byKey(const Key('account-name')),
        'Filipe Bernardes',
      );
      await tester.tap(find.byKey(const Key('account-save')));
      await tester.pumpAndSettle();
      expect(account.saveCalls, ['Filipe Bernardes']);
      expect(account.displayName, 'Filipe Bernardes');

      // Terminar sessão limpa espaço atual e chama signOut
      await tester.tap(find.byKey(const Key('account-sign-out')));
      await tester.pumpAndSettle();
      expect(auth.calls, contains('signOut'));
      expect(ProviderScope.containerOf(ctx).read(currentSpaceProvider), isNull);
    },
  );
}
