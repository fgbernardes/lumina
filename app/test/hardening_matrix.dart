/// Regras que cada ecrã, diálogo, menu e aviso tem de cumprir, em claro e em
/// escuro, nos três tamanhos auditados.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/app.dart';
import 'package:lumina/core/theme/lumina_palette.dart';
import 'package:lumina/core/theme/theme_mode_provider.dart';

import 'hardening_scenes.dart';
import 'hardening_support.dart';

/// Um calendário tem sete colunas: num telemóvel de 320 px cada dia fica com
/// 40 dp de largura e 48 de altura. Está acima dos 24 x 24 da WCAG 2.5.8 e a
/// mesma data pode ser escrita à mão no mesmo diálogo.
final _calendarDay = RegExp(r'^alvo «\d{1,2}, .*» com ([\d.]+)x([\d.]+)$');

bool isAcceptedCalendarDay(String issue) {
  final match = _calendarDay.firstMatch(issue);
  return match != null &&
      double.parse(match[1]!) >= 40 &&
      double.parse(match[2]!) >= touchTarget.height;
}

/// Alvos de toque abaixo dos 48 dp em todo o ecrã, sem a exceção do calendário.
Future<List<String>> _touch(WidgetTester tester, AuditScene scene) async {
  final issues = scene.settle
      ? await alongTheScroll(tester, () => touchIssues(tester))
      : await touchIssues(tester);
  return issues.where((issue) => !isAcceptedCalendarDay(issue)).toList();
}

/// Muda o tema com o ecrã aberto, como quem mexe na Conta ou no sistema.
Future<void> _switchTo(WidgetTester tester, ThemeMode mode) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(LuminaApp)),
  );
  await container.read(themeModeProvider.notifier).setMode(mode);
  // O tema muda aos poucos e, no fim, os botões e os campos ainda animam a cor
  // deles: só depois de tudo assentar é que se mede.
  await tester.pump();
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// O tema de origem corre nos três tamanhos. Os outros só mudam as cores, que
/// não dependem do tamanho: basta-lhes o telemóvel comum.
final _looks = [
  for (final MapEntry(key: name, value: size) in auditedSizes.entries)
    (LuminaColorTheme.standard, name, size),
  for (final theme in LuminaColorTheme.values)
    if (theme != LuminaColorTheme.standard) (theme, '360x780', commonPhone),
];

/// Abre cada cenário nos três tamanhos e confirma, em claro e em escuro, que
/// nada transborda, que tudo se lê, que os alvos chegam e que o fim da lista
/// fica à vista.
void auditScenes(List<AuditScene> scenes) {
  setUpAll(loadLuminaFonts);

  for (final scene in scenes) {
    group(scene.name, () {
      for (final (theme, name, size) in _looks) {
        testWidgets('${theme.name} $name em claro e em escuro', (tester) async {
          final issues = <String>[];
          final layout = await collectFlutterErrors(() async {
            for (final mode in [ThemeMode.light, ThemeMode.dark]) {
              if (mode == ThemeMode.light || !scene.followsTheme) {
                await tester.pumpWidget(const SizedBox());
                await openLumina(
                  tester,
                  scene.home(),
                  size: size,
                  mode: mode,
                  colorTheme: theme,
                  route: scene.route,
                  settle: scene.settle,
                );
                await scene.open?.call(tester);
              } else {
                await _switchTo(tester, mode);
              }
              Future<List<String>> look() async => [
                ...await contrastIssues(tester),
                ...await outlineIssues(tester),
              ];
              final seen = scene.settle
                  ? await alongTheScroll(tester, look)
                  : await look();
              issues.addAll(seen.map((issue) => '${mode.name}: $issue'));
            }
            issues.addAll(await _touch(tester, scene));
            if (scene.settle) issues.addAll(await scrollEndIssues(tester));
          });
          expect([...layout, ...issues], isEmpty);
        });
      }
    });
  }
}
