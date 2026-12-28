import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/domain/models/avatar_catalog.dart';
import 'package:lumina/domain/models/avatar_defaults.dart';
import 'package:lumina/domain/models/avatar_recipe.dart';
import 'package:lumina/domain/models/saved_avatar.dart';
import 'package:lumina/features/avatars/avatar_editor.dart';
import 'package:lumina/features/avatars/avatars_screen.dart';
import 'package:lumina/shared/avatars/avatar_view.dart';
import 'package:lumina/shared/widgets/lumina_illustrations.dart';

import 'hardening_support.dart';

SavedAvatar _animal(String id, String name, {String owner = 'u1'}) =>
    SavedAvatar(
      id: id,
      ownerId: owner,
      name: name,
      recipe: defaultAnimalAvatar(name, species: AvatarCatalog.cat),
    );

Future<AuditHousehold> _open(
  WidgetTester tester, {
  List<SavedAvatar> avatars = const [],
  String route = AppRoutes.avatars,
  Object? listError,
}) async {
  final home = AuditHousehold();
  home.avatars
    ..avatars.clear()
    ..avatars.addAll(avatars)
    ..listError = listError;
  await openLumina(tester, home, route: route);
  return home;
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadLuminaFonts);

  testWidgets('da conta chega-se aos avatares, e cria-se o meu', (
    tester,
  ) async {
    final home = await _open(tester, route: AppRoutes.account);
    await tapKey(tester, 'account-avatars');
    expect(find.text('Ainda não criaste o teu avatar.'), findsOneWidget);
    expect(
      find.text('Quem partilha um espaço contigo vê o teu avatar.'),
      findsOneWidget,
    );
    await tapKey(tester, 'avatars-mine');
    final before = tester
        .widget<LuminaAvatarEditor>(find.byType(LuminaAvatarEditor))
        .initialRecipe;
    expect((before as PersonAvatarRecipe).ageBand, AvatarAgeBand.adulto);
    await _tap(tester, AvatarEditorKeys.surprise);
    await _tap(tester, AvatarEditorKeys.save);
    expect(find.text('Avatar guardado'), findsOneWidget);
    final saved = home.avatars.avatars.single;
    expect(saved.isPerson, isTrue);
    expect(saved.recipe, isNot(before));
    // Já guardado, sai sem perguntar e a lista mostra-o.
    await _tap(tester, AvatarEditorKeys.back);
    expect(find.text('Editar o meu avatar'), findsOneWidget);
    expect(
      tester
          .widget<LuminaLayeredAvatar>(find.byType(LuminaLayeredAvatar))
          .recipe,
      saved.recipe,
    );
  });

  testWidgets('sair com alterações pergunta, venha a saída de onde vier', (
    tester,
  ) async {
    final home = await _open(tester);
    await tapKey(tester, 'avatars-mine');
    await _tap(tester, AvatarEditorKeys.surprise);
    await _tap(tester, AvatarEditorKeys.back);
    await _tap(tester, const ValueKey('avatar-editor-keep-editing'));
    expect(find.byType(LuminaAvatarEditor), findsOneWidget);
    // O botão de voltar do sistema.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, const ValueKey('avatar-editor-leave'));
    expect(find.byType(LuminaAvatarEditor), findsNothing);
    expect(find.byType(AvatarsScreen), findsOneWidget);
    expect(home.avatars.avatars, isEmpty);
  });

  testWidgets('falhar a guardar mantém as escolhas e deixa repetir', (
    tester,
  ) async {
    final home = await _open(tester);
    await tapKey(tester, 'avatars-mine');
    home.avatars.saveError = StateError('falha');
    await _tap(tester, AvatarEditorKeys.surprise);
    await _tap(tester, AvatarEditorKeys.save);
    expect(home.avatars.avatars, isEmpty);
    home.avatars.saveError = null;
    await _tap(tester, AvatarEditorKeys.retry);
    expect(home.avatars.avatars, hasLength(1));
  });

  testWidgets('junta um animal com nome e espécie e abre o editor', (
    tester,
  ) async {
    final home = await _open(tester);
    await tapKey(tester, 'avatars-add-animal');
    await tapKey(tester, 'avatars-animal-save');
    expect(find.text('O nome tem de ter entre 1 e 40 letras.'), findsOneWidget);
    expect(home.avatars.avatars, isEmpty);
    await tester.enterText(
      find.byKey(const Key('avatars-animal-name')),
      ' Farrusca ',
    );
    await tapKey(tester, 'avatars-species-gato');
    await tapKey(tester, 'avatars-animal-save');
    final animal = home.avatars.avatars.single;
    expect(animal.name, 'Farrusca');
    expect((animal.recipe as AnimalAvatarRecipe).species, AvatarCatalog.cat);
    expect(find.text('Avatar de Farrusca'), findsOneWidget);
    await _tap(tester, AvatarEditorKeys.surprise);
    await _tap(tester, AvatarEditorKeys.save);
    expect(home.avatars.avatars.single.recipe, isNot(animal.recipe));
    expect(home.avatars.avatars.single.name, 'Farrusca');
  });

  testWidgets('muda o nome de um animal e apaga-o depois de confirmar', (
    tester,
  ) async {
    final home = await _open(tester, avatars: [_animal('a1', 'Bolota')]);
    await tapKey(tester, 'avatars-animal-menu-a1');
    await tapKey(tester, 'avatars-animal-rename-a1');
    await tester.enterText(
      find.byKey(const Key('avatars-animal-name')),
      'Bolinha',
    );
    await tapKey(tester, 'avatars-animal-save');
    expect(find.text('Bolinha'), findsOneWidget);

    await tapKey(tester, 'avatars-animal-menu-a1');
    await tapKey(tester, 'avatars-animal-delete-a1');
    expect(find.text('Apagar Bolinha?'), findsOneWidget);
    await tapKey(tester, 'avatars-delete-cancel');
    expect(home.avatars.avatars, hasLength(1));
    await tapKey(tester, 'avatars-animal-menu-a1');
    await tapKey(tester, 'avatars-animal-delete-a1');
    await tapKey(tester, 'avatars-delete-confirm');
    expect(home.avatars.avatars, isEmpty);
    expect(find.text('Animal apagado'), findsOneWidget);
  });

  testWidgets('com 10 animais não se junta mais nenhum', (tester) async {
    await _open(
      tester,
      avatars: [
        for (var i = 0; i < kMaxAnimalAvatars; i++) _animal('a$i', 'Bicho $i'),
      ],
    );
    expect(find.byKey(const Key('avatars-add-animal')), findsNothing);
    expect(find.text('Chegaste ao limite de 10 animais.'), findsOneWidget);
  });

  testWidgets('os avatares dos outros não estão na minha lista', (
    tester,
  ) async {
    await _open(tester, avatars: [_animal('a1', 'Tareco', owner: 'u2')]);
    expect(find.text('Tareco'), findsNothing);
    expect(find.text('Junta os animais que vivem contigo.'), findsOneWidget);
  });

  testWidgets('não se edita um animal que é de outra pessoa', (tester) async {
    await _open(
      tester,
      avatars: [_animal('a1', 'Tareco', owner: 'u2')],
      route: AppRoutes.animalAvatar('a1'),
    );
    expect(find.text('Este animal já não existe.'), findsOneWidget);
    expect(find.byType(LuminaAvatarEditor), findsNothing);
  });

  testWidgets('sem conseguir ler deixa tentar outra vez', (tester) async {
    final home = await _open(tester, listError: StateError('falha'));
    expect(find.text('Não foi possível abrir os avatares.'), findsOneWidget);
    home.avatars.listError = null;
    await tester.tap(find.text('Tentar outra vez'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('avatars-mine')), findsOneWidget);
  });

  testWidgets('nos Membros cada pessoa aparece com o avatar que criou', (
    tester,
  ) async {
    final recipe = defaultPersonAvatar('outra-pessoa');
    await _open(
      tester,
      avatars: [SavedAvatar(id: 'p', ownerId: 'u1', recipe: recipe)],
      route: AppRoutes.members,
    );
    final mine = find.byWidgetPredicate(
      (w) => w is LuminaMemberAvatar && w.userId == 'u1',
    );
    Finder drawn(Finder of) =>
        find.descendant(of: of, matching: find.byType(LuminaLayeredAvatar));
    expect(
      tester.widget<LuminaLayeredAvatar>(drawn(mine).first).recipe,
      recipe,
    );
    // Quem não criou o seu fica com o desenho de sempre.
    final others = find.byWidgetPredicate(
      (w) => w is LuminaMemberAvatar && w.userId != 'u1',
      skipOffstage: false,
    );
    expect(others, findsWidgets);
    expect(drawn(others), findsNothing);
  });
}
