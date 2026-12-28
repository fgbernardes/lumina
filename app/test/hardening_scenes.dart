/// Lista dos ecrãs, diálogos, menus e avisos que os testes de endurecimento
/// percorrem em todos os tamanhos e nos dois modos.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/plant.dart';
import 'package:lumina/domain/models/child_profile.dart';
import 'package:lumina/domain/models/decor_access.dart';
import 'package:lumina/domain/models/space_animal.dart';
import 'package:lumina/domain/models/space_edition.dart';
import 'package:lumina/domain/models/space_goal.dart';
import 'package:lumina/domain/models/zone_decoration.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'fakes.dart';

import 'package:lumina/domain/models/fairness.dart';
import 'package:lumina/domain/models/maintenance.dart';
import 'package:lumina/domain/models/shopping_suggestion.dart';
import 'package:lumina/features/avatars/avatar_editor.dart';

import 'hardening_support.dart';
import 'space_life_fakes.dart';

/// Um estado do ecrã que se quer ver: a rota e o que tocar para lá chegar.
class AuditScene {
  const AuditScene(
    this.name, {
    required this.route,
    this.home = _fullHousehold,
    this.open,
    this.settle = true,
    this.followsTheme = true,
  });

  final String name;
  final String route;
  final AuditHousehold Function() home;
  final Future<void> Function(WidgetTester tester)? open;

  /// Falso quando há uma roda a girar, que nunca assenta.
  final bool settle;

  /// Falso nos menus: o Flutter guarda as cores de quando o menu abriu, por
  /// isso o modo escuro só se vê ao abri-lo outra vez.
  final bool followsTheme;

  @override
  String toString() => name;
}

AuditHousehold _fullHousehold() => AuditHousehold();
AuditHousehold _emptyHousehold() => AuditHousehold(full: false);
AuditHousehold _memberHousehold() => AuditHousehold(role: SpaceRole.member);

/// Uma divisão com chão, cor, objetos e duas plantas, e um móvel por cima de
/// outro.
AuditHousehold _decoratedHousehold({SpaceRole role = SpaceRole.admin}) =>
    AuditHousehold(role: role)
      ..decorations.byZone['z-k'] = ZoneDecoration(
        floorKey: 'floor_tile_mint',
        wallColorKey: 'wall_lavender_night',
        objects: const [
          DecorObject(id: 'o1', catalogKey: 'stove', x: 100, y: 100),
          DecorObject(id: 'o2', catalogKey: 'dining_table', x: 600, y: 600),
          DecorObject(id: 'o3', catalogKey: 'fridge', x: 500, y: 500),
          DecorObject(
            id: 'p1',
            catalogKey: 'plant_monstera',
            x: 900,
            y: 100,
            plant: PlantState(size: PlantSize.large, wilted: true),
          ),
          DecorObject(
            id: 'p2',
            catalogKey: 'plant_monstera',
            x: 900,
            y: 300,
            colors: {'pot': 'color_lavender'},
            plant: PlantState.fresh,
          ),
        ],
        version: 'v1',
      );

/// Um espaço da Edição Especial com objetivos em todos os estados, animais,
/// crianças e artigos premium.
AuditHousehold _livelyHousehold() => _lively(SpaceRole.admin);
AuditHousehold _livelyMember() => _lively(SpaceRole.member);

AuditHousehold _lively(SpaceRole role) {
  final home = AuditHousehold(role: role);
  home.goals.goals
    ..clear()
    ..addAll(const [
      SpaceGoal(
        key: 'light_week',
        target: 10,
        rewardKey: 'plant_daisy',
        progress: 4,
        started: true,
      ),
      SpaceGoal(
        key: 'happy_garden',
        target: 2,
        rewardKey: 'watering_can',
        progress: 1,
        started: true,
        paused: true,
      ),
      SpaceGoal(
        key: 'tidy_garage',
        target: 5,
        rewardKey: 'tool_board',
        progress: 5,
        started: true,
        completed: true,
      ),
      SpaceGoal(key: 'full_pantry', target: 15, rewardKey: 'fruit_basket'),
    ]);
  home.spaceAnimals.animals.addAll([
    SpaceAnimal(
      id: 'a1',
      species: 'cao',
      name: 'Dona Farrusca de Trás-os-Montes e Douro',
      zoneId: 'z-k',
      attention: {AnimalAction.pet: auditNow},
    ),
    const SpaceAnimal(id: 'a2', species: 'gato', name: 'Tareco'),
  ]);
  home.children.children.addAll(const [
    ChildProfile(
      id: 'c1',
      name: 'Constança Figueiredo de Mascarenhas',
      tasks: [
        ChildTask(id: 'ct1', title: 'Pôr a mesa'),
        ChildTask(
          id: 'ct2',
          title: longTaskTitle,
          status: ChildTaskStatus.done,
        ),
        ChildTask(
          id: 'ct3',
          title: 'Arrumar os brinquedos',
          status: ChildTaskStatus.confirmed,
        ),
      ],
    ),
    ChildProfile(id: 'c2', name: 'Zé'),
  ]);
  home.editions.edition = const SpaceEdition(name: 'Lumina AVA');
  home.maintenance.items.addAll([
    MaintenanceItem(
      id: 'm1',
      title: longTaskTitle,
      points: 100,
      everyCount: 365,
      everyUnit: MaintenanceUnit.month,
      nextDueOn: DateTime(2026, 12, 20),
      lastDoneOn: DateTime(2026, 6, 20),
      zoneId: 'z-comprida',
    ),
    MaintenanceItem(
      id: 'm2',
      title: 'Filtros do exaustor',
      points: 10,
      everyCount: 3,
      everyUnit: MaintenanceUnit.month,
      nextDueOn: DateTime(2027, 3, 1),
      zoneId: 'z-k',
    ),
    MaintenanceItem(
      id: 'm3',
      title: 'Bateria do carro',
      points: 10,
      everyCount: 1,
      everyUnit: MaintenanceUnit.week,
      nextDueOn: DateTime(2027, 1, 1),
      active: false,
    ),
  ]);
  if (role == SpaceRole.admin) {
    home.maintenance.proposals.addAll([
      MaintenanceProposal(
        id: 'mp1',
        itemId: 'm1',
        title: longTaskTitle,
        dueOn: DateTime(2026, 12, 20),
      ),
      MaintenanceProposal(
        id: 'mp2',
        itemId: 'm2',
        title: 'Filtros do exaustor',
        dueOn: DateTime(2026, 12, 30),
      ),
    ]);
  }
  home.fairness.fairness = Fairness(
    availability: Availability(
      level: AvailabilityLevel.half,
      awayFrom: DateTime(2026, 12, 28),
      awayUntil: DateTime(2027, 1, 4),
    ),
    workloads: const [
      Workload(
        userId: 'u1',
        conceived: 1200,
        planned: 340,
        executed: 12345,
        total: 7715,
        level: AvailabilityLevel.half,
      ),
      Workload(
        userId: 'u2',
        conceived: 10,
        planned: 0,
        executed: 25,
        total: 17.5,
      ),
      Workload(
        userId: 'u3',
        conceived: 0,
        planned: 0,
        executed: 0,
        total: 0,
        level: AvailabilityLevel.little,
      ),
    ],
  );
  home.suggestions.suggestions.addAll([
    ShoppingSuggestion(
      kind: SuggestionKind.task,
      name: longItemName,
      quantity: 12.5,
      unit: 'embalagens',
      everyDays: 14,
      lastBoughtOn: DateTime(2026, 12, 1),
    ),
    ShoppingSuggestion(
      kind: SuggestionKind.usual,
      name: 'Leite',
      quantity: 6,
      unit: 'l',
      everyDays: 7,
      lastBoughtOn: DateTime(2026, 12, 19),
    ),
    ShoppingSuggestion(
      kind: SuggestionKind.expense,
      name: 'Café',
      quantity: 1,
      everyDays: 20,
      lastBoughtOn: DateTime(2026, 12, 26),
      shoppingItemId: 'i9',
    ),
  ]);
  home.decorAccess.access = const DecorAccess(
    premium: {'sofa_2', 'floor_stone', 'wall_slate'},
    unlocked: {'tool_board'},
  );
  return home;
}

/// As pessoas carregam, para se chegar aos separadores, e o resto falha.
AuditHousehold _tabFailing() {
  final home = AuditHousehold();
  final error = StateError('falha de teste');
  home
    ..maintenance.listError = error
    ..fairness.listError = error;
  return home;
}

AuditHousehold _outdatedServer() {
  final home = AuditHousehold();
  home.goals.listError = missingTable;
  home.spaceAnimals.listError = missingTable;
  home.children.listError = missingTable;
  home.editions
    ..listError = missingFunction
    ..writeError = missingFunction;
  home.decorAccess.listError = missingTable;
  home.maintenance.listError = missingFunction;
  home.fairness.listError = missingTable;
  home.suggestions.listError = missingFunction;
  return home;
}

AuditHousehold _signedOut() => AuditHousehold()
  ..auth.signedIn = false
  ..auth.socialProviders = {SocialProvider.google, SocialProvider.spotify};

AuditHousehold _loading() {
  final home = AuditHousehold();
  final gate = Completer<void>();
  home
    ..rpc.gate = gate
    ..tasks.gate = gate
    ..shopping.gate = gate
    ..expenses.gate = gate
    ..members.gate = gate
    ..floorplan.gate = gate
    ..luma.gate = gate;
  return home;
}

AuditHousehold _failing() {
  final home = AuditHousehold();
  final error = StateError('falha de teste');
  home
    ..rpc.errors['my_dashboard'] = error
    ..rpc.errors['space_dashboard'] = error
    ..tasks.listError = error
    ..shopping.listError = error
    ..expenses.listError = error
    ..expenses.balanceError = error
    ..expenses.settleListError = error
    ..members.listError = error
    ..invites.listError = error
    ..floorplan.error = error
    ..luma.listError = error
    ..luma.rulesListError = error
    ..points.listError = error
    ..account.loadError = error
    ..avatars.listError = error
    ..goals.listError = error
    ..spaceAnimals.listError = error
    ..children.listError = error
    ..editions.listError = error
    ..maintenance.listError = error
    ..fairness.listError = error
    ..suggestions.listError = error;
  return home;
}

Future<void> Function(WidgetTester) _taps(List<String> keys) => (tester) async {
  for (final key in keys) {
    await tapKey(tester, key);
  }
};

/// Escolhe uma opção de um campo de escolha pelo texto que se vê.
Future<void> _choose(WidgetTester tester, String key, String option) async {
  await tapKey(tester, key);
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Future<void> _lastTab(WidgetTester tester) async {
  await tester.tap(find.byType(Tab).last);
  await tester.pumpAndSettle();
}

Future<void> Function(WidgetTester) _lumaTab(
  String label, [
  List<String> keys = const [],
]) => (tester) async {
  final tab = find.widgetWithText(Tab, label);
  await tester.ensureVisible(tab);
  await tester.tap(tab);
  await tester.pumpAndSettle();
  await _taps(keys)(tester);
};

final _rulesTab = _lumaTab('Regras');

final _editKitchen = AppRoutes.customizeZone('z-k');

Future<void> _editorTab(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byKey(const Key('decor-tabs')),
    matching: find.text(label),
  );
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

/// Ecrãs completos, com a casa cheia, vazia, a carregar e com erro.
final auditScreens = <AuditScene>[
  const AuditScene('Entrada', route: AppRoutes.auth, home: _signedOut),
  AuditScene(
    'Entrada, criar conta com erros',
    route: AppRoutes.auth,
    home: _signedOut,
    open: (tester) async {
      await tester.tap(find.text('Criar conta').first);
      await tester.pumpAndSettle();
      await tapKey(tester, 'auth-submit');
    },
  ),
  AuditScene(
    'Entrada recusada',
    route: AppRoutes.auth,
    home: () => _signedOut()..auth.failWith = AuthFailure.emailNotConfirmed,
    open: (tester) async {
      await tester.enterText(
        find.byKey(const Key('auth-email')),
        'maria.da.conceicao.de.albuquerque@exemplo.pt',
      );
      await tester.enterText(
        find.byKey(const Key('auth-password')),
        'segredo-comprido',
      );
      await tapKey(tester, 'auth-submit');
    },
  ),
  AuditScene(
    'Entrada a decorrer',
    route: AppRoutes.auth,
    home: () => _signedOut()..auth.writeGate = Completer<void>(),
    open: (tester) async {
      await tester.enterText(
        find.byKey(const Key('auth-email')),
        'ana@exemplo.pt',
      );
      await tester.enterText(
        find.byKey(const Key('auth-password')),
        'segredo1',
      );
      await tapKey(tester, 'auth-submit', settle: false);
      await tester.pump(const Duration(milliseconds: 300));
    },
    settle: false,
  ),
  AuditScene(
    'Nova palavra-passe',
    route: AppRoutes.resetPassword,
    home: () => AuditHousehold()..auth.passwordRecovery = true,
  ),
  const AuditScene('Espaços', route: AppRoutes.spaces),
  AuditScene(
    'Espaços sem nenhum',
    route: AppRoutes.spaces,
    home: () => AuditHousehold()..spaces.spaces = [],
  ),
  AuditScene(
    'Espaços com erro',
    route: AppRoutes.spaces,
    home: () => AuditHousehold()..spaces.listError = StateError('falha'),
  ),
  const AuditScene('Convite', route: '${AppRoutes.invite}/a1b2c3d4e5f6071829'),
  const AuditScene(
    'Convite sem sessão',
    route: '${AppRoutes.invite}/a1b2c3d4e5f6071829',
    home: _signedOut,
  ),
  const AuditScene('O meu dia', route: AppRoutes.dashboard),
  const AuditScene(
    'O nosso espaço',
    route: AppRoutes.dashboard,
    open: _lastTab,
  ),
  const AuditScene(
    'O meu dia sem nada',
    route: AppRoutes.dashboard,
    home: _emptyHousehold,
  ),
  const AuditScene(
    'O nosso espaço sem nada',
    route: AppRoutes.dashboard,
    home: _emptyHousehold,
    open: _lastTab,
  ),
  const AuditScene('Tarefas', route: AppRoutes.tasks),
  const AuditScene(
    'Tarefas filtradas',
    route: '${AppRoutes.tasks}?filter=overdue&mine=1',
  ),
  const AuditScene(
    'Tarefas vazias',
    route: AppRoutes.tasks,
    home: _emptyHousehold,
  ),
  AuditScene(
    'Detalhe de tarefa aberta',
    route: AppRoutes.tasks,
    open: _taps(['task-tile-t1']),
  ),
  AuditScene(
    'Detalhe de tarefa por confirmar',
    route: AppRoutes.tasks,
    open: _taps(['task-tile-t3']),
  ),
  AuditScene(
    'Detalhe de tarefa confirmada',
    route: AppRoutes.tasks,
    open: _taps(['task-tile-t5']),
  ),
  AuditScene(
    'Detalhe de tarefa cancelada',
    route: AppRoutes.tasks,
    open: _taps(['task-tile-t6']),
  ),
  const AuditScene('Compras', route: AppRoutes.shopping),
  const AuditScene(
    'Compras filtradas',
    route: '${AppRoutes.shopping}?filter=needed&mine=1',
  ),
  const AuditScene(
    'Compras vazias',
    route: AppRoutes.shopping,
    home: _emptyHousehold,
  ),
  const AuditScene('Despesas', route: AppRoutes.expenses),
  const AuditScene(
    'Despesas vazias',
    route: AppRoutes.expenses,
    home: _emptyHousehold,
  ),
  const AuditScene('Luma', route: AppRoutes.luma),
  const AuditScene(
    'Luma sem nada',
    route: AppRoutes.luma,
    home: _emptyHousehold,
  ),
  AuditScene('Luma, regras', route: AppRoutes.luma, open: _rulesTab),
  AuditScene(
    'Luma, sem regras',
    route: AppRoutes.luma,
    home: _emptyHousehold,
    open: _rulesTab,
  ),
  for (final tab in ['Manutenção', 'Carga'])
    for (final (state, home) in [
      ('', _livelyHousehold),
      (' sem nada', _fullHousehold),
      (' num servidor por atualizar', _outdatedServer),
      (' sem ligação', _tabFailing),
    ])
      AuditScene(
        'Luma, $tab$state',
        route: AppRoutes.luma,
        home: home,
        open: _lumaTab(tab),
      ),
  const AuditScene(
    'Luma cheia para quem não é admin',
    route: AppRoutes.luma,
    home: _livelyMember,
  ),
  const AuditScene(
    'Compras com sugestões',
    route: AppRoutes.shopping,
    home: _livelyHousehold,
  ),
  const AuditScene(
    'Compras num servidor por atualizar',
    route: AppRoutes.shopping,
    home: _outdatedServer,
  ),
  const AuditScene(
    'Luma para quem não é admin',
    route: AppRoutes.luma,
    home: _memberHousehold,
  ),
  const AuditScene('Membros', route: AppRoutes.members),
  const AuditScene(
    'Membros para quem não é admin',
    route: AppRoutes.members,
    home: _memberHousehold,
  ),
  const AuditScene('Planta', route: AppRoutes.floorplan),
  AuditScene(
    'Planta em lista',
    route: AppRoutes.floorplan,
    open: _taps(['floorplan-view-toggle']),
  ),
  const AuditScene(
    'Planta decorada',
    route: AppRoutes.floorplan,
    home: _decoratedHousehold,
  ),
  AuditScene('Personalizar divisão', route: _editKitchen),
  AuditScene(
    'Personalizar divisão decorada',
    route: _editKitchen,
    home: _decoratedHousehold,
  ),
  AuditScene(
    'Personalizar divisão de nome comprido',
    route: AppRoutes.customizeZone('z-comprida'),
  ),
  AuditScene(
    'Personalizar, objeto escolhido',
    route: _editKitchen,
    open: _taps(['decor-item-sofa_2']),
  ),
  AuditScene(
    'Personalizar, objeto que não cabe',
    route: AppRoutes.customizeZone('z-cor'),
    open: _taps(['decor-item-car']),
  ),
  AuditScene(
    'Personalizar, mover um objeto',
    route: _editKitchen,
    home: _decoratedHousehold,
    open: _taps([
      'decor-item-chair',
      'decor-add',
      'decor-move',
      'decor-move-up',
    ]),
  ),
  AuditScene(
    'Personalizar, pesquisa sem resultados',
    route: _editKitchen,
    open: (tester) async {
      await tapKey(tester, 'decor-category-kitchen');
      await tester.enterText(
        await reveal(tester, 'decor-search'),
        'nave espacial',
      );
      await tester.pumpAndSettle();
      await reveal(tester, 'decor-search-everywhere');
    },
  ),
  AuditScene(
    'Personalizar, chão',
    route: _editKitchen,
    open: (tester) async {
      await _editorTab(tester, 'Chão');
      await tapKey(tester, 'floor_wood_light');
    },
  ),
  AuditScene(
    'Personalizar, paredes',
    route: _editKitchen,
    open: (tester) async {
      await _editorTab(tester, 'Paredes');
      await tapKey(tester, 'wall_ink');
    },
  ),
  AuditScene(
    'Personalizar, falha ao guardar',
    route: _editKitchen,
    home: () => AuditHousehold()..decorations.saveError = StateError('falha'),
    open: _taps(['decor-item-sofa_2', 'decor-add', 'decor-save']),
  ),
  AuditScene(
    'Personalizar, conflito ao guardar',
    route: _editKitchen,
    home: () => AuditHousehold()
      ..decorations.saveError = const PostgrestException(
        message: 'conflito',
        code: 'PT409',
      ),
    open: _taps(['decor-item-sofa_2', 'decor-add', 'decor-save']),
  ),
  AuditScene(
    'Personalizar para quem não é admin',
    route: _editKitchen,
    home: _memberHousehold,
  ),
  AuditScene(
    'Personalizar divisão que já não existe',
    route: AppRoutes.customizeZone('apagada'),
  ),
  const AuditScene(
    'Planta por criar',
    route: AppRoutes.floorplan,
    home: _emptyHousehold,
  ),
  const AuditScene('Pontos', route: AppRoutes.points),
  const AuditScene(
    'Pontos sem eventos',
    route: AppRoutes.points,
    home: _emptyHousehold,
  ),
  const AuditScene('Conta', route: AppRoutes.account),
  const AuditScene('Avatares', route: AppRoutes.avatars),
  const AuditScene(
    'Avatares por criar',
    route: AppRoutes.avatars,
    home: _emptyHousehold,
  ),
  const AuditScene('Editor do meu avatar', route: AppRoutes.myAvatar),
  AuditScene(
    'Editor de um animal',
    route: AppRoutes.animalAvatar('av-animal-1'),
  ),
  for (final (name, route) in _lifeRoutes) ...[
    AuditScene(name, route: route, home: _livelyHousehold),
    AuditScene('$name por estrear', route: route),
    AuditScene(
      '$name sem servidor atualizado',
      route: route,
      home: _outdatedServer,
    ),
  ],
  AuditScene(
    'Editor de uma criança',
    route: AppRoutes.spaceChildAvatar('c1'),
    home: _livelyHousehold,
  ),
  AuditScene(
    'Personalizar com artigos premium',
    route: _editKitchen,
    home: _livelyHousehold,
  ),
  AuditScene(
    'Editor de um animal que já não existe',
    route: AppRoutes.animalAvatar('apagado'),
  ),
  AuditScene(
    'Privacidade com exportação',
    route: AppRoutes.privacy,
    open: _taps(['privacy-export']),
  ),
];

/// Estados de espera, com esqueletos ou uma roda a girar.
final auditLoadingScreens = <AuditScene>[
  for (final (name, route) in _spaceRoutes)
    AuditScene('$name a carregar', route: route, home: _loading, settle: false),
];

/// Estados de erro, sempre com um botão para tentar outra vez.
final auditErrorScreens = <AuditScene>[
  for (final (name, route) in [
    ..._spaceRoutes,
    ('Pontos', AppRoutes.points),
    ('Conta', AppRoutes.account),
    ('Avatares', AppRoutes.avatars),
    for (final life in _lifeRoutes)
      if (life.$2 != AppRoutes.redeemCode) life,
  ])
    AuditScene('$name com erro', route: route, home: _failing),
];

final _lifeRoutes = [
  ('Espaço e configurações', AppRoutes.spaceHome),
  ('Objetivos', AppRoutes.spaceGoals),
  ('Animais do espaço', AppRoutes.spaceAnimals),
  ('Crianças', AppRoutes.spaceChildren),
  ('Convite da edição', AppRoutes.editionInvite),
  ('Resgatar código', AppRoutes.redeemCode),
];

final _spaceRoutes = [
  ('O meu dia', AppRoutes.dashboard),
  ('Tarefas', AppRoutes.tasks),
  ('Compras', AppRoutes.shopping),
  ('Despesas', AppRoutes.expenses),
  ('Luma', AppRoutes.luma),
  ('Membros', AppRoutes.members),
  ('Planta', AppRoutes.floorplan),
  ('Personalizar divisão', _editKitchen),
];

/// Diálogos, menus, calendários e avisos por cima dos ecrãs.
final auditOverlays = <AuditScene>[
  AuditScene(
    'Entrada: recuperar palavra-passe',
    route: AppRoutes.auth,
    home: _signedOut,
    open: _taps(['auth-forgot', 'auth-reset-submit']),
  ),
  AuditScene(
    'Espaços: criar',
    route: AppRoutes.spaces,
    open: _taps(['space-create', 'space-create-submit']),
  ),
  AuditScene(
    'Espaços: aceitar convite',
    route: AppRoutes.spaces,
    home: () => AuditHousehold()..invites.acceptError = StateError('falha'),
    open: (tester) async {
      await tapKey(tester, 'space-accept-invite');
      await tester.enterText(
        find.byKey(const Key('space-accept-token')),
        'a1b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f60718',
      );
      await tapKey(tester, 'space-accept-submit');
    },
  ),
  AuditScene(
    'Espaços: menu',
    route: AppRoutes.spaces,
    open: _taps(['space-actions-s1']),
    followsTheme: false,
  ),
  AuditScene(
    'Espaços: mudar o nome',
    route: AppRoutes.spaces,
    open: _taps(['space-actions-s1', 'space-rename-s1']),
  ),
  AuditScene(
    'Espaços: eliminar',
    route: AppRoutes.spaces,
    open: _taps(['space-actions-s1', 'space-delete-s1']),
  ),
  AuditScene(
    'Painel: mais opções',
    route: AppRoutes.dashboard,
    open: (tester) async {
      if (find.byKey(const Key('dash-more-menu')).evaluate().isEmpty) return;
      await tapKey(tester, 'dash-more-menu');
    },
  ),
  AuditScene(
    'Tarefas: criar com erros',
    route: AppRoutes.tasks,
    open: _taps(['tasks-create', 'task-create-submit']),
  ),
  AuditScene(
    'Tarefas: escolher responsável',
    route: AppRoutes.tasks,
    open: _taps(['tasks-create', 'task-assignee']),
    followsTheme: false,
  ),
  AuditScene(
    'Tarefas: calendário',
    route: AppRoutes.tasks,
    open: _taps(['tasks-create', 'task-due']),
  ),
  AuditScene(
    'Tarefa: novo material',
    route: AppRoutes.tasks,
    open: _taps(['task-tile-t1', 'supply-create', 'supply-create-submit']),
  ),
  AuditScene(
    'Tarefa: cancelar',
    route: AppRoutes.tasks,
    open: _taps(['task-tile-t1', 'task-cancel']),
  ),
  AuditScene(
    'Tarefa: eliminar',
    route: AppRoutes.tasks,
    open: _taps(['task-tile-t1', 'task-delete']),
  ),
  AuditScene(
    'Tarefa: criar despesa',
    route: AppRoutes.tasks,
    open: _taps(['task-tile-t1', 'task-create-expense']),
  ),
  AuditScene(
    'Compras: adicionar com erro',
    route: AppRoutes.shopping,
    open: _taps(['shopping-create', 'shopping-create-submit']),
  ),
  AuditScene(
    'Compras: menu do artigo',
    route: AppRoutes.shopping,
    open: _taps(['shopping-menu-i1']),
    followsTheme: false,
  ),
  AuditScene(
    'Compras: quantidade',
    route: AppRoutes.shopping,
    open: _taps(['shopping-menu-i1', 'shopping-edit-qty-i1']),
  ),
  AuditScene(
    'Compras: eliminar',
    route: AppRoutes.shopping,
    open: _taps(['shopping-menu-i1', 'shopping-delete-i1']),
  ),
  AuditScene(
    'Despesas: criar com erros',
    route: AppRoutes.expenses,
    open: _taps(['expenses-create', 'expenses-create-submit']),
  ),
  AuditScene(
    'Despesas: rateio por quotas',
    route: AppRoutes.expenses,
    open: (tester) async {
      await tapKey(tester, 'expenses-create');
      await _choose(tester, 'expenses-split', 'Pesos');
      await reveal(tester, 'expenses-weight-u2');
    },
  ),
  AuditScene(
    'Despesas: rateio exato com erro',
    route: AppRoutes.expenses,
    open: (tester) async {
      await tapKey(tester, 'expenses-create');
      await tester.enterText(
        find.byKey(const Key('expenses-title')),
        longExpenseTitle,
      );
      await tester.enterText(
        find.byKey(const Key('expenses-amount')),
        '1000000,00',
      );
      await _choose(tester, 'expenses-split', 'Valores exatos');
      await tapKey(tester, 'expenses-create-submit');
    },
  ),
  AuditScene(
    'Despesas: quem pagou',
    route: AppRoutes.expenses,
    open: _taps(['expenses-create', 'expenses-paid-by']),
    followsTheme: false,
  ),
  AuditScene(
    'Despesas: acertar contas',
    route: AppRoutes.expenses,
    open: _taps(['expenses-settle', 'expenses-settle-submit']),
  ),
  AuditScene(
    'Despesas: menu da despesa',
    route: AppRoutes.expenses,
    open: _taps(['expenses-menu-e1']),
    followsTheme: false,
  ),
  AuditScene(
    'Despesas: eliminar despesa',
    route: AppRoutes.expenses,
    open: _taps(['expenses-menu-e1', 'expenses-delete-e1']),
  ),
  AuditScene(
    'Despesas: eliminar acerto',
    route: AppRoutes.expenses,
    open: _taps(['settlements-menu-st1', 'settlements-delete-st1']),
  ),
  AuditScene(
    'Luma: nova regra com erros',
    route: AppRoutes.luma,
    open: _taps(['luma-add-rule', 'luma-rule-save']),
  ),
  AuditScene(
    'Luma: calendário',
    route: AppRoutes.luma,
    open: _taps(['luma-start']),
  ),
  AuditScene(
    'Luma: aprovar',
    route: AppRoutes.luma,
    open: _taps(['luma-approve-prop1']),
  ),
  AuditScene(
    'Luma: rejeitar',
    route: AppRoutes.luma,
    open: _taps(['luma-reject-prop1']),
  ),
  AuditScene(
    'Luma: trocar a pessoa',
    route: AppRoutes.luma,
    open: _taps(['luma-reassign-prop1-1']),
  ),
  for (final (name, keys) in [
    ('aceitar', ['maintenance-accept-mp1']),
    ('saltar', ['maintenance-skip-mp1']),
    ('juntar com erros', ['maintenance-add', 'maintenance-save']),
    ('mudar', ['maintenance-menu-m1', 'maintenance-edit-m1']),
    ('apagar', ['maintenance-menu-m1', 'maintenance-remove-m1']),
  ])
    AuditScene(
      'Manutenção: $name',
      route: AppRoutes.luma,
      home: _livelyHousehold,
      open: _lumaTab('Manutenção', keys),
    ),
  AuditScene(
    'Carga: mudar a disponibilidade',
    route: AppRoutes.luma,
    home: _livelyHousehold,
    open: _lumaTab('Carga', ['availability-change']),
  ),
  AuditScene(
    'Compras: não sugerir mais',
    route: AppRoutes.shopping,
    home: _livelyHousehold,
    open: _taps(['suggest-mute-Leite']),
  ),
  AuditScene(
    'Luma: menu da regra',
    route: AppRoutes.luma,
    open: (tester) async {
      await _rulesTab(tester);
      await tapKey(tester, 'luma-rule-menu-r1');
    },
    followsTheme: false,
  ),
  AuditScene(
    'Luma: eliminar regra',
    route: AppRoutes.luma,
    open: (tester) async {
      await _rulesTab(tester);
      await tapKey(tester, 'luma-rule-menu-r1');
      await tapKey(tester, 'luma-rule-delete-r1');
    },
  ),
  AuditScene(
    'Membros: menu',
    route: AppRoutes.members,
    open: _taps(['members-actions-u2']),
    followsTheme: false,
  ),
  AuditScene(
    'Membros: mudar papel',
    route: AppRoutes.members,
    open: _taps(['members-actions-u2', 'members-demote-u2']),
  ),
  AuditScene(
    'Membros: remover',
    route: AppRoutes.members,
    open: _taps(['members-actions-u2', 'members-remove-u2']),
  ),
  AuditScene(
    'Membros: passar a posse',
    route: AppRoutes.members,
    open: _taps(['members-actions-u2', 'members-transfer-u2']),
  ),
  AuditScene(
    'Membros: ajustar pontos com erros',
    route: AppRoutes.members,
    open: _taps(['members-adjust-points-u2', 'adjust-points-save']),
  ),
  AuditScene(
    'Membros: papel do convite',
    route: AppRoutes.members,
    open: _taps(['members-invite']),
  ),
  AuditScene(
    'Membros: convite criado',
    route: AppRoutes.members,
    open: _taps(['members-invite', 'members-invite-create-confirm']),
  ),
  AuditScene(
    'Membros: anular convite',
    route: AppRoutes.members,
    open: _taps(['members-invite-revoke-inv-cheio-1']),
  ),
  AuditScene(
    'Membros: sair sendo dono',
    route: AppRoutes.members,
    open: _taps(['members-leave-space']),
  ),
  AuditScene(
    'Membros: escolher novo dono',
    route: AppRoutes.members,
    open: _taps(['members-leave-space', 'members-leave-owner-transfer']),
  ),
  AuditScene(
    'Membros: sair com contas por acertar',
    route: AppRoutes.members,
    home: _memberHousehold,
    open: _taps(['members-leave-space']),
  ),
  AuditScene(
    'Membros: sair sem saber o saldo',
    route: AppRoutes.members,
    home: () =>
        _memberHousehold()
          ..rpc.errors['my_dashboard'] = StateError('falha de teste'),
    open: _taps(['members-leave-space']),
  ),
  AuditScene(
    'Planta: nova zona com erros',
    route: AppRoutes.floorplan,
    open: _taps(['floorplan-add', 'floorplan-zone-save']),
  ),
  AuditScene(
    'Planta: editar zona',
    route: AppRoutes.floorplan,
    open: _taps(['floorplan-item-z-comprida']),
  ),
  AuditScene(
    'Planta: eliminar zona',
    route: AppRoutes.floorplan,
    open: _taps(['floorplan-item-z-comprida', 'floorplan-zone-delete']),
  ),
  AuditScene(
    'Planta: eliminar zona com decoração',
    route: AppRoutes.floorplan,
    home: _decoratedHousehold,
    open: _taps(['floorplan-item-z-k', 'floorplan-zone-delete']),
  ),
  AuditScene(
    'Planta: trocar de modelo com decoração',
    route: AppRoutes.floorplan,
    home: _decoratedHousehold,
    open: _taps(['floorplan-templates', 'floorplan-template-${t2Template.id}']),
  ),
  AuditScene(
    'Personalizar: lista de objetos',
    route: _editKitchen,
    home: _decoratedHousehold,
    open: (tester) async {
      // Em computador a lista está sempre à vista.
      if (find.byKey(const Key('decor-open-list')).evaluate().isEmpty) return;
      await tapKey(tester, 'decor-open-list');
    },
  ),
  AuditScene(
    'Personalizar: mudar a cor',
    route: _editKitchen,
    open: _taps([
      'decor-item-bed_single',
      'decor-add',
      'decor-color',
      'decor-paint-cushions-color_lavender',
    ]),
  ),
  AuditScene(
    'Planta: regar e podar',
    route: AppRoutes.floorplan,
    home: _decoratedHousehold,
    open: _taps(['floorplan-item-z-k', 'plant-water-p1']),
  ),
  AuditScene(
    'Planta: regar sem ser admin, com erro',
    route: AppRoutes.floorplan,
    home: () =>
        _decoratedHousehold(role: SpaceRole.member)
          ..decorations.careError = StateError('falha'),
    open: _taps(['floorplan-item-z-k', 'plant-prune-p1']),
  ),
  AuditScene(
    'Personalizar: sair sem guardar',
    route: _editKitchen,
    open: (tester) async {
      await tapKey(tester, 'decor-item-sofa_2');
      await tapKey(tester, 'decor-add');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    },
  ),
  AuditScene(
    'Planta: modelos',
    route: AppRoutes.floorplan,
    open: _taps(['floorplan-templates']),
  ),
  AuditScene(
    'Planta: trocar de modelo',
    route: AppRoutes.floorplan,
    open: _taps(['floorplan-templates', 'floorplan-template-${t2Template.id}']),
  ),
  AuditScene(
    'Planta: ver zona sem ser admin',
    route: AppRoutes.floorplan,
    home: _memberHousehold,
    open: _taps(['floorplan-item-z-comprida']),
  ),
  AuditScene(
    'Avatares: juntar um animal sem nome',
    route: AppRoutes.avatars,
    open: _taps(['avatars-add-animal', 'avatars-animal-save']),
  ),
  AuditScene(
    'Avatares: apagar um animal',
    route: AppRoutes.avatars,
    open: _taps([
      'avatars-animal-menu-av-animal-1',
      'avatars-animal-delete-av-animal-1',
    ]),
  ),
  AuditScene(
    'Animais do espaço: juntar',
    route: AppRoutes.spaceAnimals,
    home: _livelyHousehold,
    open: _taps(['animal-add', 'name-dialog-save']),
  ),
  AuditScene(
    'Animais do espaço: mudar de divisão',
    route: AppRoutes.spaceAnimals,
    home: _livelyHousehold,
    open: _taps(['animal-move-a1']),
  ),
  AuditScene(
    'Animais do espaço: retirar',
    route: AppRoutes.spaceAnimals,
    home: _livelyHousehold,
    open: _taps(['animal-menu-a1', 'animal-remove-a1']),
  ),
  AuditScene(
    'Crianças: criar',
    route: AppRoutes.spaceChildren,
    home: _livelyHousehold,
    open: _taps(['child-add', 'name-dialog-save']),
  ),
  AuditScene(
    'Convite da edição pronto',
    route: AppRoutes.editionInvite,
    home: _livelyHousehold,
    open: (tester) async {
      await tester.enterText(
        find.byKey(const Key('edition-name')),
        'Maria José',
      );
      await tester.enterText(
        find.byKey(const Key('edition-email')),
        'maria@exemplo.pt',
      );
      await tapKey(tester, 'edition-submit');
      await tapKey(tester, 'edition-copy');
    },
  ),
  AuditScene(
    'Código resgatado',
    route: AppRoutes.redeemCode,
    home: _livelyHousehold,
    open: (tester) async {
      await tester.enterText(find.byKey(const Key('redeem-code')), 'avamaria1');
      await tapKey(tester, 'redeem-submit');
    },
  ),
  AuditScene(
    'Editor do avatar: sair sem guardar',
    route: AppRoutes.myAvatar,
    open: (tester) async {
      await tester.tap(find.byKey(AvatarEditorKeys.surprise));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(AvatarEditorKeys.back));
      await tester.pumpAndSettle();
    },
  ),
  AuditScene(
    'Conta: eliminar',
    route: AppRoutes.account,
    open: _taps(['account-delete']),
  ),
  AuditScene(
    'Conta: eliminar com erro',
    route: AppRoutes.account,
    home: () => AuditHousehold()..account.deleteError = StateError('falha'),
    open: _taps(['account-delete', 'account-delete-confirm']),
  ),
  AuditScene(
    'Conta: aviso de nome guardado',
    route: AppRoutes.account,
    open: (tester) async {
      await tester.enterText(
        find.byKey(const Key('account-name')),
        'Maria da Conceição',
      );
      await tester.pump();
      await tapKey(tester, 'account-save', settle: false);
      await tester.pump(const Duration(milliseconds: 750));
    },
    settle: false,
  ),
];
