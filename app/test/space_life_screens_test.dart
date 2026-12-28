import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/domain/models/child_profile.dart';
import 'package:lumina/domain/models/decor_access.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space_animal.dart';
import 'package:lumina/domain/models/space_edition.dart';
import 'package:lumina/domain/models/space_goal.dart';
import 'package:lumina/features/avatars/avatar_editor.dart';
import 'package:lumina/shared/widgets/premium_badge.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'hardening_support.dart';
import 'space_life_fakes.dart';

final _t = AppLocalizationsPtPt();
const _refused = PostgrestException(message: 'x', code: '42501');

Finder _key(String key) => find.byKey(Key(key));

void main() {
  setUpAll(loadLuminaFonts);

  group('Espaço e configurações', () {
    testWidgets('chega-se do painel, no telemóvel e no computador', (
      tester,
    ) async {
      await openLumina(tester, AuditHousehold());
      await tapKey(tester, 'dash-more-menu');
      await tester.tap(find.text(_t.spaceHomeTitle));
      await tester.pumpAndSettle();
      expect(_key('space-goals'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await openLumina(tester, AuditHousehold(), size: webDesktop);
      await tapKey(tester, 'dash-space');
      expect(_key('space-goals'), findsOneWidget);
    });

    testWidgets('num espaço normal não há convite da edição', (tester) async {
      await openLumina(tester, AuditHousehold(), route: AppRoutes.spaceHome);
      expect(_key('space-children'), findsOneWidget);
      expect(_key('space-edition-invite'), findsNothing);
      expect(_key('edition-card'), findsNothing);
    });

    testWidgets('na edição, qualquer admin vê o convite e os textos', (
      tester,
    ) async {
      final home = AuditHousehold()..editions.edition = const SpaceEdition();
      await openLumina(tester, home, route: AppRoutes.spaceHome);
      expect(find.text('Lumina AVA · Edição Especial'), findsOneWidget);
      expect(find.text(_t.editionIncluded), findsOneWidget);
      expect(find.text(_t.editionElsewhere), findsOneWidget);
      expect(find.byType(PremiumBadge), findsOneWidget);
      await tapKey(tester, 'space-edition-invite');
      expect(_key('edition-name'), findsOneWidget);
    });

    testWidgets('quem não é admin não vê crianças nem convite', (tester) async {
      final home = AuditHousehold(role: SpaceRole.member)
        ..editions.edition = const SpaceEdition();
      await openLumina(tester, home, route: AppRoutes.spaceHome);
      expect(_key('space-animals'), findsOneWidget);
      expect(_key('edition-card'), findsOneWidget);
      expect(_key('space-children'), findsNothing);
      expect(_key('space-edition-invite'), findsNothing);
    });
  });

  group('servidor por atualizar', () {
    for (final (name, route) in [
      ('objetivos', AppRoutes.spaceGoals),
      ('animais', AppRoutes.spaceAnimals),
      ('crianças', AppRoutes.spaceChildren),
      ('convite', AppRoutes.editionInvite),
      ('avatar de um animal', AppRoutes.spaceAnimalAvatar('a1')),
    ]) {
      testWidgets('$name: diz que ainda não está disponível', (tester) async {
        final home = AuditHousehold();
        home.goals.listError = missingTable;
        home.spaceAnimals.listError = missingTable;
        home.children.listError = missingTable;
        home.editions.listError = missingFunction;
        await openLumina(tester, home, route: route);
        expect(_key('feature-missing'), findsOneWidget);
        expect(find.text(_t.featureMissingTitle), findsOneWidget);
        expect(find.text(_t.retry), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('resgatar um código também', (tester) async {
      final home = AuditHousehold()..editions.writeError = missingFunction;
      await openLumina(tester, home, route: AppRoutes.redeemCode);
      await tester.enterText(_key('redeem-code'), 'AVAMARIA1');
      await tapKey(tester, 'redeem-submit');
      expect(_key('feature-missing'), findsOneWidget);
    });

    testWidgets('decorar funciona, só sem símbolos nem recompensas', (
      tester,
    ) async {
      final home = AuditHousehold();
      home.decorAccess.listError = missingTable;
      home.editions.listError = missingFunction;
      await openLumina(tester, home, route: AppRoutes.customizeZone('z-k'));
      expect(find.byKey(const Key('decor-item-stove')), findsOneWidget);
      expect(find.byType(PremiumBadge), findsNothing);
      expect(_key('decor-item-tool_board'), findsNothing);
    });

    testWidgets('uma falha de rede continua a dar para tentar outra vez', (
      tester,
    ) async {
      final home = AuditHousehold()..goals.listError = StateError('x');
      await openLumina(tester, home, route: AppRoutes.spaceGoals);
      expect(_key('feature-missing'), findsNothing);
      home.goals.listError = null;
      await tester.tap(find.text(_t.retry));
      await tester.pumpAndSettle();
      expect(_key('goal-light_week'), findsOneWidget);
    });
  });

  group('objetivos', () {
    testWidgets('um membro escolhe, mas só um admin põe em pausa', (
      tester,
    ) async {
      final home = AuditHousehold(role: SpaceRole.member);
      await openLumina(tester, home, route: AppRoutes.spaceGoals);
      await tapKey(tester, 'goal-choose-light_week');
      expect(home.goals.goals.first.active, isTrue);
      expect(find.text(_t.livingGoalProgress(0, 10)), findsOneWidget);
      expect(_key('goal-pause-light_week'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      final admin = AuditHousehold();
      await openLumina(tester, admin, route: AppRoutes.spaceGoals);
      await tapKey(tester, 'goal-choose-light_week');
      await tapKey(tester, 'goal-pause-light_week');
      expect(find.text(_t.goalPaused), findsOneWidget);
      await tapKey(tester, 'goal-choose-light_week');
      expect(admin.goals.goals.first.active, isTrue);
    });

    testWidgets('cumprido: «Fizemos juntos», a recompensa e ninguém à parte', (
      tester,
    ) async {
      final home = AuditHousehold();
      home.goals.goals[2] = const SpaceGoal(
        key: 'tidy_garage',
        target: 5,
        rewardKey: 'tool_board',
        progress: 5,
        started: true,
        completed: true,
      );
      await openLumina(tester, home, route: AppRoutes.spaceGoals);
      expect(find.text('Fizemos juntos: Garagem em ordem!'), findsOneWidget);
      expect(
        find.text('Já podem pôr na planta: Quadro de ferramentas'),
        findsOneWidget,
      );
      expect(find.textContaining('Rui'), findsNothing);
      expect(find.textContaining(longPersonName), findsNothing);
      await tapKey(tester, 'goal-plan-tidy_garage');
      expect(_key('goal-plan-tidy_garage'), findsNothing);
    });

    testWidgets('desligados: explica-se, e o que se fez continua à vista', (
      tester,
    ) async {
      final home = AuditHousehold()..goals.enabled = false;
      await openLumina(tester, home, route: AppRoutes.spaceGoals);
      expect(_key('goals-off'), findsOneWidget);
      expect(_key('goal-light_week'), findsNothing);
    });

    testWidgets('uma recusa aparece em português', (tester) async {
      final home = AuditHousehold()..goals.writeError = _refused;
      await openLumina(tester, home, route: AppRoutes.spaceGoals);
      await tapKey(tester, 'goal-choose-light_week');
      expect(find.text(_t.errorPermission), findsOneWidget);
    });
  });

  group('animais', () {
    const dog = SpaceAnimal(id: 'a1', species: 'cao', name: 'Bobi');

    testWidgets('um membro dá atenção e muda de divisão, e mais nada', (
      tester,
    ) async {
      final home = AuditHousehold(role: SpaceRole.member);
      home.spaceAnimals.animals.add(dog);
      await openLumina(tester, home, route: AppRoutes.spaceAnimals);
      expect(find.text('Bobi está a dormir uma sesta.'), findsOneWidget);
      expect(_key('animal-add'), findsNothing);
      expect(_key('animal-menu-a1'), findsNothing);
      for (final (key, mood) in [
        ('animal-pet-a1', 'Bobi adorou a festa.'),
        ('animal-play-a1', 'Bobi divertiu-se a brincar.'),
        ('animal-feed-a1', 'Bobi ficou de barriga cheia.'),
      ]) {
        home.spaceAnimals.animals[0] = dog;
        await tapKey(tester, key);
        expect(find.text(mood), findsOneWidget);
      }
      await tapKey(tester, 'animal-move-a1');
      await tapKey(tester, 'animal-zone');
      final kitchen = home.floorplan.zones.firstWhere((z) => z.id == 'z-k');
      await tester.tap(find.text(zoneLabel(_t, kitchen.name)).last);
      await tester.pumpAndSettle();
      await tapKey(tester, 'animal-move-save');
      expect(home.spaceAnimals.animals.single.zoneId, 'z-k');
      expect(find.text(_t.animalMoved('Bobi')), findsOneWidget);
      expect(find.text('Cozinha'), findsOneWidget);
    });

    testWidgets('um admin cria, muda o nome, desenha e retira', (tester) async {
      final home = AuditHousehold();
      await openLumina(tester, home, route: AppRoutes.spaceAnimals);
      await tapKey(tester, 'animal-add');
      await tapKey(tester, 'name-dialog-save');
      expect(find.text(_t.avatarsAnimalNameLength), findsOneWidget);
      await tester.enterText(_key('name-dialog-text'), ' Tareco ');
      await tapKey(tester, 'animal-species-gato');
      await tapKey(tester, 'name-dialog-save');
      final cat = home.spaceAnimals.animals.single;
      expect((cat.name, cat.species), ('Tareco', 'gato'));

      await tapKey(tester, 'animal-menu-${cat.id}');
      await tapKey(tester, 'animal-rename-${cat.id}');
      await tester.enterText(_key('name-dialog-text'), 'Bolota');
      await tapKey(tester, 'name-dialog-save');
      expect(find.text('Bolota'), findsOneWidget);

      await tapKey(tester, 'animal-menu-${cat.id}');
      await tapKey(tester, 'animal-edit-${cat.id}');
      await tester.tap(find.byKey(AvatarEditorKeys.surprise));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(AvatarEditorKeys.save));
      await tester.pumpAndSettle();
      expect(home.spaceAnimals.animals.single.recipe, isNotNull);
      await tester.tap(find.byKey(AvatarEditorKeys.back));
      await tester.pumpAndSettle();

      await tapKey(tester, 'animal-menu-${cat.id}');
      await tapKey(tester, 'animal-remove-${cat.id}');
      await tapKey(tester, 'animal-remove-confirm');
      expect(home.spaceAnimals.animals, isEmpty);
      expect(_key('animals-empty'), findsOneWidget);
    });

    testWidgets('com dez já não se juntam mais', (tester) async {
      final home = AuditHousehold();
      home.spaceAnimals.animals.addAll([
        for (var i = 0; i < kMaxSpaceAnimals; i++)
          SpaceAnimal(id: 'x$i', species: 'cao', name: 'Bobi $i'),
      ]);
      await openLumina(
        tester,
        home,
        route: AppRoutes.spaceAnimals,
        size: const Size(400, 4000),
      );
      expect(find.text(_t.animalsFull), findsOneWidget);
      expect(_key('animal-add'), findsNothing);
    });
  });

  group('crianças', () {
    testWidgets('quem não é admin não as vê, nem pelo endereço', (
      tester,
    ) async {
      final home = AuditHousehold(role: SpaceRole.member);
      home.children.children.add(const ChildProfile(id: 'c1', name: 'Zé'));
      for (final route in [
        AppRoutes.spaceChildren,
        AppRoutes.spaceChildAvatar('c1'),
      ]) {
        await openLumina(tester, home, route: route);
        expect(_key('admin-only'), findsOneWidget);
        expect(home.children.reads, 0);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('um adulto cria o perfil só com o nome', (tester) async {
      final home = AuditHousehold();
      await openLumina(tester, home, route: AppRoutes.spaceChildren);
      expect(find.text(_t.childrenHint), findsOneWidget);
      await tapKey(tester, 'child-add');
      expect(find.byType(TextFormField), findsOneWidget);
      await tester.enterText(_key('name-dialog-text'), 'Leonor');
      await tapKey(tester, 'name-dialog-save');
      expect(home.children.children.single.name, 'Leonor');
      expect(find.text('Leonor'), findsOneWidget);
    });

    testWidgets('uma tarefa: feita, confirmada, reaberta e apagada', (
      tester,
    ) async {
      final home = AuditHousehold();
      home.children.children.add(const ChildProfile(id: 'c1', name: 'Zé'));
      await openLumina(tester, home, route: AppRoutes.spaceChildren);
      await tapKey(tester, 'child-task-add-c1');
      await tester.enterText(_key('name-dialog-text'), 'Pôr a mesa');
      await tapKey(tester, 'name-dialog-save');
      ChildTask task() => home.children.children.single.tasks.single;
      final id = task().id;
      await tapKey(tester, 'child-task-next-$id');
      expect(find.text('Feita, falta confirmar'), findsOneWidget);
      await tapKey(tester, 'child-task-next-$id');
      expect(task().status, ChildTaskStatus.confirmed);
      expect(_key('child-task-next-$id'), findsNothing);
      await tapKey(tester, 'child-task-menu-$id');
      await tapKey(tester, 'child-task-reopen-$id');
      expect(task().status, ChildTaskStatus.todo);
      await tapKey(tester, 'child-task-menu-$id');
      await tapKey(tester, 'child-task-delete-$id');
      expect(home.children.children.single.tasks, isEmpty);
    });

    testWidgets('desenhar o avatar e apagar o perfil', (tester) async {
      final home = AuditHousehold();
      home.children.children.add(const ChildProfile(id: 'c1', name: 'Zé'));
      await openLumina(tester, home, route: AppRoutes.spaceChildren);
      await tapKey(tester, 'child-menu-c1');
      await tapKey(tester, 'child-edit-c1');
      expect(find.text(_t.avatarsOf('Zé')), findsOneWidget);
      await tester.tap(find.byKey(AvatarEditorKeys.surprise));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(AvatarEditorKeys.save));
      await tester.pumpAndSettle();
      expect(home.children.children.single.recipe, isNotNull);
      await tester.tap(find.byKey(AvatarEditorKeys.back));
      await tester.pumpAndSettle();
      await tapKey(tester, 'child-menu-c1');
      await tapKey(tester, 'child-delete-c1');
      await tapKey(tester, 'child-delete-confirm');
      expect(home.children.children, isEmpty);
    });
  });

  group('convite da edição', () {
    testWidgets('mostra a pré-visualização e depois o código verdadeiro', (
      tester,
    ) async {
      final home = AuditHousehold()..editions.edition = const SpaceEdition();
      await openLumina(tester, home, route: AppRoutes.editionInvite);
      expect(find.text(_t.editionInvitePreviewEmpty), findsOneWidget);
      await tapKey(tester, 'edition-submit');
      expect(home.editions.invited, isEmpty);
      await tester.enterText(_key('edition-name'), 'Maria');
      await tester.pump();
      expect(find.text('AVAmaria1'), findsOneWidget);
      await tester.enterText(_key('edition-email'), 'maria');
      await tapKey(tester, 'edition-submit');
      expect(find.text(_t.authEmailInvalid), findsOneWidget);
      await tester.enterText(_key('edition-email'), 'maria@exemplo.pt');
      await tapKey(tester, 'edition-submit');
      expect(home.editions.invited, [('Maria', 'maria@exemplo.pt')]);
      expect(find.text('AVAmaria7'), findsOneWidget);
      await tapKey(tester, 'edition-again');
      expect(find.text(_t.editionInvitePreviewEmpty), findsOneWidget);
    });

    testWidgets('fechado a quem não é admin e a espaços fora da edição', (
      tester,
    ) async {
      final member = AuditHousehold(role: SpaceRole.member)
        ..editions.edition = const SpaceEdition();
      await openLumina(tester, member, route: AppRoutes.editionInvite);
      expect(_key('admin-only'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await openLumina(
        tester,
        AuditHousehold(),
        route: AppRoutes.editionInvite,
      );
      expect(_key('edition-not-here'), findsOneWidget);
    });
  });

  group('resgatar', () {
    testWidgets('dos espaços ao código, e daí de volta à casa', (tester) async {
      final home = AuditHousehold();
      await openLumina(tester, home, route: AppRoutes.spaces);
      await tapKey(tester, 'space-redeem');
      await tapKey(tester, 'redeem-submit');
      expect(find.text(_t.redeemInvalid), findsOneWidget);
      await tester.enterText(_key('redeem-code'), 'ava maria7');
      await tapKey(tester, 'redeem-submit');
      expect(_key('redeem-done'), findsOneWidget);
      expect(find.text(_t.editionIncluded), findsOneWidget);
      await tapKey(tester, 'redeem-go');
      // O convite não muda de casa nem junta ninguém a um espaço.
      expect(await home.store.read('u1'), 's1');
    });

    testWidgets('um código recusado não rebenta e deixa corrigir', (
      tester,
    ) async {
      final home = AuditHousehold()..editions.writeError = _refused;
      await openLumina(tester, home, route: AppRoutes.redeemCode);
      await tester.enterText(_key('redeem-code'), 'AVAMARIA9');
      await tapKey(tester, 'redeem-submit');
      expect(find.text(_t.redeemError), findsOneWidget);
      expect(_key('redeem-code'), findsOneWidget);
    });
  });

  group('artigos premium e recompensas no catálogo', () {
    testWidgets('o símbolo aparece, com e sem edição', (tester) async {
      final handle = tester.ensureSemantics();
      for (final (guest, label, hint) in [
        // Quem vive na casa de uma edição, sem convite, não tem o acesso.
        (false, 'Artigo premium', _t.editionElsewhere),
        // Quem o aceitou tem-no em qualquer casa.
        (
          true,
          'Artigo premium, incluído na edição Lumina AVA',
          _t.editionIncluded,
        ),
      ]) {
        final home = AuditHousehold();
        if (!guest) home.editions.edition = const SpaceEdition();
        home.decorAccess.access = DecorAccess(
          editionAccess: guest,
          premium: const {'sofa_2', 'floor_stone', 'wall_slate'},
          unlocked: const {'sofa_2', 'tool_board'},
        );
        await openLumina(
          tester,
          home,
          route: AppRoutes.customizeZone('z-k'),
          size: webDesktop,
        );
        expect(find.text(hint), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('decor-item-sofa_2'), skipOffstage: false),
            matching: find.byType(PremiumBadge, skipOffstage: false),
            skipOffstage: false,
          ),
          findsOneWidget,
        );
        expect(find.byType(PremiumBadge, skipOffstage: false), findsOneWidget);
        await reveal(tester, 'decor-item-sofa_2');
        expect(
          find.bySemanticsLabel(RegExp('Sofá.*, $label\$')),
          findsOneWidget,
        );
        // Só a recompensa que o espaço já ganhou.
        expect(
          find.byKey(const Key('decor-item-tool_board'), skipOffstage: false),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('decor-item-plant_daisy'), skipOffstage: false),
          findsNothing,
        );
        for (final (tab, key) in [
          (_t.decorTabFloor, 'floor_stone'),
          (_t.decorTabWalls, 'wall_slate'),
        ]) {
          await tester.tap(find.text(tab));
          await tester.pumpAndSettle();
          expect(
            find.descendant(of: _key(key), matching: find.byType(PremiumBadge)),
            findsOneWidget,
          );
        }
        await tester.pumpWidget(const SizedBox());
      }
      handle.dispose();
    });
  });
}
