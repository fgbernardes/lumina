import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/features/avatar_editor/avatar_catalog.dart';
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
        locale: const Locale('pt', 'PT'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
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

  AvatarEditorStrings strings(WidgetTester tester) {
    return AvatarEditorStrings.of(
      tester.element(find.byType(LuminaAvatarEditor)),
    );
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
    expect(find.text(strings(tester).saving), findsOneWidget);
    expect(find.text(strings(tester).saved), findsNothing);
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text(strings(tester).saveFailed), findsOneWidget);
    expect(find.text(strings(tester).retry), findsOneWidget);
    expect(calls, 1);

    fail = false;
    await tester.tap(find.byKey(AvatarEditorKeys.retry));
    await tester.pump();
    expect(find.text(strings(tester).saved), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text(strings(tester).saved), findsOneWidget);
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
    expect(find.text(strings(tester).saved), findsOneWidget);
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
    expect(find.text(strings(tester).noChanges), findsOneWidget);
    expect(find.text(strings(tester).nothingToUndo), findsOneWidget);

    await tester.tap(find.byKey(AvatarEditorKeys.back));
    await tester.pumpAndSettle();
    expect(find.text(strings(tester).leaveTitle), findsNothing);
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
    expect(find.text(strings(tester).leaveTitle), findsOneWidget);
    expect(find.text(strings(tester).keepEditing), findsOneWidget);
    expect(find.text(strings(tester).leave), findsOneWidget);

    await tester.tap(find.text(strings(tester).keepEditing));
    await tester.pumpAndSettle();
    expect(find.text(strings(tester).leaveTitle), findsNothing);
    expect(cancelled, 1);

    await tester.tap(find.byKey(AvatarEditorKeys.back));
    await tester.pumpAndSettle();
    await tester.tap(find.text(strings(tester).leave));
    await tester.pumpAndSettle();
    expect(cancelled, 2);
  });

  testWidgets('o voltar do sistema pede confirmação quando há alterações', (
    tester,
  ) async {
    var cancelled = 0;
    await pumpEditor(
      tester,
      size: const Size(360, 800),
      theme: LuminaTheme.light(),
      onCancel: () => cancelled += 1,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(strings(tester).leaveTitle), findsNothing);
    expect(cancelled, 1);

    await pumpEditor(
      tester,
      size: const Size(360, 800),
      theme: LuminaTheme.light(),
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
    final other = body == 'avatar-corpo-01'
        ? 'avatar-corpo-02'
        : 'avatar-corpo-01';
    final card = find.byKey(AvatarEditorKeys.option(other));
    await tester.ensureVisible(card);
    await tester.tap(card);
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(strings(tester).leaveTitle), findsOneWidget);
    expect(cancelled, 1);

    await tester.tap(find.text(strings(tester).keepEditing));
    await tester.pumpAndSettle();
    expect(find.text(strings(tester).leaveTitle), findsNothing);
  });

  testWidgets('uma initialRecipe nova atualiza o controlador', (tester) async {
    final first = defaultPersonAvatar('ana').withHair('avatar-cabelo-01');
    final second = defaultPersonAvatar('nuno').withHair('avatar-cabelo-05');
    var recipe = first;
    late StateSetter setRecipe;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt', 'PT'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: StatefulBuilder(
          builder: (context, setState) {
            setRecipe = setState;
            return LuminaAvatarEditor(
              initialRecipe: recipe,
              onSave: (_) async {},
              onCancel: () {},
            );
          },
        ),
      ),
    );
    await tester.pump();

    final current =
        (tester
                    .widget<AvatarEditorProvisionalPreview>(
                      find.byType(AvatarEditorProvisionalPreview),
                    )
                    .recipe
                as PersonAvatarRecipe)
            .layers
            .body;
    final other = current == 'avatar-corpo-03'
        ? 'avatar-corpo-01'
        : 'avatar-corpo-03';
    final card = find.byKey(AvatarEditorKeys.option(other));
    await tester.ensureVisible(card);
    await tester.tap(card);
    await tester.pump();
    expect(find.text(strings(tester).undo), findsWidgets);

    setRecipe(() => recipe = second);
    await tester.pump();

    final shown =
        tester
                .widget<AvatarEditorProvisionalPreview>(
                  find.byType(AvatarEditorProvisionalPreview),
                )
                .recipe
            as PersonAvatarRecipe;
    expect(shown.layers.hair, 'avatar-cabelo-05');
    expect(shown.layers.body, second.layers.body);
    expect(find.text(strings(tester).nothingToUndo), findsOneWidget);
  });

  testWidgets('o calçado deixa escolher e guardar a cor', (tester) async {
    await pumpEditor(
      tester,
      size: const Size(800, 900),
      theme: LuminaTheme.light(),
    );
    final shoesTab = find.byKey(AvatarEditorKeys.category('shoes'));
    await tester.ensureVisible(shoesTab);
    await tester.tap(shoesTab);
    await tester.pump();
    expect(find.text(strings(tester).shoesColor), findsOneWidget);

    final before =
        (tester
                    .widget<AvatarEditorProvisionalPreview>(
                      find.byType(AvatarEditorProvisionalPreview),
                    )
                    .recipe
                as PersonAvatarRecipe)
            .colors
            .shoes;
    final pick = before == 'roupa-coral' ? 'roupa-azul' : 'roupa-coral';
    final swatch = find.byKey(AvatarEditorKeys.option('shoes-$pick'));
    await tester.ensureVisible(swatch);
    await tester.tap(swatch);
    await tester.pump();
    final after =
        (tester
                    .widget<AvatarEditorProvisionalPreview>(
                      find.byType(AvatarEditorProvisionalPreview),
                    )
                    .recipe
                as PersonAvatarRecipe)
            .colors
            .shoes;
    expect(after, pick);
  });
}
