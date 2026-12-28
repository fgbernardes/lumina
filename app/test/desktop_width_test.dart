import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/core/theme/lumina_tokens.dart';
import 'package:lumina/core/theme/lumina_widgets.dart';
import 'package:lumina/shared/widgets/lumina_page_list.dart';

import 'hardening_scenes.dart';
import 'hardening_support.dart';

/// Web de computador: o conteúdo tem largura máxima, reparte-se por duas
/// colunas a partir de 1024 px e nenhum botão atravessa o ecrã.
void main() {
  setUpAll(loadLuminaFonts);

  const fullHd = Size(1920, 1080);

  Iterable<Element> buttons() => find
      .byWidgetPredicate(
        (w) => w is FilledButton || w is OutlinedButton || w is ElevatedButton,
      )
      .evaluate();

  for (final size in [webDesktop, fullHd]) {
    for (final scene in [
      ...auditScreens,
      ...auditErrorScreens,
      ...auditOverlays,
    ]) {
      testWidgets('${scene.name}: larguras em $size', (tester) async {
        await openLumina(
          tester,
          scene.home(),
          size: size,
          route: scene.route,
          settle: scene.settle,
        );
        await scene.open?.call(tester);

        for (final button in buttons()) {
          expect(
            (button.renderObject! as RenderBox).size.width,
            lessThanOrEqualTo(440),
            reason: 'botão esticado: ${button.widget.key ?? button.widget}',
          );
        }
        final content = find
            .byWidgetPredicate(
              (w) => w is LuminaCard || w is ListTile || w is TextField,
            )
            .evaluate();
        for (final piece in content) {
          expect(
            (piece.renderObject! as RenderBox).size.width,
            lessThanOrEqualTo(LuminaTokens.contentMaxWidth),
            reason: 'conteúdo largo demais: ${piece.widget.key}',
          );
        }
      });
    }
  }

  testWidgets('a roda do rato desloca a lista também nas margens', (
    tester,
  ) async {
    await openLumina(
      tester,
      AuditHousehold(),
      size: fullHd,
      route: AppRoutes.tasks,
    );
    final list = find.byType(LuminaPageList);
    expect(tester.getSize(list).width, greaterThan(1600));
    final right = tester.getTopRight(find.byType(LuminaCard).first).dx;
    expect(right, lessThan(1700));
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position;
    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: Offset(1890, 600),
        scrollDelta: Offset(0, 120),
      ),
    );
    await tester.pump();
    expect(position.pixels, greaterThan(0));
  });

  Future<bool> sideBySide(
    WidgetTester tester,
    double width, {
    double textScale = 1,
  }) async {
    await openLumina(
      tester,
      AuditHousehold(),
      size: Size(width, 900),
      textScale: textScale,
      route: AppRoutes.tasks,
    );
    final row = find.byType(LuminaCardGrid).first;
    final cards = find.descendant(of: row, matching: find.byType(LuminaCard));
    return tester.getTopLeft(cards.at(0)).dy ==
        tester.getTopLeft(cards.at(1)).dy;
  }

  testWidgets('duas colunas só a partir de 1024 px e sem letra grande', (
    tester,
  ) async {
    expect(await sideBySide(tester, 1023), isFalse);
    expect(await sideBySide(tester, 1024), isTrue);
    expect(await sideBySide(tester, 1280, textScale: 2), isFalse);
  });
}
