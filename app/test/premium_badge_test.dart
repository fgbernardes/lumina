import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/core/theme/lumina_palette.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/shared/widgets/premium_badge.dart';

import 'fakes.dart';
import 'hardening_support.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

Future<void> _pump(
  WidgetTester tester,
  Widget badge, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  double width = 320,
}) => tester.pumpWidget(
  localized(
    child: Theme(
      data: brightness == Brightness.light
          ? LuminaTheme.light()
          : LuminaTheme.dark(),
      child: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: Center(child: badge),
            ),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  final t = AppLocalizationsPtPt();
  setUpAll(loadLuminaFonts);

  testWidgets('tem ícone e o texto «Artigo premium»', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const PremiumBadge());
    expect(t.premiumBadgeLabel, 'Artigo premium');
    expect(find.text('Artigo premium'), findsOneWidget);
    expect(find.byIcon(Icons.workspace_premium_rounded), findsOneWidget);
    expect(find.bySemanticsLabel('Artigo premium'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('numa Edição Especial continua a dizer que é premium', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const PremiumBadge(editionName: 'Lumina AVA'));
    const label = 'Artigo premium, incluído na edição Lumina AVA';
    expect(find.text(label), findsOneWidget);
    expect(find.bySemanticsLabel(label), findsOneWidget);
    handle.dispose();
  });

  testWidgets('o compacto só mostra o ícone e diz o resto por palavras', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const PremiumBadge.compact());
    expect(find.text('Artigo premium'), findsNothing);
    expect(find.bySemanticsLabel('Artigo premium'), findsOneWidget);
    await tester.longPress(find.byType(PremiumBadge));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Artigo premium'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    handle.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets('cabe a 320 px com letra a 200%: ${brightness.name}', (
      tester,
    ) async {
      await _pump(
        tester,
        const PremiumBadge(editionName: 'Lumina AVA'),
        brightness: brightness,
        textScale: 2,
        width: 200,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(PremiumBadge)).width,
        lessThanOrEqualTo(200),
      );
    });
  }

  test('o texto e o contorno leem-se em todos os temas', () {
    for (final theme in LuminaColorTheme.values) {
      for (final brightness in Brightness.values) {
        final palette = theme.of(brightness);
        for (final ground in [palette.amberShine, palette.amber]) {
          expect(
            _contrast(palette.onAmber, ground),
            greaterThanOrEqualTo(4.5),
            reason: '${theme.key} ${brightness.name}',
          );
        }
        // O selo distingue-se do cartão pelo contorno ou pelo fundo.
        expect(
          [
            _contrast(palette.onAmber, palette.card),
            _contrast(palette.amber, palette.card),
          ].reduce((a, b) => a > b ? a : b),
          greaterThanOrEqualTo(3),
          reason: '${theme.key} ${brightness.name}',
        );
      }
    }
  });
}
