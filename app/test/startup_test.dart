import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/current_space_store.dart';

import 'fakes.dart';

Widget _app(FakeSpaces spaces, MemoryCurrentSpaceStore store) => scoped(
  MaterialApp.router(
    locale: const Locale('pt', 'PT'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    routerConfig: buildRouter(isLoggedIn: () => true),
  ),
  auth: FakeAuth(signedIn: true),
  spaces: spaces,
  store: store,
);

void main() {
  testWidgets('arranque com espaço gravado e válido vai para o painel', (
    tester,
  ) async {
    final store = MemoryCurrentSpaceStore()..values['u1'] = 's1';
    await tester.pumpWidget(_app(FakeSpaces([casa]), store));
    await tester.pumpAndSettle();
    expect(find.text('Painel'), findsOneWidget);
    expect(store.values, {'u1': 's1'});
  });

  testWidgets('arranque com espaço de que já não és membro vai para /spaces', (
    tester,
  ) async {
    final store = MemoryCurrentSpaceStore()..values['u1'] = 's9';
    await tester.pumpWidget(_app(FakeSpaces([casa]), store));
    await tester.pumpAndSettle();
    expect(find.text('Espaços'), findsOneWidget);
    expect(store.values, isEmpty);
  });

  testWidgets('arranque sem nada gravado vai para /spaces', (tester) async {
    await tester.pumpWidget(
      _app(FakeSpaces([casa]), MemoryCurrentSpaceStore()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Espaços'), findsOneWidget);
  });

  testWidgets('arranque sem rede vai para /spaces e mantém o gravado', (
    tester,
  ) async {
    final store = MemoryCurrentSpaceStore()..values['u1'] = 's1';
    final spaces = FakeSpaces([casa])..listError = Exception('rede');
    await tester.pumpWidget(_app(spaces, store));
    await tester.pumpAndSettle();
    expect(find.text('Espaços'), findsOneWidget);
    expect(store.values, {'u1': 's1'});
  });
}
