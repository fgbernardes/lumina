import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/feedback/lumina_feedback.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/core/theme/living_home_provider.dart';
import 'package:lumina/core/theme/lumina_palette.dart';
import 'package:lumina/core/theme/lumina_widgets.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/plant.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/domain/models/zone_decoration.dart';
import 'package:lumina/features/floorplan/daylight.dart';
import 'package:lumina/features/floorplan/decoration/decor_surfaces.dart';
import 'package:lumina/features/floorplan/floorplan_grid.dart';
import 'package:lumina/features/floorplan/zone_status.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hardening_support.dart';

final _t = AppLocalizationsPtPt();

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

DecorObject _plant(String id, int daysDry) => DecorObject(
  id: id,
  catalogKey: DecorItem.monstera.key,
  x: 500,
  y: 500,
  plant: PlantState.at(
    auditNow,
    size: PlantSize.medium,
    wateredAt: auditNow.subtract(Duration(days: daysDry)),
  ),
);

Task _task(
  String id,
  TaskStatus status, {
  DateTime? completedAt,
  DateTime? verifiedAt,
}) => Task(
  id: id,
  spaceId: 's1',
  title: id,
  status: status,
  createdAt: DateTime(2026, 12),
  completedAt: completedAt,
  verifiedAt: verifiedAt,
  zoneId: 'z-k',
);

/// Uma casa sem tarefas e sem plantas, para cada teste pôr as suas.
AuditHousehold _quietHome({SpaceRole role = SpaceRole.admin}) =>
    AuditHousehold(role: role)..tasks.tasks = [];

String _subtitle(WidgetTester tester, String zone) {
  final tile = tester.widget<ListTile>(find.byKey(Key('floorplan-item-$zone')));
  return (tile.subtitle! as Text).data!;
}

DaylightLayer _light(WidgetTester tester) =>
    tester.widget<DaylightLayer>(find.byType(DaylightLayer).first);

void main() {
  setUpAll(loadLuminaFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('luz do dia', () {
    test('manhã das 6 às 12, tarde até às 19 e depois noite', () {
      DayPhase at(int hour, [int minute = 0]) =>
          DayPhase.at(DateTime(2026, 12, 27, hour, minute));
      expect(at(5, 59), DayPhase.night);
      expect(at(6), DayPhase.morning);
      expect(at(11, 59), DayPhase.morning);
      expect(at(12), DayPhase.afternoon);
      expect(at(18, 59), DayPhase.afternoon);
      expect(at(19), DayPhase.night);
      expect(at(0), DayPhase.night);
    });

    test('sabe quando muda, também à noite e ao virar do ano', () {
      DateTime next(DateTime now) => DayPhase.at(now).endsAfter(now);
      expect(next(DateTime(2026, 12, 27, 8)), DateTime(2026, 12, 27, 12));
      expect(next(DateTime(2026, 12, 27, 12)), DateTime(2026, 12, 27, 19));
      expect(next(DateTime(2026, 12, 31, 23)), DateTime(2027, 1, 1, 6));
      expect(next(DateTime(2026, 12, 27, 2)), DateTime(2026, 12, 27, 6));
    });

    test('o nome e os cantos de seleção leem-se com qualquer luz', () {
      for (final theme in LuminaColorTheme.values) {
        for (final brightness in Brightness.values) {
          final palette = theme.of(brightness);
          final grounds = <String, (Color, bool)>{
            for (final kind in ZoneKind.values)
              kind.name: (palette.zones.of(kind), palette.darkZones),
            for (final floor in DecorFloor.values)
              floor.name: (decorFloorColor(floor), false),
          };
          for (final MapEntry(key: name, value: (floor, onDark))
              in grounds.entries) {
            final ground = onDark ? theme.dark : theme.light;
            for (final phase in DayPhase.values) {
              final light = daylightColors(phase, onDark: onDark);
              for (final wash in [light.from, light.to]) {
                final lit = Color.alphaBlend(wash, floor);
                final where = '${theme.key} ${brightness.name} $name $phase';
                expect(
                  _contrast(ground.scheme.onSurface, lit),
                  greaterThanOrEqualTo(4.5),
                  reason: 'nome: $where',
                );
                expect(
                  _contrast(ground.scheme.primary, lit),
                  greaterThanOrEqualTo(3),
                  reason: 'seleção: $where',
                );
              }
            }
          }
        }
      }
    });

    testWidgets('aparece na planta e na legenda, e desliga-se na conta', (
      tester,
    ) async {
      final home = _quietHome();
      final container = await openLumina(
        tester,
        home,
        route: AppRoutes.floorplan,
      );
      expect(_light(tester).phase, DayPhase.morning);
      expect(find.text(_t.daylightMorning), findsOneWidget);
      container.read(routerProvider).go(AppRoutes.account);
      await tester.pumpAndSettle();
      await tapKey(tester, 'account-living-daylight');
      container.read(routerProvider).go(AppRoutes.floorplan);
      await tester.pumpAndSettle();
      expect(_light(tester).phase, isNull);
      expect(find.byKey(const Key('floorplan-daylight')), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('lumina_daylight'), isFalse);
    });

    testWidgets('muda sozinha com o ecrã aberto', (tester) async {
      var now = DateTime(2026, 12, 27, 11, 59, 50);
      DayPhase? shown;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clockProvider.overrideWithValue(() => now)],
          child: DaylightBuilder(
            builder: (_, phase) {
              shown = phase;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(shown, DayPhase.morning);
      now = DateTime(2026, 12, 27, 12, 0, 1);
      await tester.pump(const Duration(seconds: 11));
      expect(shown, DayPhase.afternoon);
    });

    testWidgets('sem animações passa logo de uma luz para a outra', (
      tester,
    ) async {
      Future<bool> animates({required bool reduced}) async {
        Widget at(DayPhase phase) => MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: DaylightLayer(
            key: ValueKey(reduced),
            phase: phase,
            onDark: false,
            child: const SizedBox(),
          ),
        );
        await tester.pumpWidget(at(DayPhase.morning));
        expect(tester.hasRunningAnimations, isFalse);
        await tester.pumpWidget(at(DayPhase.night));
        await tester.pump();
        final running = tester.hasRunningAnimations;
        await tester.pumpAndSettle();
        return running;
      }

      expect(await animates(reduced: false), isTrue);
      expect(await animates(reduced: true), isFalse);
    });
  });

  group('estados das plantas', () {
    test('verde, a precisar de água aos 5 dias e murcha aos 7', () {
      PlantMood after(Duration dry) => PlantState.at(
        auditNow,
        size: PlantSize.small,
        wateredAt: auditNow.subtract(dry),
      ).mood;
      expect(after(Duration.zero), PlantMood.green);
      expect(after(const Duration(days: 4, hours: 23)), PlantMood.green);
      expect(after(const Duration(days: 5)), PlantMood.thirsty);
      expect(after(const Duration(days: 6, hours: 23)), PlantMood.thirsty);
      expect(after(const Duration(days: 7)), PlantMood.wilted);
    });

    testWidgets('a planta, a lista e a ficha dizem o mesmo', (tester) async {
      final home = _quietHome()
        ..decorations.byZone['z-k'] = ZoneDecoration(
          objects: [_plant('p1', 5)],
          version: 'v0',
        );
      await openLumina(
        tester,
        home,
        size: const Size(1280, 900),
        route: AppRoutes.floorplan,
      );
      expect(find.byKey(const Key('floorplan-zone-water-z-k')), findsOneWidget);
      expect(find.text(_t.floorplanLegendWater), findsOneWidget);
      expect(_subtitle(tester, 'z-k'), contains('1 planta a precisar de água'));
      await tapKey(tester, 'floorplan-item-z-k');
      expect(find.text('A precisar de água · Média'), findsOneWidget);
      expect(find.text(_t.livingPlantPhrase('thirsty')), findsOneWidget);
    });
  });

  group('estados das divisões', () {
    testWidgets('por fazer, em dia e cuidada hoje, sempre por escrito', (
      tester,
    ) async {
      final home = _quietHome()
        ..tasks.tasks = [
          _task('a', TaskStatus.todo),
          _task('b', TaskStatus.inProgress),
          _task('c', TaskStatus.done, completedAt: auditNow),
        ];
      await openLumina(
        tester,
        home,
        size: const Size(1280, 900),
        route: AppRoutes.floorplan,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('floorplan-zone-open-z-k')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('floorplan-zone-cared-z-k')), findsOneWidget);
      expect(
        _subtitle(tester, 'z-k'),
        allOf(contains('2 tarefas por fazer'), contains('Cuidada hoje')),
      );
      expect(_subtitle(tester, 'z-q1'), contains('Em dia'));
      for (final mark in ['open', 'ok', 'cared']) {
        expect(find.byKey(Key('floorplan-legend-$mark')), findsOneWidget);
      }
      expect(
        find.bySemanticsLabel(RegExp('2 tarefas por fazer, Cuidada hoje')),
        findsWidgets,
      );
    });

    test('ontem já não conta, e confirmar hoje conta', () {
      ZoneStatus of(Task task) => ZoneStatus.of(
        zoneIds: ['z-k'],
        knowledge: ZoneTasksKnowledge.all,
        tasks: [task],
        decorations: const {},
        now: auditNow,
      )['z-k']!;
      final yesterday = auditNow.subtract(const Duration(days: 1));
      expect(
        of(_task('a', TaskStatus.done, completedAt: yesterday)).caredToday,
        isFalse,
      );
      expect(
        of(
          _task(
            'a',
            TaskStatus.done,
            completedAt: yesterday,
            verifiedAt: auditNow,
          ),
        ).caredToday,
        isTrue,
      );
    });

    testWidgets('U-01: se as tarefas falharem, nenhuma divisão diz «Em dia»', (
      tester,
    ) async {
      final home = _quietHome()
        ..tasks.listError = Exception('SocketException: Failed host lookup');
      await openLumina(tester, home, route: AppRoutes.floorplan);
      expect(find.byKey(const Key('floorplan-tasks-error')), findsOneWidget);
      expect(find.textContaining(_t.floorplanZoneOk), findsNothing);
      expect(
        find.byKey(const Key('floorplan-zone-unknown-z-k')),
        findsOneWidget,
      );
      home.tasks.listError = null;
      await tester.tap(find.text(_t.retry));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('floorplan-tasks-error')), findsNothing);
      expect(find.byKey(const Key('floorplan-zone-ok-z-k')), findsOneWidget);
    });

    testWidgets('quem só vê as suas tarefas não lê que a divisão está em dia', (
      tester,
    ) async {
      final home = _quietHome(role: SpaceRole.member);
      home.members.members = const [
        SpaceMember(
          userId: 'u1',
          role: SpaceRole.member,
          displayName: 'Rui',
          canSeeOthersTasks: false,
        ),
      ];
      await openLumina(tester, home, route: AppRoutes.floorplan);
      await reveal(tester, 'floorplan-item-z-k');
      expect(_subtitle(tester, 'z-k'), contains(_t.floorplanZoneOwnOk));
      expect(find.textContaining(_t.floorplanZoneOk), findsNothing);
    });

    for (final theme in LuminaColorTheme.values) {
      for (final brightness in Brightness.values) {
        test('os selos leem-se: ${theme.key} ${brightness.name}', () {
          for (final mark in ZoneMark.values) {
            final tone = luminaToneColors(theme.of(brightness), mark.tone);
            expect(
              _contrast(tone.foreground, tone.background),
              greaterThanOrEqualTo(4.5),
              reason: mark.name,
            );
          }
        });
      }
    }

    test('cada selo tem o seu ícone, para não depender da cor', () {
      expect({
        for (final mark in ZoneMark.values) mark.icon,
      }, hasLength(ZoneMark.values.length));
    });
  });

  group('opções da Casa viva', () {
    test('a luz e o tato vêm ligados e o som desligado', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(livingHomeProvider), {
        LivingHomeOption.daylight,
        LivingHomeOption.haptics,
      });
    });

    test('repõe a escolha guardada', () async {
      SharedPreferences.setMockInitialValues({
        'lumina_sound': true,
        'lumina_haptics': false,
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(livingHomeProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(livingHomeProvider), {
        LivingHomeOption.daylight,
        LivingHomeOption.sound,
      });
    });

    test('o que se escolhe antes de repor não se desfaz', () async {
      SharedPreferences.setMockInitialValues({'lumina_sound': false});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container
          .read(livingHomeProvider.notifier)
          .set(LivingHomeOption.sound, enabled: true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        container.read(livingHomeProvider),
        contains(LivingHomeOption.sound),
      );
    });

    testWidgets('na conta há três interruptores com nome e estado', (
      tester,
    ) async {
      final container = await openLumina(
        tester,
        AuditHousehold(),
        route: AppRoutes.account,
      );
      for (final (option, name) in [
        ('daylight', _t.livingHomeDaylight),
        ('haptics', _t.livingHomeHaptics),
        ('sound', _t.livingHomeSound),
      ]) {
        final tile = await reveal(tester, 'account-living-$option');
        expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
        final node = tester.getSemantics(tile);
        expect(node.label, contains(name));
        expect(
          node.getSemanticsData().flagsCollection.isToggled,
          option == 'sound' ? Tristate.isFalse : Tristate.isTrue,
        );
      }
      await tapKey(tester, 'account-living-sound');
      expect(
        container.read(livingHomeProvider),
        contains(LivingHomeOption.sound),
      );
    });
  });

  group('tato e som', () {
    late List<String> played;

    ProviderContainer container({bool supported = true, bool broken = false}) {
      played = [];
      LuminaCuePlayer note(String kind) => (cue) async {
        played.add('$kind:${cue.name}');
        if (broken) throw PlatformException(code: 'sem-aparelho');
      };
      final container = ProviderContainer(
        overrides: [
          hapticsSupportedProvider.overrideWithValue(supported),
          hapticPlayerProvider.overrideWithValue(note('tato')),
          soundPlayerProvider.overrideWithValue(note('som')),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('de origem só há tato, e com tudo desligado não há nada', () async {
      final c = container();
      c.read(feedbackProvider).play(LuminaCue.done);
      expect(played, ['tato:done']);
      final options = c.read(livingHomeProvider.notifier);
      await options.set(LivingHomeOption.sound, enabled: true);
      c.read(feedbackProvider).play(LuminaCue.place);
      expect(played, ['tato:done', 'tato:place', 'som:place']);
      await options.set(LivingHomeOption.sound, enabled: false);
      await options.set(LivingHomeOption.haptics, enabled: false);
      c.read(feedbackProvider).play(LuminaCue.done);
      expect(played, hasLength(3));
    });

    test('um browser não vibra e uma avaria não estraga a ação', () async {
      final web = container(supported: false);
      web.read(feedbackProvider).play(LuminaCue.done);
      expect(played, isEmpty);
      final broken = container(broken: true);
      broken.read(feedbackProvider).play(LuminaCue.done);
      await Future<void>.delayed(Duration.zero);
      expect(played, ['tato:done']);
    });

    testWidgets('toque leve ao colocar, médio ao acabar, nenhum ao regar', (
      tester,
    ) async {
      final haptics = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final c = ProviderContainer();
      addTearDown(c.dispose);
      for (final cue in LuminaCue.values) {
        await c.read(hapticPlayerProvider)(cue);
      }
      expect(haptics, [
        'HapticFeedbackType.lightImpact',
        'HapticFeedbackType.mediumImpact',
      ]);
    });

    testWidgets('acabar uma tarefa e regar respondem, e um erro não', (
      tester,
    ) async {
      final home = _quietHome()
        ..tasks.tasks = [
          _task('a', TaskStatus.todo),
          _task('b', TaskStatus.todo),
        ]
        ..decorations.byZone['z-k'] = ZoneDecoration(
          objects: [_plant('p1', 6)],
          version: 'v0',
        );
      final container = await openLumina(tester, home, route: AppRoutes.tasks);
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(home.cues, [LuminaCue.done]);
      home.tasks.completeError = StateError('avaria');
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(home.cues, [LuminaCue.done]);
      container.read(routerProvider).go(AppRoutes.floorplan);
      await tester.pumpAndSettle();
      await tapKey(tester, 'floorplan-item-z-k');
      await tapKey(tester, 'plant-water-p1');
      expect(home.cues, [LuminaCue.done, LuminaCue.water]);
    });

    test('há um ficheiro para cada som, e a origem está escrita', () {
      final origin = File('assets/sounds/ORIGEM.md').readAsStringSync();
      for (final cue in LuminaCue.values) {
        final bytes = File('assets/sounds/${cue.file}').readAsBytesSync();
        expect(String.fromCharCodes(bytes.take(4)), 'RIFF');
        expect(origin, contains(cue.file));
      }
    });
  });

  testWidgets('com tudo desligado, nenhuma informação se perde', (
    tester,
  ) async {
    Future<List<String>> texts({required bool on}) async {
      final home = _quietHome()
        ..tasks.tasks = [
          _task('a', TaskStatus.todo),
          _task('c', TaskStatus.done, completedAt: auditNow),
        ]
        ..decorations.byZone['z-k'] = ZoneDecoration(
          objects: [_plant('p1', 6), _plant('p2', 9)],
          version: 'v0',
        );
      final container = await openLumina(
        tester,
        home,
        size: const Size(1280, 1600),
        route: AppRoutes.floorplan,
      );
      for (final option in LivingHomeOption.values) {
        await container
            .read(livingHomeProvider.notifier)
            .set(option, enabled: on);
      }
      await tester.pumpAndSettle();
      final all = [
        for (final text in tester.widgetList<Text>(find.byType(Text)))
          ?text.data,
      ];
      await tester.pumpWidget(const SizedBox());
      return all;
    }

    // Só o nome da luz desaparece: diz a hora do dia, e não o estado da casa.
    expect(
      await texts(on: false),
      (await texts(on: true))..remove(_t.daylightMorning),
    );
  });

  test('as frases preparadas não culpam nem apressam ninguém', () {
    final phrases = [
      for (final mood in PlantMood.values) _t.livingPlantPhrase(mood.name),
      for (final moment in ['welcome', 'play', 'cuddle', 'walk', 'sleep'])
        _t.livingPetPhrase(moment, 'Bobi'),
      for (final goal in [
        'lightWeek',
        'happyGarden',
        'tidyGarage',
        'fullPantry',
      ]) ...[_t.livingGoalName(goal), _t.livingGoalBody(goal)],
      _t.livingGoalDone(_t.livingGoalName('lightWeek')),
      _t.livingGoalProgress(3, 10),
    ];
    expect(phrases.toSet(), hasLength(phrases.length));
    expect(_t.livingGoalDone('Jardim feliz'), 'Fizemos juntos: Jardim feliz!');
    for (final phrase in phrases) {
      expect(
        phrase.toLowerCase(),
        isNot(matches(r'morre|doente|foge|fugiu|atras|culpa|falhaste')),
      );
    }
  });
}
