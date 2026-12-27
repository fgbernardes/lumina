import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/core/theme/lumina_widgets.dart';
import 'package:lumina/shared/widgets/lumina_dialogs.dart';
import 'package:lumina/shared/widgets/lumina_illustrations.dart';
import 'package:lumina/shared/widgets/lumina_item_card.dart';

import 'hardening_support.dart';

/// Linguagem visual da 1.0 nos ecrãs secundários, com as letras verdadeiras.
void main() {
  setUpAll(loadLuminaFonts);

  Future<void> open(
    WidgetTester tester,
    String route, {
    Size size = commonPhone,
  }) => openLumina(tester, AuditHousehold(), size: size, route: route);

  for (final theme in [LuminaTheme.light(), LuminaTheme.dark()]) {
    test('diálogos e folhas escurecem o fundo (${theme.brightness.name})', () {
      expect(theme.dialogTheme.barrierColor!.a, greaterThanOrEqualTo(0.4));
      expect(
        theme.bottomSheetTheme.modalBarrierColor!.a,
        greaterThanOrEqualTo(0.4),
      );
    });
  }

  testWidgets('o menu do painel escurece o fundo e fecha ao tocar fora', (
    tester,
  ) async {
    await open(tester, AppRoutes.dashboard);
    await tapKey(tester, 'dash-more-menu');
    expect(find.text('Membros'), findsOneWidget);
    final barrier = tester.widget<AnimatedModalBarrier>(
      find.byType(AnimatedModalBarrier).last,
    );
    expect(barrier.color.value!.a, greaterThanOrEqualTo(0.4));
    await tester.tapAt(const Offset(180, 40));
    await tester.pumpAndSettle();
    expect(find.text('Membros'), findsNothing);
    expect(find.byKey(const Key('dash-more-menu')), findsOneWidget);
  });

  testWidgets('formulários e confirmações têm o mesmo cabeçalho', (
    tester,
  ) async {
    await open(tester, AppRoutes.spaces);
    await tapKey(tester, 'space-create');
    expect(find.byType(LuminaDialogTitle), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await open(tester, AppRoutes.tasks);
    await tapKey(tester, 'task-tile-t1');
    await tapKey(tester, 'task-cancel');
    expect(find.byType(LuminaDialogTitle), findsOneWidget);
  });

  for (final size in [narrowPhone, commonPhone, webDesktop]) {
    testWidgets('O meu dia: os nomes dos cartões leem-se inteiros em $size', (
      tester,
    ) async {
      await open(tester, AppRoutes.dashboard, size: size);
      final label = find.text('Compras que adicionaste por comprar');
      await tester.ensureVisible(label);
      final text = tester.renderObject<RenderParagraph>(label);
      expect(text.didExceedMaxLines, isFalse);
      expect(text.size.height, greaterThanOrEqualTo(text.textSize.height));
      final card = tester.getRect(
        find.ancestor(of: label, matching: find.byType(LuminaCard)),
      );
      expect(card.contains(tester.getRect(label).bottomRight), isTrue);
    });
  }

  testWidgets('Membros: o nome fica acima de «Pontos», não espremido ao lado', (
    tester,
  ) async {
    await open(tester, AppRoutes.members);
    final name = tester.getRect(find.text('Constança Figueiredo').first);
    final points = tester.getRect(find.text('Pontos').first);
    expect(points.top, greaterThanOrEqualTo(name.bottom));
    // Uma só linha: nada partido.
    expect(name.height, lessThan(40));
  });

  testWidgets('Despesas: os pormenores usam a largura toda do cartão', (
    tester,
  ) async {
    await open(tester, AppRoutes.expenses);
    final card = find.byType(LuminaItemCard).first;
    final details = find.descendant(
      of: card,
      matching: find.textContaining('Pago por'),
    );
    expect(
      tester.getTopLeft(details).dx - tester.getTopLeft(card).dx,
      lessThan(24),
    );
    expect(
      tester.renderObject<RenderBox>(details).constraints.maxWidth,
      greaterThan(tester.getSize(card).width * 0.85),
    );
  });

  testWidgets('Tarefa: o estado, os pontos e as pessoas veem-se em cartões', (
    tester,
  ) async {
    await open(tester, AppRoutes.tasks);
    await tapKey(tester, 'task-tile-t1');
    expect(find.text('Onde, quando e quem'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('task-points')),
        matching: find.text('100 pontos'),
      ),
      findsOneWidget,
    );
    await reveal(tester, 'task-cpe-section');
    expect(
      find.descendant(
        of: find.byKey(const Key('task-cpe-section')),
        matching: find.byType(LuminaMemberAvatar),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('Regra da Luma: cada pessoa aparece com o seu avatar', (
    tester,
  ) async {
    await open(tester, AppRoutes.luma);
    await tapKey(tester, 'luma-add-rule');
    expect(
      find.descendant(
        of: find.byType(LuminaFormDialog),
        matching: find.byType(LuminaMemberAvatar),
      ),
      findsNWidgets(find.byType(CheckboxListTile).evaluate().length),
    );
  });
}
