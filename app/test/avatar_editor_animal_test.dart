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

  Future<void> pumpAnimal(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 900);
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
        theme: LuminaTheme.light(),
        home: LuminaAvatarEditor(
          initialRecipe: defaultAnimalAvatar(
            'pipo',
            species: AvatarCatalog.dog,
          ),
          isNew: true,
          onSave: (_) async {},
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    final finder = find.byKey(key);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  AnimalAvatarRecipe previewOf(WidgetTester tester) {
    return tester
            .widget<AvatarEditorProvisionalPreview>(
              find.byType(AvatarEditorProvisionalPreview),
            )
            .recipe
        as AnimalAvatarRecipe;
  }

  testWidgets('mostra as categorias do animal e não as da pessoa', (
    tester,
  ) async {
    await pumpAnimal(tester);
    final strings = AvatarEditorStrings.of(
      tester.element(find.byType(LuminaAvatarEditor)),
    );
    expect(find.text(strings.catSpecies), findsWidgets);
    expect(find.text(strings.catShape), findsWidgets);
    expect(find.text(strings.catCoat), findsWidgets);
    expect(find.text(strings.catEyes), findsWidgets);
    expect(find.text(strings.catAccessories), findsWidgets);
    expect(find.text(strings.catBeard), findsNothing);
    expect(find.text(strings.catClothes), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mudar a espécie troca a base e a forma e mantém o resto', (
    tester,
  ) async {
    await pumpAnimal(tester);
    final before = previewOf(tester);

    await tapKey(tester, AvatarEditorKeys.category('accessories'));
    await tapKey(tester, AvatarEditorKeys.option(AvatarCatalog.collarId));

    await tapKey(tester, AvatarEditorKeys.category('species'));
    await tapKey(tester, AvatarEditorKeys.option(AvatarCatalog.cat));

    final after = previewOf(tester);
    expect(after.species, AvatarCatalog.cat);
    expect(after.layers.base, 'animal-gato-base');
    expect(after.layers.shape, startsWith('animal-gato-forma'));
    expect(after.layers.collar, AvatarCatalog.collarId);
    expect(after.coat, before.coat);
    expect(after.colors.eyes, before.colors.eyes);
    expect(after.layers.eyes, before.layers.eyes);
  });

  testWidgets('cada tipo de pelagem só mostra as cores permitidas', (
    tester,
  ) async {
    await pumpAnimal(tester);
    await tapKey(tester, AvatarEditorKeys.category('coat'));

    expect(
      find.byKey(AvatarEditorKeys.option('pelagem-laranja')),
      findsOneWidget,
    );
    expect(find.byKey(AvatarEditorKeys.option('pelagem-bege')), findsNothing);
    expect(find.text('Laranja'), findsWidgets);

    await tapKey(tester, AvatarEditorKeys.option('coat-bicolor'));

    expect(
      find.byKey(AvatarEditorKeys.option('pelagem-laranja')),
      findsNothing,
    );
    expect(
      find.byKey(AvatarEditorKeys.option('bicolor-pelagem-preto')),
      findsOneWidget,
    );
    expect(
      find.byKey(AvatarEditorKeys.option('bicolor-pelagem-castanho')),
      findsOneWidget,
    );
    expect(
      find.byKey(AvatarEditorKeys.option('bicolor-pelagem-bege')),
      findsOneWidget,
    );
    expect(find.text('Laranja'), findsNothing);
    expect(find.text('Cinzento'), findsNothing);

    final bicolor = previewOf(tester);
    expect(bicolor.coat.kind, 'bicolor');
    expect(bicolor.coat.colors.first, 'pelagem-branco');
    expect(bicolor.coat.maskId, AvatarCatalog.maskBicolor);

    await tapKey(tester, AvatarEditorKeys.option('coat-tricolor'));
    expect(
      find.byKey(
        AvatarEditorKeys.option('tricolor-pelagem-preto-pelagem-castanho'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(AvatarEditorKeys.option('bicolor-pelagem-bege')),
      findsNothing,
    );
    expect(previewOf(tester).coat.kind, 'tricolor');
    expect(previewOf(tester).coat.maskId, AvatarCatalog.maskTricolor);
  });
}
