/// Gestos de uma pessoa a usar a app, para os testes de ponta a ponta.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e2e_server.dart';
import 'hardening_support.dart';

export 'e2e_server.dart';
export 'hardening_support.dart'
    show commonPhone, narrowPhone, reveal, tapKey, webDesktop;

/// A pessoa pega no seu aparelho e abre a app.
Future<void> pickUp(
  WidgetTester tester,
  HouseDevice device, {
  Size size = commonPhone,
  ThemeMode mode = ThemeMode.light,
}) async {
  prepareDevice(tester, size: size, mode: mode);
  await tester.pumpWidget(device.launch());
  await tester.pumpAndSettle();
}

/// Escreve num campo e deixa o ecrã reagir.
Future<void> write(WidgetTester tester, String key, String text) async {
  await tester.enterText(await reveal(tester, key), text);
  await tester.pump();
}

/// Muda de ecrã pela barra de baixo ou pelo menu lateral.
Future<void> goTo(WidgetTester tester, String label) async {
  final menu = find.byWidgetPredicate(
    (w) => w is NavigationBar || w is NavigationRail,
  );
  await tester.tap(find.descendant(of: menu, matching: find.text(label)).first);
  await tester.pumpAndSettle();
}

/// Abre um ecrã a partir do Início: no telemóvel pelo menu «Mais opções», no
/// computador pelo botão do cabeçalho.
Future<void> openFromHome(WidgetTester tester, String label) async {
  await goTo(tester, 'Início');
  final menu = find.byKey(const Key('dash-more-menu'));
  if (menu.evaluate().isNotEmpty) {
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
  } else {
    await tester.tap(find.byTooltip(label));
  }
  await tester.pumpAndSettle();
}

/// Volta ao ecrã anterior pela seta do cabeçalho.
Future<void> goBack(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
}

/// Escolhe uma opção de uma lista de escolha.
Future<void> choose(WidgetTester tester, String key, String option) async {
  await tapKey(tester, key);
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

/// Tudo o que a pessoa copia fica aqui, por ordem.
List<String> watchClipboard(WidgetTester tester) {
  final copied = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied.add((call.arguments as Map<Object?, Object?>)['text']! as String);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copied;
}

/// Toca duas vezes seguidas com o servidor ainda a responder à primeira e
/// devolve os pedidos de escrita que lá chegaram.
Future<List<String>> tapTwice(
  WidgetTester tester,
  HouseServer server,
  String key,
) async {
  final target = await reveal(tester, key);
  final before = server.writes.length;
  final hold = server.hold = Completer<void>();
  await tester.tap(target);
  await tester.tap(target, warnIfMissed: false);
  await tester.pump(const Duration(milliseconds: 100));
  if (target.evaluate().isNotEmpty) {
    await tester.tap(target, warnIfMissed: false);
  }
  await tester.pump(const Duration(milliseconds: 100));
  server.hold = null;
  hold.complete();
  await tester.pumpAndSettle();
  return server.writes.sublist(before);
}

/// Escolhe hoje no calendário.
Future<void> pickToday(WidgetTester tester, String key) async {
  await tapKey(tester, key);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Espera pela mensagem de baixo: se outra ainda estiver à vista, esta entra a
/// seguir.
Future<void> expectMessage(WidgetTester tester, String text) async {
  for (var i = 0; i < 3 && find.text(text).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }
  expect(find.text(text), findsOneWidget);
  // Deixa-a sair, para não tapar os botões do fundo.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}
