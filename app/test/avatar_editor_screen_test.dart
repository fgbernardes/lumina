import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/features/avatar_editor/avatar_defaults.dart';
import 'package:lumina/features/avatar_editor/avatar_editor.dart';
import 'package:lumina/features/avatar_editor/avatar_editor_preview.dart';
import 'package:lumina/features/avatar_editor/avatar_editor_strings.dart';
import 'package:lumina/features/avatar_editor/avatar_recipe.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpEditor(
    WidgetTester tester, {
    required Size size,
    required ThemeData theme,
    double textScale = 1,
    bool isNew = false,
    AvatarRecipe? recipe,
    Future<void> Function(AvatarRecipe recipe)? onSave,
    VoidCallback? onCancel,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: LuminaAvatarEditor(
            initialRecipe: recipe ?? defaultPersonAvatar('teste'),
            isNew: isNew,
            onSave: onSave ?? (_) async {},
            onCancel: onCancel,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void expectNoOverflow(WidgetTester tester) {
    expect(tester.takeException(), isNull);
  }

  testWidgets('a 360 dp a prévia fica por cima, nos dois temas', (
    tester,
  ) async {
    for (final theme in [LuminaTheme.light(), LuminaTheme.dark()]) {
      await pumpEditor(tester, size: const Size(360, 800), theme: theme);
      expect(find.byKey(AvatarEditorKeys.layoutColumn), findsOneWidget);
      expect(find.byKey(AvatarEditorKeys.layoutWide), findsNothing);
      final preview = tester.getRect(find.byKey(AvatarEditorKeys.preview));
      final options = tester.getRect(find.byKey(AvatarEditorKeys.options));
      expect(preview.bottom, lessThanOrEqualTo(options.top + 1));
      expectNoOverflow(tester);
    }
  });

  testWidgets('a 1280 px há três zonas, nos dois temas', (tester) async {
    for (final theme in [LuminaTheme.light(), LuminaTheme.dark()]) {
      await pumpEditor(tester, size: const Size(1280, 800), theme: theme);
      expect(find.byKey(AvatarEditorKeys.layoutWide), findsOneWidget);
      expect(find.byKey(AvatarEditorKeys.layoutColumn), findsNothing);
      final categories = tester.getTopLeft(
        find.byKey(AvatarEditorKeys.categories),
      );
      final preview = tester.getTopLeft(find.byKey(AvatarEditorKeys.preview));
      final options = tester.getTopLeft(find.byKey(AvatarEditorKeys.options));
      expect(categories.dx, lessThan(preview.dx));
      expect(preview.dx, lessThan(options.dx));
      expectNoOverflow(tester);
    }
  });

  testWidgets('com letra a 200 por cento fica numa coluna sem overflow', (
    tester,
  ) async {
    await pumpEditor(
      tester,
      size: const Size(1280, 900),
      theme: LuminaTheme.light(),
      textScale: 2,
    );
    expect(find.byKey(AvatarEditorKeys.layoutColumn), findsOneWidget);
    expectNoOverflow(tester);

    await pumpEditor(
      tester,
      size: const Size(360, 900),
      theme: LuminaTheme.dark(),
      textScale: 2,
    );
    expect(find.byKey(AvatarEditorKeys.layoutColumn), findsOneWidget);
    expectNoOverflow(tester);
  });

  testWidgets('os alvos têm pelo menos 48 dp', (tester) async {
    await pumpEditor(
      tester,
      size: const Size(360, 800),
      theme: LuminaTheme.light(),
      isNew: true,
    );
    for (final key in [
      AvatarEditorKeys.back,
      AvatarEditorKeys.save,
      AvatarEditorKeys.surprise,
      AvatarEditorKeys.undo,
      AvatarEditorKeys.category('body'),
      AvatarEditorKeys.option('avatar-corpo-01'),
    ]) {
      final target = tester.getSize(find.byKey(key));
      expect(target.width, greaterThanOrEqualTo(48), reason: '$key');
      expect(target.height, greaterThanOrEqualTo(48), reason: '$key');
    }
  });

  testWidgets('a escolha tem visto e estado selecionado', (tester) async {
    await pumpEditor(
      tester,
      size: const Size(360, 800),
      theme: LuminaTheme.light(),
    );
    final card = find.byKey(AvatarEditorKeys.option('avatar-corpo-02'));
    await tester.ensureVisible(card);
    await tester.tap(card);
    await tester.pump();

    expect(
      find.descendant(of: card, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
    final semantics = tester.widget<Semantics>(
      find.descendant(of: card, matching: find.byType(Semantics)).first,
    );
    expect(semantics.properties.selected, isTrue);

    final preview = tester.widget<AvatarEditorProvisionalPreview>(
      find.byType(AvatarEditorProvisionalPreview),
    );
    expect(
      (preview.recipe as PersonAvatarRecipe).layers.body,
      'avatar-corpo-02',
    );
  });

  testWidgets('guardar com sucesso, falha e tentar novamente', (tester) async {
    var fail = true;
    var calls = 0;
    await pumpEditor(
      tester,
      size: const Size(360, 800),
      theme: LuminaTheme.light(),
      isNew: true,
      onSave: (_) async {
        calls += 1;
        await Future<void>.delayed(const Duration(milliseconds: 40));
        if (fail) throw StateError('falhou');
      },
    );

    await tester.tap(find.byKey(AvatarEditorKeys.save));
    await tester.pump();
    expect(find.text(AvatarEditorStrings.saving), findsOneWidget);
    expect(find.text(AvatarEditorStrings.saved), findsNothing);
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text(AvatarEditorStrings.saveFailed), findsOneWidget);
    expect(find.text(AvatarEditorStrings.retry), findsOneWidget);
    expect(calls, 1);

    fail = false;
    await tester.tap(find.byKey(AvatarEditorKeys.retry));
    await tester.pump();
    expect(find.text(AvatarEditorStrings.saved), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text(AvatarEditorStrings.saved), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('dois toques em Guardar chamam onSave uma vez', (tester) async {
    var calls = 0;
    await pumpEditor(
      tester,
      size: const Size(800, 800),
      theme: LuminaTheme.light(),
      isNew: true,
      onSave: (_) async {
        calls += 1;
        await Future<void>.delayed(const Duration(milliseconds: 300));
      },
    );
    await tester.tap(find.byKey(AvatarEditorKeys.save));
    await tester.tap(find.byKey(AvatarEditorKeys.save));
    await tester.pump();
    expect(calls, 1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(AvatarEditorStrings.saved), findsOneWidget);
    expect(calls, 1);
  });

  testWidgets('sair sem alterações chama onCancel, com alterações pergunta', (
    tester,
  ) async {
    var cancelled = 0;
    await pumpEditor(
      tester,
      size: const Size(360, 800),
      theme: LuminaTheme.light(),
      onCancel: () => cancelled += 1,
    );
    expect(find.text(AvatarEditorStrings.noChanges), findsOneWidget);
    expect(find.text(AvatarEditorStrings.nothingToUndo), findsOneWidget);

    await tester.tap(find.byKey(AvatarEditorKeys.back));
    await tester.pumpAndSettle();
    expect(find.text(AvatarEditorStrings.leaveTitle), findsNothing);
    expect(cancelled, 1);

    await pumpEditor(
      tester,
      size: const Size(360, 800),
      theme: LuminaTheme.dark(),
      onCancel: () => cancelled += 1,
    );
    final body =
        (tester
                    .widget<AvatarEditorProvisionalPreview>(
                      find.byType(AvatarEditorProvisionalPreview),
                    )
                    .recipe
                as PersonAvatarRecipe)
            .layers
            .body;
    final other = body == 'avatar-corpo-03'
        ? 'avatar-corpo-01'
        : 'avatar-corpo-03';
    final card = find.byKey(AvatarEditorKeys.option(other));
    await tester.ensureVisible(card);
    await tester.tap(card);
    await tester.pump();
    await tester.tap(find.byKey(AvatarEditorKeys.back));
    await tester.pumpAndSettle();
    expect(find.text(AvatarEditorStrings.leaveTitle), findsOneWidget);
    expect(find.text(AvatarEditorStrings.keepEditing), findsOneWidget);
    expect(find.text(AvatarEditorStrings.leave), findsOneWidget);

    await tester.tap(find.text(AvatarEditorStrings.keepEditing));
    await tester.pumpAndSettle();
    expect(find.text(AvatarEditorStrings.leaveTitle), findsNothing);
    expect(cancelled, 1);

    await tester.tap(find.byKey(AvatarEditorKeys.back));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AvatarEditorStrings.leave));
    await tester.pumpAndSettle();
    expect(cancelled, 2);
  });
}
