import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/core/theme/lumina_palette.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/core/theme/lumina_tokens.dart';
import 'package:lumina/shared/widgets/lumina_dialogs.dart';

import 'hardening_matrix.dart';
import 'hardening_support.dart';

/// Ecrãs principais, sem os estados repetidos.
const _screens = {
  'O meu dia': AppRoutes.dashboard,
  'Tarefas': AppRoutes.tasks,
  'Compras': AppRoutes.shopping,
  'Despesas': AppRoutes.expenses,
  'Luma': AppRoutes.luma,
  'Membros': AppRoutes.members,
  'Planta': AppRoutes.floorplan,
  'Pontos': AppRoutes.points,
  'Conta': AppRoutes.account,
  'Privacidade': AppRoutes.privacy,
  'Espaços': AppRoutes.spaces,
};

/// Um passo na aba, a rota onde está e o caminho até ao controlo.
typedef _Control = (String route, List<String> path, List<String> targets);

void main() {
  setUpAll(loadLuminaFonts);

  group('alvos de toque de 48 dp', () {
    const controls = <String, _Control>{
      'caixas e menus das tarefas': (
        AppRoutes.tasks,
        [],
        ['task-check-t1', 'tasks-create', 'tasks-refresh'],
      ),
      'caixas e menus das compras': (
        AppRoutes.shopping,
        [],
        ['shopping-check-i1', 'shopping-menu-i1', 'shopping-create'],
      ),
      'menu da despesa': (
        AppRoutes.expenses,
        [],
        ['expenses-menu-e1', 'expenses-create', 'expenses-settle'],
      ),
      'apagar despesa, já dentro do menu': (
        AppRoutes.expenses,
        ['expenses-menu-e1'],
        ['expenses-delete-e1'],
      ),
      'confirmar o apagar': (
        AppRoutes.expenses,
        ['expenses-menu-e1', 'expenses-delete-e1'],
        ['expenses-delete-confirm'],
      ),
      'interruptores e menu dos membros': (
        AppRoutes.members,
        [],
        ['members-my-ranking', 'members-actions-u2', 'members-see-expenses-u3'],
      ),
      'itens do menu do membro': (
        AppRoutes.members,
        ['members-actions-u2'],
        ['members-demote-u2', 'members-remove-u2', 'members-transfer-u2'],
      ),
      'botões da conta': (
        AppRoutes.account,
        [],
        ['account-save', 'account-sign-out', 'account-delete'],
      ),
    };
    for (final MapEntry(key: name, value: (route, path, targets))
        in controls.entries) {
      testWidgets(name, (tester) async {
        final semantics = tester.ensureSemantics();
        await openLumina(
          tester,
          AuditHousehold(),
          size: narrowPhone,
          route: route,
        );
        for (final step in path) {
          await tapKey(tester, step);
        }
        for (final key in targets) {
          final finder = await reveal(tester, key);
          final size = tester.getSize(finder);
          expect(size.width, greaterThanOrEqualTo(44), reason: key);
          expect(size.height, greaterThanOrEqualTo(48), reason: key);
        }
        semantics.dispose();
      });
    }

    testWidgets('apagar uma despesa nunca está à vista no cartão', (
      tester,
    ) async {
      final home = AuditHousehold();
      await openLumina(
        tester,
        home,
        size: narrowPhone,
        route: AppRoutes.expenses,
      );
      expect(find.byKey(const Key('expenses-delete-e1')), findsNothing);
      await tapKey(tester, 'expenses-menu-e1');
      await tapKey(tester, 'expenses-delete-e1');
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(home.expenses.calls.where((c) => c.contains('elete')), isEmpty);
    });
  });

  group('foco por teclado', () {
    for (final MapEntry(key: name, value: route) in _screens.entries) {
      for (final size in [webDesktop, commonPhone]) {
        testWidgets('$name a ${size.width.toInt()}', (tester) async {
          final semantics = tester.ensureSemantics();
          await openLumina(tester, AuditHousehold(), size: size, route: route);
          final stops = await focusWalk(tester);
          expect(stops, isNotEmpty);
          expect(focusIssues(stops), isEmpty);
          semantics.dispose();
        });
      }
    }

    testWidgets('na entrada: email, palavra-passe e só depois entrar', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openLumina(
        tester,
        AuditHousehold()..auth.signedIn = false,
        size: webDesktop,
        route: AppRoutes.auth,
      );
      final stops = [for (final s in await focusWalk(tester)) s.rect];
      double top(String key) => tester.getTopLeft(find.byKey(Key(key))).dy;
      int visit(String key) => stops.indexWhere(
        (r) => r.overlaps(tester.getRect(find.byKey(Key(key)))),
      );
      expect(top('auth-email'), lessThan(top('auth-password')));
      expect(visit('auth-email'), greaterThanOrEqualTo(0));
      expect(visit('auth-email'), lessThan(visit('auth-password')));
      expect(visit('auth-password'), lessThan(visit('auth-submit')));
      semantics.dispose();
    });
  });

  group('letra a 200% com a barra do Android', () {
    for (final MapEntry(key: name, value: route) in _screens.entries) {
      for (final size in [narrowPhone, commonPhone]) {
        testWidgets('$name a ${size.width.toInt()}', (tester) async {
          final semantics = tester.ensureSemantics();
          final issues = <String>[];
          final layout = await collectFlutterErrors(() async {
            await openLumina(
              tester,
              AuditHousehold(),
              size: size,
              route: route,
              textScale: 2,
              systemBarHeight: 48,
            );
            issues
              ..addAll(await alongTheScroll(tester, () => touchIssues(tester)))
              ..addAll(await scrollEndIssues(tester, systemBarHeight: 48));
          });
          expect([...layout, ...issues], isEmpty);
          semantics.dispose();
        });
      }
    }

    testWidgets('num ecrã deitado a data escreve-se em vez de se apontar', (
      tester,
    ) async {
      await openLumina(
        tester,
        AuditHousehold(),
        size: const Size(640, 320),
        route: AppRoutes.tasks,
      );
      await tapKey(tester, 'tasks-create');
      await tapKey(tester, 'task-due');
      expect(find.byType(InputDatePickerFormField), findsOneWidget);
    });
  });

  testWidgets('a janela encolhe de 1920 a 320 sem nada transbordar', (
    tester,
  ) async {
    for (final route in _screens.values) {
      final errors = await collectFlutterErrors(() async {
        await tester.pumpWidget(const SizedBox());
        await openLumina(
          tester,
          AuditHousehold(),
          size: const Size(1920, 1080),
          route: route,
        );
        for (final width in [1280, 1024, 1023, 760, 759, 480, 360, 320]) {
          tester.view.physicalSize =
              Size(width.toDouble(), 700) * tester.view.devicePixelRatio;
          await tester.pumpAndSettle();
        }
      });
      expect(errors, isEmpty, reason: route);
    }
  });

  testWidgets('com o teclado aberto o botão «Criar conta» continua à vista', (
    tester,
  ) async {
    await openLumina(
      tester,
      AuditHousehold()..auth.signedIn = false,
      size: const Size(411, 914),
      route: AppRoutes.auth,
    );
    await tester.tap(find.text('Criar conta').first);
    await tester.pumpAndSettle();
    tester.view.viewInsets = FakeViewPadding(
      bottom: 300 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.showKeyboard(find.byKey(const Key('auth-password')));
    await tester.pumpAndSettle();
    final button = tester.getRect(find.byKey(const Key('auth-submit')));
    expect(button.bottom, lessThanOrEqualTo(914 - 300));
  });

  testWidgets('o clique a mais num diálogo não chega ao ecrã de baixo', (
    tester,
  ) async {
    var below = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => below++,
            child: Center(
              child: TextButton(
                onPressed: () => openDialog<void>(
                  context,
                  builder: (dialog) => Center(
                    child: FilledButton(
                      onPressed: () => closeDialog(dialog),
                      child: const Text('Fechar'),
                    ),
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    final spot = tester.getRect(find.byType(FilledButton)).centerLeft;
    await tester.tapAt(spot + const Offset(4, 0));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('Fechar'), findsNothing);
    expect(below, 0);
    await tester.tapAt(const Offset(20, 20));
    expect(below, 1);
  });

  for (final theme in [LuminaTheme.light(), LuminaTheme.dark()]) {
    testWidgets('um diálogo escurece o fundo (${theme.brightness.name})', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => openDialog<void>(
                context,
                builder: (_) => const AlertDialog(title: Text('Aberto')),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Aberto'), findsOneWidget);
      final barrier = tester.widget<AnimatedModalBarrier>(
        find.byType(AnimatedModalBarrier).last,
      );
      expect(barrier.color.value!.a, greaterThanOrEqualTo(0.4));
    });
  }

  group('cores', () {
    for (final (name, theme) in [
      for (final color in LuminaColorTheme.values) ...[
        ('${color.name} claro', LuminaTheme.light(color)),
        ('${color.name} escuro', LuminaTheme.dark(color)),
      ],
    ]) {
      test('os pares de texto e fundo do tema $name leem-se', () {
        final c = theme.colorScheme;
        final text = {
          'texto': (c.onSurface, c.surface),
          'texto secundário': (c.onSurfaceVariant, c.surface),
          'ação': (c.primary, c.surface),
          'botão cheio': (c.onPrimary, c.primary),
          'erro': (c.error, c.surface),
          'botão de apagar': (c.onError, c.error),
        };
        for (final MapEntry(:key, value: (front, back)) in text.entries) {
          expect(
            contrastRatio(front, back),
            greaterThanOrEqualTo(4.5),
            reason: key,
          );
        }
        expect(contrastRatio(c.outline, c.surface), greaterThanOrEqualTo(3));
      });
    }

    test('o turquesa não é cor de ação sobre fundo claro', () {
      // `secondary` fica de fora: é a cor de marca e nenhum ecrã a usa em ações.
      final c = LuminaTheme.light(LuminaColorTheme.verdeAgua).colorScheme;
      for (final color in [c.primary, c.onSurface, c.outline, c.error]) {
        expect(color, isNot(LuminaTokens.turquesa));
      }
    });
  });

  // Se estas falhassem, a matriz passava sem medir nada.
  group('os próprios testes apanham os erros', () {
    Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.white,
          body: Center(child: child),
        ),
      ),
    );

    testWidgets('um alvo pequeno', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(
        tester,
        SizedBox.square(
          dimension: 30,
          child: GestureDetector(onTap: () {}, child: const Text('ok')),
        ),
      );
      expect(await touchIssues(tester), isNotEmpty);
      semantics.dispose();
    });

    testWidgets('um texto apagado', (tester) async {
      await show(
        tester,
        const Text(
          'quase não se lê',
          style: TextStyle(fontSize: 14, color: Color(0xFFBBBBBB)),
        ),
      );
      expect(await contrastIssues(tester), isNotEmpty);
    });

    test('um dia de calendário demasiado baixo', () {
      expect(isAcceptedCalendarDay('alvo «7, hoje» com 40.6x30'), isFalse);
      expect(isAcceptedCalendarDay('alvo «7, hoje» com 40.6x48'), isTrue);
    });
  });
}
