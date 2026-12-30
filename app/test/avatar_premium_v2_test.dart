import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/avatar_access_repository.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/data/supabase_client.dart';
import 'package:lumina/domain/models/avatar_access.dart';
import 'package:lumina/domain/models/avatar_catalog.dart';
import 'package:lumina/domain/models/avatar_defaults.dart';
import 'package:lumina/domain/models/avatar_recipe.dart';
import 'package:lumina/domain/models/child_profile.dart';
import 'package:lumina/features/avatars/avatar_editor_panel.dart';
import 'package:lumina/features/avatars/avatar_editor_controller.dart';
import 'package:lumina/features/avatars/avatar_premium_scope.dart';
import 'package:lumina/features/avatars/avatar_editor.dart';
import 'package:lumina/features/avatars/avatar_editor_cards.dart';
import 'package:lumina/features/avatars/avatars_screen.dart';
import 'package:lumina/shared/widgets/premium_badge.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import 'fake_server.dart';
import 'fakes.dart';
import 'hardening_support.dart';

const _color = 'cabelo-coral';

FakeServer _server({bool edition = false, bool unlocked = false}) =>
    FakeServer({
      'avatar_premium_items': [
        {'key': _color, 'price_cents': 100},
      ],
      'person_unlocks': [
        if (unlocked) {'item_key': _color},
      ],
      'has_edition_access': edition,
    });

Future<void> _open(WidgetTester tester, FakeServer server) async {
  server.client.auth.stopAutoRefresh();
  prepareDevice(tester, size: const Size(320, 800), textScale: 2);
  final scope =
      scoped(const SizedBox(), auth: FakeAuth(signedIn: true)) as ProviderScope;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...scope.overrides,
        supabaseClientProvider.overrideWithValue(server.client),
      ],
      child: const MaterialApp(
        locale: Locale('pt', 'PT'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: AvatarEditorScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final category = find.byKey(AvatarEditorKeys.category('hair'));
  await tester.ensureVisible(category);
  await tester.tap(category);
  await tester.pumpAndSettle();
}

void main() {
  for (final (name, unlocked, edition) in [
    ('bloqueada', false, false),
    ('desbloqueada', true, false),
    ('incluída na edição', false, true),
  ]) {
    testWidgets('cor premium $name usa o valor da receita', (tester) async {
      final server = _server(unlocked: unlocked, edition: edition);
      await _open(tester, server);
      final card = find.byKey(AvatarEditorKeys.option('color-$_color'));
      expect(
        find.descendant(of: card, matching: find.byType(PremiumBadge)),
        findsOneWidget,
      );
      expect(
        tester.widget<AvatarChoiceCard>(card).enabled,
        unlocked || edition,
      );
      expect(
        tester
            .widget<AvatarChoiceCard>(
              find.byKey(AvatarEditorKeys.option('color-cabelo-preto')),
            )
            .enabled,
        isTrue,
      );
      if (!edition && !unlocked) {
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        final t = AppLocalizations.of(tester.element(card));
        expect(tester.getSemantics(card).label, contains(t.decorPremiumLocked));
      }
      expect(server.names, unorderedEquals(server.replies.keys));
    });
  }

  testWidgets('a criança do espaço usa o mesmo âmbito', (tester) async {
    final home = AuditHousehold();
    home.children.children.add(const ChildProfile(id: 'c1', name: 'Zé'));
    await openLumina(tester, home, route: AppRoutes.spaceChildAvatar('c1'));
    expect(
      find.ancestor(
        of: find.byType(LuminaAvatarEditor),
        matching: find.byType(AvatarPremiumScope),
      ),
      findsOneWidget,
    );
  });

  test('a mudança de conta perde a edição e os desbloqueios', () async {
    final auth = FakeAuth(signedIn: true);
    final server = _server(edition: true, unlocked: true);
    addTearDown(server.client.dispose);
    final container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        supabaseClientProvider.overrideWithValue(server.client),
      ],
    );
    container.listen(avatarAccessProvider, (_, _) {});
    expect(
      (await container.read(avatarAccessProvider.future)).isLocked(_color),
      isFalse,
    );
    server.replies.addAll(_server().replies);
    auth.uid = 'u2';
    container.read(currentUserIdProvider.notifier).sync();
    expect(
      (await container.read(avatarAccessProvider.future)).isLocked(_color),
      isTrue,
    );
    expect(server.urlOf('person_unlocks').queryParameters['user_id'], 'eq.u2');
  });

  testWidgets('sem 0053 o editor continua gratuito', (tester) async {
    await _open(tester, FakeServer({}));
    expect(find.byType(PremiumBadge), findsNothing);
    expect(
      find.text(
        AppLocalizations.of(tester.element(find.byType(LuminaAvatarEditor)))
            .retry,
      ),
      findsNothing,
    );
  });

  test('sem rede permite as peças gratuitas e assinala a falha', () async {
    final client = SupabaseClient(
      'http://localhost',
      '',
      httpClient: MockClient((_) => throw http.ClientException('offline')),
    );
    addTearDown(client.dispose);
    final access = await AvatarAccessRepository(client).load('u1');
    expect(access.incomplete, isTrue);
    expect(access.isLocked('cabelo-preto'), isFalse);
  });

  testWidgets('falha parcial mantém catálogo e deixa repetir', (tester) async {
    final server = _server(edition: true)
      ..refusals['has_edition_access'] = '503';
    await _open(tester, server);
    final card = find.byKey(AvatarEditorKeys.option('color-$_color'));
    expect(tester.widget<AvatarChoiceCard>(card).enabled, isFalse);
    server.refusals.clear();
    final retry = find.text(AppLocalizations.of(tester.element(card)).retry);
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(tester.widget<AvatarChoiceCard>(card).enabled, isTrue);
  });

  test('só a receita guardada permite conservar uma peça', () async {
    const access = AvatarAccess(
      prices: {_color: null, AvatarCatalog.collarId: 100},
    );
    final person = defaultPersonAvatar('u1').withHairColor(_color);
    for (final initial in [
      person,
      person.withAgeBand(AvatarAgeBand.crianca),
      defaultAnimalAvatar(
        'a1',
        species: AvatarCatalog.cat,
      ).withCollar(AvatarCatalog.collarId),
    ]) {
      final c = AvatarEditorController(initial: initial, random: Random(1))
        ..access = access;
      final key = initial is AnimalAvatarRecipe
          ? AvatarCatalog.collarId
          : _color;
      c.initialSaved = false;
      expect(c.isLocked(key), isTrue);
      c.initialSaved = true;
      expect(c.isLocked(key), isFalse);
      c.setView(AvatarView.corpoInteiro);
      await c.save((_) async {});
      expect(c.phase, AvatarEditorSavePhase.success);
      c.updatePerson((p) => p.withHairColor('cabelo-preto'));
      c.updateAnimal((a) => a.withCollar(null));
      await c.save((_) async {});
      c.undo();
      var called = false;
      await c.save((_) async {
        called = true;
      });
      expect(called, isFalse);
      c.updatePerson((p) => p.withHairColor('cabelo-preto'));
      c.updateAnimal((a) => a.withCollar(null));
      for (var i = 0; i < 40; i++) {
        c.surprise();
        expect(
          AvatarAccess.values(c.recipe.toJson()).any(access.isLocked),
          isFalse,
        );
      }
    }
  });

  test(
    '«Surpreende-me» continua a mudar o avatar com várias cores bloqueadas',
    () {
      final base = defaultPersonAvatar('u1');
      final free = AvatarCatalog.clothesColors.first;
      final initial = base.copyWith(
        colors: base.colors.copyWith(top: free, bottom: free),
      );
      final c = AvatarEditorController(initial: initial, random: Random(7))
        ..access = AvatarAccess(
          prices: {
            for (final color in AvatarCatalog.clothesColors.skip(1)) color: 100,
            for (final color in AvatarCatalog.hairColors.skip(1)) color: 100,
          },
        );
      addTearDown(c.dispose);
      var unchanged = 0;
      for (var i = 0; i < 20; i++) {
        final before = c.recipe;
        c.surprise();
        if (c.recipe == before) unchanged++;
        final person = c.recipe as PersonAvatarRecipe;
        for (final color in [
          if (person.layers.hair != null) person.colors.hair,
          person.colors.top,
          person.colors.bottom,
          person.colors.outfit,
        ]) {
          if (color != null) expect(c.isLocked(color), isFalse);
        }
      }
      expect(unchanged, 0);
    },
  );

  testWidgets(
    'uma peça gratuita fica bloqueada se acrescentar uma cor premium',
    (tester) async {
      final recipe = defaultPersonAvatar('u1').withGlasses(null);
      final initial = recipe.copyWith(
        colors: recipe.colors.copyWith(
          top: 'roupa-verde',
          bottom: 'roupa-verde',
          shoes: 'roupa-verde',
        ),
      );
      final server = FakeServer({
        'avatar_premium_items': [
          {'key': AvatarCatalog.defaultClothesColor, 'price_cents': 100},
        ],
        'person_unlocks': <Object>[],
        'has_edition_access': false,
      });
      // A cor por omissão pode já existir noutras peças do avatar inicial.
      expect(
        AvatarAccess.values(initial.toJson()),
        isNot(contains(AvatarCatalog.defaultClothesColor)),
      );
      server.client.auth.stopAutoRefresh();
      prepareDevice(tester, size: const Size(320, 800), textScale: 2);
      final c = AvatarEditorController(initial: initial);
      addTearDown(c.dispose);
      final scope = scoped(
        const SizedBox(),
        auth: FakeAuth(signedIn: true),
      ) as ProviderScope;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...scope.overrides,
            supabaseClientProvider.overrideWithValue(server.client),
          ],
          child: MaterialApp(
            locale: const Locale('pt', 'PT'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => AvatarPremiumScope.wrap(
                  ref,
                  child: SingleChildScrollView(
                    child: ListenableBuilder(
                      listenable: c,
                      builder: (context, _) => AvatarEditorPanel(
                        controller: c,
                        category: 'accessories',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byKey(
        AvatarEditorKeys.option(AvatarCatalog.glasses.first.id),
      );
      expect(card, findsOneWidget);
      expect(tester.widget<AvatarChoiceCard>(card).enabled, isFalse);
      expect(
        find.descendant(of: card, matching: find.byType(PremiumBadge)),
        findsNothing,
      );
      expect(c.recipe, initial);
      expect(c.canUndo, isFalse);
    },
  );
}
