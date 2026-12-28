/// Apoio aos testes de endurecimento antes da 1.0: uma casa com dados
/// extremos (nomes no limite, um milhão de euros), a app verdadeira aberta em
/// qualquer tamanho e modo, e medidores de contraste, alvos e recortes.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/feedback/lumina_feedback.dart';
import 'package:lumina/app.dart';
import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/core/theme/color_theme_provider.dart';
import 'package:lumina/core/theme/lumina_palette.dart';
import 'package:lumina/core/theme/theme_mode_provider.dart';
import 'package:lumina/data/repositories/current_space_store.dart';
import 'package:lumina/domain/models/avatar_catalog.dart';
import 'package:lumina/domain/models/avatar_defaults.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/saved_avatar.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:lumina/domain/models/floorplan.dart';
import 'package:lumina/domain/models/luma.dart';
import 'package:lumina/domain/models/points_event.dart';
import 'package:lumina/domain/models/settlement.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:lumina/domain/models/space.dart';
import 'package:lumina/domain/models/space_invite.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/domain/models/task_supply.dart';
import 'package:lumina/shared/widgets/lumina_focus_ring.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'luma_care_fakes.dart';
import 'space_life_fakes.dart';

/// Tamanhos auditados: telemóvel mais estreito que ainda se vende, telemóvel
/// comum e Web em computador.
const narrowPhone = Size(320, 640);
const commonPhone = Size(360, 780);
const webDesktop = Size(1280, 800);

const auditedSizes = <String, Size>{
  '320x640': narrowPhone,
  '360x780': commonPhone,
  '1280x800': webDesktop,
};

/// Alvo de toque: 48 dp é a regra da app, 44 dp é o mínimo aceite.
const touchTarget = Size(48, 48);
const minimumTouchTarget = Size(44, 44);

/// Textos no limite que a base de dados aceita.
const longPersonName =
    'Maria da Conceição de Albuquerque e Vasconcelos Sottomayor';
const longSpaceName =
    'Casa da avó Graça em Vila Nova de Milfontes, com quintal, garagem e '
    'arrecadação';
const longTaskTitle =
    'Limpar a fundo a cozinha, o forno, o frigorífico e os armários de cima '
    'antes de chegarem as visitas do fim de semana';
const longItemName =
    'Detergente ecológico para a máquina da loiça, sem perfume, em pastilhas '
    'grandes';
const longExpenseTitle =
    'Compras grandes do mês no mercado, na mercearia da esquina e na '
    'drogaria, com entrega em casa e gorjeta incluída';

/// Hora fixa de todos os cenários, para nenhum prazo depender do dia.
final auditNow = DateTime(2026, 12, 27, 10);

bool _fontsLoaded = false;

/// Carrega as letras e os ícones verdadeiros da app. A fonte dos testes tem
/// letras quadradas: serve para apertar o texto, não para ver o que se lê.
Future<void> loadLuminaFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final manifest = jsonDecode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List<dynamic>)) {
      loader.addFont(
        rootBundle.load((font as Map<String, dynamic>)['asset'] as String),
      );
    }
    await loader.load();
  }
}

/// O avatar de quem tem sessão, o de outra pessoa e tantos animais quantos
/// cabem, menos um, para o botão de juntar ficar à vista.
List<SavedAvatar> auditAvatars() => [
  SavedAvatar(id: 'av-eu', ownerId: 'u1', recipe: defaultPersonAvatar('u1')),
  for (var i = 1; i < kMaxAnimalAvatars; i++)
    SavedAvatar(
      id: 'av-animal-$i',
      ownerId: 'u1',
      name: i == 1 ? 'Dona Farrusca de Trás-os-Montes e Douro' : 'Bolota $i',
      recipe: defaultAnimalAvatar(
        'animal-$i',
        species: i.isEven ? AvatarCatalog.cat : AvatarCatalog.dog,
      ),
    ),
];

/// Casa com cinco pessoas e tudo cheio: é o pior caso para o espaço no ecrã.
class AuditHousehold {
  AuditHousehold({bool full = true, SpaceRole role = SpaceRole.admin})
    : auth = FakeAuth(signedIn: true),
      store = MemoryCurrentSpaceStore(),
      rpc = FakeDashRpc(),
      points = FakePoints(full ? _events : const []),
      account = FakeAccount(displayName: longPersonName),
      privacy = FakePrivacy(),
      spaces = FakeSpaces([
        SpaceSummary(
          id: 's1',
          name: longSpaceName,
          kind: SpaceKind.house,
          role: role,
          relationship: role == SpaceRole.admin ? 'owner' : 'resident',
        ),
        const SpaceSummary(
          id: 's2',
          name: 'Arrumos',
          kind: SpaceKind.garage,
          role: SpaceRole.member,
        ),
      ]),
      members = FakeSpaceMembers([
        SpaceMember(
          userId: 'u1',
          role: role,
          displayName: longPersonName,
          relationship: role == SpaceRole.admin ? 'owner' : 'resident',
          showInRanking: true,
        ),
        if (full) ..._others,
      ]),
      tasks = FakeTasks(full ? _tasks : const []),
      shopping = FakeShopping(full ? _items : const []),
      expenses = FakeExpenseStore(
        items: full ? _expenses : const [],
        settlements: full ? _settlements : const [],
        settlementPeople: [
          const SettlementPerson(id: 'u1', displayName: longPersonName),
          for (final m in _others)
            SettlementPerson(id: m.userId, displayName: m.displayName),
        ],
        balance: full ? -maxExpenseAmountCents : 0,
      ),
      invites = FakeSpaceInvites(
        pending: [
          if (full)
            for (var i = 1; i <= 2; i++)
              SpaceInvite(
                id: 'inv-cheio-$i',
                spaceId: 's1',
                token: 'a1b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f6071$i',
                role: i == 1 ? SpaceRole.member : SpaceRole.admin,
                invitedBy: 'u1',
                expiresAt: DateTime(2027, 1, 2),
              ),
        ],
      ),
      floorplan = FakeFloorplan(
        plan: full ? const Floorplan(id: 'fp1', spaceId: 's1') : null,
        zones: full ? _zones : const [],
      ),
      decorations = FakeZoneDecorations(),
      avatars = FakeAvatars(full ? auditAvatars() : []),
      luma = FakeLumaStore(
        rules: full ? _rules : const [],
        proposals: full ? _proposals : const [],
      ) {
    if (full) tasks.supplies.addAll(_supplies);
    luma.now = auditNow;
    rpc.responses['my_dashboard'] = {
      'open_tasks': full ? 128 : 0,
      'due_soon': full ? 12 : 0,
      'overdue': full ? 7 : 0,
      'balance_cents': full ? -maxExpenseAmountCents : 0,
      'points': full ? 123456 : 0,
      'my_shopping_needed': full ? 45 : 0,
    };
    rpc.responses['space_dashboard'] = {
      'zones': [
        if (full)
          for (final z in _zones)
            {
              'zone_id': z.id,
              'name': z.name,
              'todo': 12,
              'in_progress': 3,
              'done': 104,
              'cancelled': 1,
            },
        if (full)
          {
            'zone_id': null,
            'name': null,
            'todo': 1,
            'in_progress': 0,
            'done': 0,
            'cancelled': 0,
          },
      ],
      'shopping_needed': full ? 45 : 0,
      'points_total': full ? 654321 : null,
      'ranking': [
        if (full)
          for (final (i, m) in [
            ('u1', longPersonName),
            for (final m in _others) (m.userId, m.displayName),
          ].indexed)
            {'user_id': m.$1, 'display_name': m.$2, 'total': 123456 ~/ (i + 1)},
      ],
      'balances': [
        if (full)
          for (final (i, m) in [
            ('u1', longPersonName),
            for (final m in _others) (m.userId, m.displayName),
          ].indexed)
            {
              'user_id': m.$1,
              'display_name': m.$2,
              'balance_cents': i.isEven
                  ? -maxExpenseAmountCents
                  : maxExpenseAmountCents,
            },
      ],
    };
  }

  final FakeAuth auth;
  final MemoryCurrentSpaceStore store;
  final FakeDashRpc rpc;
  final FakePoints points;
  final FakeAccount account;
  final FakePrivacy privacy;
  final FakeSpaces spaces;
  final FakeSpaceMembers members;
  final FakeTasks tasks;
  final FakeShopping shopping;
  final FakeExpenseStore expenses;
  final FakeSpaceInvites invites;
  final FakeFloorplan floorplan;
  final FakeZoneDecorations decorations;
  final FakeAvatars avatars;
  final FakeLumaStore luma;
  final goals = FakeGoals();
  final spaceAnimals = FakeSpaceAnimals(null, () => auditNow);
  final children = FakeChildren();
  final editions = FakeEditions();
  final decorAccess = FakeDecorAccess();
  final maintenance = FakeMaintenance();
  final fairness = FakeFairness();
  final suggestions = FakeSuggestions();

  Widget app() => scoped(
    const LuminaApp(),
    auth: auth,
    store: store,
    rpc: rpc,
    points: points,
    account: account,
    privacy: privacy,
    spaces: spaces,
    members: members,
    tasks: tasks,
    shopping: shopping,
    expenses: expenses,
    invites: invites,
    floorplan: floorplan,
    decorations: decorations,
    avatars: avatars,
    luma: luma,
    goals: goals,
    spaceAnimals: spaceAnimals,
    children: children,
    editions: editions,
    decorAccess: decorAccess,
    maintenance: maintenance,
    fairness: fairness,
    suggestions: suggestions,
    clock: () => auditNow,
    haptics: (cue) async => cues.add(cue),
  );

  /// As respostas táteis pedidas, por ordem.
  final cues = <LuminaCue>[];

  static const _others = [
    SpaceMember(
      userId: 'u2',
      role: SpaceRole.admin,
      displayName: 'Maximiliano Figueiredo de Mascarenhas Barreto e Castro',
      showInRanking: true,
    ),
    SpaceMember(
      userId: 'u3',
      role: SpaceRole.member,
      displayName: 'Rui',
      showInRanking: true,
      canSeeExpenses: false,
    ),
    SpaceMember(
      userId: 'u4',
      role: SpaceRole.member,
      displayName: 'Constança Figueiredo',
      relationship: 'cleaner',
      canSeeOthersTasks: false,
    ),
    SpaceMember(userId: 'u5', role: SpaceRole.member, displayName: 'Zé'),
  ];

  static final _tasks = [
    Task(
      id: 't1',
      spaceId: 's1',
      title: longTaskTitle,
      status: TaskStatus.todo,
      createdAt: DateTime(2026, 12, 1),
      zoneId: 'z-k',
      dueAt: DateTime(2026, 12, 20, 20),
      points: 100,
      createdBy: 'u1',
      assigneeId: 'u2',
      conceivedBy: 'u1',
      plannedBy: 'u2',
    ),
    Task(
      id: 't2',
      spaceId: 's1',
      title: 'Regar as plantas',
      status: TaskStatus.inProgress,
      createdAt: DateTime(2026, 12, 2),
      zoneId: 'z-comprida',
      dueAt: DateTime(2026, 12, 28, 20),
      createdBy: 'u1',
      assigneeId: 'u1',
    ),
    Task(
      id: 't3',
      spaceId: 's1',
      title: 'Levar o lixo e a reciclagem',
      status: TaskStatus.done,
      createdAt: DateTime(2026, 12, 3),
      completedAt: DateTime(2026, 12, 4),
      dueAt: DateTime(2026, 12, 5, 20),
      points: 20,
      createdBy: 'u1',
      assigneeId: 'u2',
      executedBy: 'u2',
    ),
    Task(
      id: 't4',
      spaceId: 's1',
      title: 'Aspirar a sala',
      status: TaskStatus.done,
      createdAt: DateTime(2026, 12, 3),
      completedAt: DateTime(2026, 12, 4),
      zoneId: 'z-s',
      createdBy: 'u1',
      executedBy: 'u1',
    ),
    Task(
      id: 't5',
      spaceId: 's1',
      title: 'Lavar as janelas',
      status: TaskStatus.done,
      createdAt: DateTime(2026, 12, 3),
      completedAt: DateTime(2026, 12, 4),
      verifiedAt: DateTime(2026, 12, 5),
      createdBy: 'u1',
      executedBy: 'u2',
    ),
    Task(
      id: 't6',
      spaceId: 's1',
      title: 'Pintar o portão',
      status: TaskStatus.cancelled,
      createdAt: DateTime(2026, 12, 3),
      createdBy: 'u1',
    ),
    for (var i = 7; i <= 14; i++)
      Task(
        id: 't$i',
        spaceId: 's1',
        title: 'Tarefa número $i da semana',
        status: TaskStatus.todo,
        createdAt: DateTime(2026, 12, 6, i),
        dueAt: DateTime(2027, 1, i, 20),
        createdBy: 'u1',
        assigneeId: i.isEven ? 'u1' : 'u3',
      ),
  ];

  static final _supplies = [
    TaskSupply(
      id: 'mat1',
      taskId: 't1',
      spaceId: 's1',
      name: longItemName,
      isMissing: true,
      createdAt: DateTime(2026, 12, 1),
      quantity: 12,
      unit: 'embalagens',
    ),
    for (var i = 2; i <= 6; i++)
      TaskSupply(
        id: 'mat$i',
        taskId: 't1',
        spaceId: 's1',
        name: 'Material $i',
        isMissing: i.isEven,
        createdAt: DateTime(2026, 12, 1, i),
      ),
  ];

  static final _items = [
    ShoppingItem(
      id: 'i1',
      spaceId: 's1',
      name: longItemName,
      status: ShoppingStatus.needed,
      createdAt: DateTime(2026, 12, 1),
      quantity: 1234.5,
      unit: 'embalagens',
      sourceTaskId: 't1',
      sourceTaskTitle: longTaskTitle,
      addedBy: 'u1',
    ),
    ShoppingItem(
      id: 'i2',
      spaceId: 's1',
      name: 'Leite',
      status: ShoppingStatus.needed,
      createdAt: DateTime(2026, 12, 2),
      addedBy: 'u2',
    ),
    ShoppingItem(
      id: 'i3',
      spaceId: 's1',
      name: 'Papel de cozinha',
      status: ShoppingStatus.bought,
      createdAt: DateTime(2026, 12, 2),
      boughtAt: DateTime(2026, 12, 3),
      quantity: 6,
      unit: 'rolos',
      addedBy: 'u1',
    ),
    ShoppingItem(
      id: 'i4',
      spaceId: 's1',
      name: 'Velas de aniversário',
      status: ShoppingStatus.cancelled,
      createdAt: DateTime(2026, 12, 2),
      addedBy: 'u1',
    ),
    for (var i = 5; i <= 12; i++)
      ShoppingItem(
        id: 'i$i',
        spaceId: 's1',
        name: 'Artigo número $i',
        status: ShoppingStatus.needed,
        createdAt: DateTime(2026, 12, 3, i),
        addedBy: 'u1',
      ),
  ];

  static final _expenses = [
    Expense(
      id: 'e1',
      spaceId: 's1',
      title: longExpenseTitle,
      amountCents: maxExpenseAmountCents,
      currency: 'EUR',
      paidBy: 'u2',
      split: SplitMethod.equal,
      spentAt: DateTime(2026, 12, 20),
      createdBy: 'u2',
      createdAt: DateTime(2026, 12, 20),
      taskId: 't1',
    ),
    Expense(
      id: 'e2',
      spaceId: 's1',
      title: 'Luz',
      amountCents: 4550,
      currency: 'EUR',
      paidBy: 'u1',
      split: SplitMethod.shares,
      spentAt: DateTime(2026, 12, 19),
      createdBy: 'u1',
      createdAt: DateTime(2026, 12, 19),
    ),
    for (var i = 3; i <= 9; i++)
      Expense(
        id: 'e$i',
        spaceId: 's1',
        title: 'Despesa número $i',
        amountCents: 1000 * i + 99,
        currency: 'EUR',
        paidBy: i.isEven ? 'u1' : 'u3',
        split: SplitMethod.exact,
        spentAt: DateTime(2026, 12, 20 - i),
        createdBy: 'u1',
        createdAt: DateTime(2026, 12, 20 - i),
      ),
  ];

  static final _settlements = [
    Settlement(
      id: 'st1',
      spaceId: 's1',
      fromUser: 'u1',
      toUser: 'u2',
      amountCents: maxExpenseAmountCents,
      settledAt: DateTime(2026, 12, 21),
      createdBy: 'u1',
    ),
    Settlement(
      id: 'st2',
      spaceId: 's1',
      fromUser: 'u3',
      toUser: 'u1',
      amountCents: 1250,
      settledAt: DateTime(2026, 12, 22),
      createdBy: 'u1',
    ),
  ];

  static Zone _zone(
    String id,
    String name,
    ZoneKind kind,
    int x,
    int y,
    int width,
    int height,
    int order,
  ) => Zone(
    id: id,
    floorplanId: 'fp1',
    spaceId: 's1',
    name: name,
    kind: kind,
    x: x,
    y: y,
    width: width,
    height: height,
    sortOrder: order,
  );

  static final _zones = [
    livingZone,
    kitchenZone,
    _zone('z-q1', 'zone.bedroom_1', ZoneKind.bedroom, 0, 5, 4, 4, 2),
    _zone('z-q2', 'zone.bedroom_2', ZoneKind.bedroom, 4, 5, 4, 4, 3),
    _zone('z-wc', 'zone.bathroom', ZoneKind.bathroom, 8, 5, 2, 3, 4),
    _zone('z-lav', 'zone.laundry', ZoneKind.laundry, 10, 5, 2, 3, 5),
    _zone('z-cor', 'zone.hallway', ZoneKind.hallway, 8, 8, 4, 1, 6),
    _zone(
      'z-comprida',
      'Varanda das plantas aromáticas da avó e do estendal da roupa',
      ZoneKind.balcony,
      0,
      9,
      8,
      3,
      7,
    ),
    _zone('z-gar', 'zone.garage_bay_1', ZoneKind.garageBay, 8, 9, 4, 3, 8),
  ];

  static final _rules = [
    TaskRule(
      id: 'r1',
      spaceId: 's1',
      title: longTaskTitle,
      points: 100,
      recurrence: Recurrence.weekly,
      weekday: 6,
      mode: AssignmentMode.rotation,
      rotationIndex: 0,
      active: true,
      zoneId: 'z-comprida',
      createdAt: DateTime(2026, 11, 1),
      members: const [
        TaskRuleMember(userId: 'u1', position: 0),
        TaskRuleMember(userId: 'u2', position: 1),
        TaskRuleMember(userId: 'u4', position: 2),
      ],
    ),
    TaskRule(
      id: 'r2',
      spaceId: 's1',
      title: 'Levar o lixo',
      points: 5,
      recurrence: Recurrence.daily,
      mode: AssignmentMode.fixed,
      fixedUserId: 'u2',
      rotationIndex: 0,
      active: true,
      createdAt: DateTime(2026, 11, 2),
    ),
    TaskRule(
      id: 'r3',
      spaceId: 's1',
      title: 'Limpar o esquentador',
      points: 30,
      recurrence: Recurrence.monthly,
      mode: AssignmentMode.fixed,
      fixedUserId: 'u1',
      rotationIndex: 0,
      active: false,
      createdAt: DateTime(2026, 11, 3),
    ),
  ];

  static final _proposals = [
    LumaProposal(
      id: 'prop1',
      spaceId: 's1',
      periodStart: DateTime(2026, 12, 28),
      periodEnd: DateTime(2027, 1, 3),
      status: ProposalStatus.pending,
      createdAt: DateTime(2026, 12, 27),
      items: [
        for (final (i, who) in const ['u1', 'u2', 'u3', 'u4', null].indexed)
          LumaProposalItem(
            id: 'prop1-$i',
            proposalId: 'prop1',
            ruleId: i == 0 ? 'r1' : 'r2',
            ruleTitle: i == 0 ? longTaskTitle : 'Levar o lixo',
            assigneeId: who,
            dueAt: DateTime(2026, 12, 28 + i, 20),
            reason: i == 0 ? 'rotação' : 'fixa',
          ),
      ],
    ),
    for (final (i, status) in const [
      ProposalStatus.approved,
      ProposalStatus.rejected,
    ].indexed)
      LumaProposal(
        id: 'prop${i + 2}',
        spaceId: 's1',
        periodStart: DateTime(2026, 12, 14 - 7 * i),
        periodEnd: DateTime(2026, 12, 20 - 7 * i),
        status: status,
        createdAt: DateTime(2026, 12, 13 - 7 * i),
        items: [
          LumaProposalItem(
            id: 'prop${i + 2}-0',
            proposalId: 'prop${i + 2}',
            ruleId: 'r2',
            ruleTitle: 'Levar o lixo',
            assigneeId: 'u2',
            dueAt: DateTime(2026, 12, 14 - 7 * i, 20),
            reason: 'fixa',
          ),
        ],
      ),
  ];

  static final _events = [
    for (final (i, (reason, value)) in const [
      (PointsReason.taskDone, 100),
      (PointsReason.onTimeBonus, 20),
      (PointsReason.taskReopened, -120),
      (PointsReason.manualAdjust, -10000),
      (PointsReason.manualAdjust, 10000),
      (PointsReason.taskDone, 10),
      (PointsReason.taskDone, 15),
      (PointsReason.taskDone, 25),
    ].indexed)
      PointsEvent(
        id: 'ev$i',
        spaceId: 's1',
        userId: 'u1',
        reason: reason,
        points: value,
        createdAt: DateTime(2026, 12, 26 - i),
        note: reason == PointsReason.manualAdjust
            ? 'Acerto combinado ao jantar por causa das férias da Páscoa'
            : null,
      ),
  ];
}

/// Prepara o aparelho: tamanho, modo claro ou escuro, letra e barras do sistema.
void prepareDevice(
  WidgetTester tester, {
  Size size = commonPhone,
  ThemeMode mode = ThemeMode.light,
  LuminaColorTheme colorTheme = LuminaColorTheme.standard,
  double textScale = 1,
  double systemBarHeight = 0,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  if (systemBarHeight > 0) {
    final padding = FakeViewPadding(top: 24, bottom: systemBarHeight);
    tester.view.padding = padding;
    tester.view.viewPadding = padding;
  }
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  // A fita «DEBUG» tapa o canto superior direito e não existe na app final.
  WidgetsApp.debugAllowBannerOverride = false;
  SharedPreferences.setMockInitialValues({
    themeModeStorageKey: themeModeToStorage(mode),
    colorThemeStorageKey: colorTheme.key,
  });
}

/// Abre a app verdadeira (router, tema e idioma incluídos) na rota pedida.
Future<ProviderContainer> openLumina(
  WidgetTester tester,
  AuditHousehold home, {
  Size size = commonPhone,
  ThemeMode mode = ThemeMode.light,
  LuminaColorTheme colorTheme = LuminaColorTheme.standard,
  double textScale = 1,
  double systemBarHeight = 0,
  String route = AppRoutes.dashboard,
  bool settle = true,
}) async {
  prepareDevice(
    tester,
    size: size,
    mode: mode,
    colorTheme: colorTheme,
    textScale: textScale,
    systemBarHeight: systemBarHeight,
  );
  if (home.auth.isSignedIn) await home.store.write('u1', 's1');
  await tester.pumpWidget(home.app());
  await tester.pump();
  final container = ProviderScope.containerOf(
    tester.element(find.byType(LuminaApp)),
  );
  container.read(routerProvider).go(route);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
  return container;
}

/// Lista vertical maior do ecrã atual, que é onde vive o conteúdo.
Finder mainScrollable(WidgetTester tester) {
  Element? best;
  var bestArea = 0.0;
  for (final element
      in find
          .byWidgetPredicate(
            (w) =>
                w is Scrollable &&
                axisDirectionToAxis(w.axisDirection) == Axis.vertical,
          )
          .hitTestable()
          .evaluate()) {
    if (element.findAncestorWidgetOfExactType<EditableText>() != null) {
      continue;
    }
    if (!(ModalRoute.of(element)?.isCurrent ?? true)) continue;
    final box = element.renderObject! as RenderBox;
    final area = box.size.width * box.size.height;
    if (area > bestArea) {
      best = element;
      bestArea = area;
    }
  }
  return best == null
      ? find.byWidgetPredicate((_) => false)
      : find.byElementPredicate((e) => identical(e, best));
}

/// Traz para o ecrã o widget com esta chave, mesmo que a lista ainda não o
/// tenha construído.
Future<Finder> reveal(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  if (target.evaluate().isEmpty) {
    final scrollable = mainScrollable(tester);
    if (scrollable.evaluate().isNotEmpty) {
      // Procura sempre a partir do topo: o alvo pode ter ficado para cima.
      tester.state<ScrollableState>(scrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      // Com letra a 200% uma lista cheia passa bem dos 50 passos de origem.
      await tester.scrollUntilVisible(
        target,
        120,
        scrollable: scrollable,
        maxScrolls: 400,
      );
    }
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  return target;
}

/// Toca no widget com esta chave, deslocando a lista se for preciso.
Future<void> tapKey(
  WidgetTester tester,
  String key, {
  bool settle = true,
}) async {
  await tester.tap(await reveal(tester, key));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// Corre [body] e devolve os erros de layout em vez de parar no primeiro.
Future<List<String>> collectFlutterErrors(Future<void> Function() body) async {
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    errors.add(details.exceptionAsString().split('\n').first);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return errors;
}

/// Contraste WCAG entre duas cores opacas.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

String hexColor(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Imagem do que está mesmo pintado no ecrã, para medir cores verdadeiras.
class PaintedFrame {
  PaintedFrame._(this._bytes, this.width, this.height);

  final ByteData _bytes;
  final int width;
  final int height;

  /// Sem [region] apanha o ecrã todo, um píxel por dp. Com [region] apanha só
  /// essa zona, ampliada [zoom] vezes.
  static Future<PaintedFrame> capture(
    WidgetTester tester, {
    Rect? region,
    double zoom = 1,
  }) async {
    final view = tester.binding.renderViews.single;
    final layer = view.debugLayer! as OffsetLayer;
    late final PaintedFrame frame;
    await tester.binding.runAsync(() async {
      final image = await layer.toImage(
        region ?? view.paintBounds,
        pixelRatio: zoom / view.flutterView.devicePixelRatio,
      );
      final bytes = await image.toByteData();
      frame = PaintedFrame._(bytes!, image.width, image.height);
      image.dispose();
    });
    return frame;
  }

  Color? pixel(int x, int y) {
    if (x < 0 || y < 0 || x >= width || y >= height) return null;
    final offset = (y * width + x) * 4;
    return Color.fromARGB(
      _bytes.getUint8(offset + 3),
      _bytes.getUint8(offset),
      _bytes.getUint8(offset + 1),
      _bytes.getUint8(offset + 2),
    );
  }

  /// Cor mais frequente dentro de [rect], sem contar as parecidas com [skip].
  Color? dominantColor(Rect rect, {required Color skip}) {
    final counts = <int, int>{};
    for (var y = rect.top.floor(); y < rect.bottom.ceil(); y++) {
      for (var x = rect.left.floor(); x < rect.right.ceil(); x++) {
        final color = pixel(x, y);
        if (color == null || _near(color, skip)) continue;
        counts.update(color.toARGB32(), (n) => n + 1, ifAbsent: () => 1);
      }
    }
    if (counts.isEmpty) return null;
    final best = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return Color(best.key);
  }

  static bool _near(Color a, Color b) =>
      (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs() < 0.12;
}

/// Parte de [local] que se vê, depois dos recortes de todos os antepassados.
Rect visibleRect(RenderBox box, [Rect? local]) {
  var rect = MatrixUtils.transformRect(
    box.getTransformTo(null),
    local ?? Offset.zero & box.size,
  );
  RenderObject child = box;
  var parent = box.parent;
  while (parent != null) {
    final clip = parent.describeApproximatePaintClip(child);
    if (clip != null) {
      rect = rect.intersect(
        MatrixUtils.transformRect(parent.getTransformTo(null), clip),
      );
    }
    child = parent;
    parent = parent.parent;
  }
  return rect;
}

bool _isOnCurrentRoute(Element element) =>
    ModalRoute.of(element)?.isCurrent ?? true;

/// Avisos e botões flutuantes: o que fica por baixo deles não está à vista.
class _Covers {
  _Covers()
    : _elements = [
        for (final type in [SnackBar, FloatingActionButton])
          ...find.byType(type).evaluate(),
      ];

  final List<Element> _elements;

  bool hides(Element element, Rect rect) {
    for (final cover in _elements) {
      final box = cover.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      if (!visibleRect(box).overlaps(rect)) continue;
      var inside = identical(element, cover);
      element.visitAncestorElements((ancestor) {
        inside = inside || identical(ancestor, cover);
        return !inside;
      });
      if (!inside) return true;
    }
    return false;
  }
}

/// Comandos desativados ficam fora do contraste mínimo (WCAG 1.4.3 e 1.4.11).
bool _isDisabled(Element element) {
  var disabled = false;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Semantics && widget.properties.enabled == false) {
      disabled = true;
      return false;
    }
    return widget is! Scaffold && widget is! Dialog;
  });
  return disabled;
}

double _inheritedOpacity(RenderObject object) {
  var opacity = 1.0;
  RenderObject? node = object;
  while (node != null) {
    if (node is RenderOpacity) opacity *= node.opacity;
    if (node is RenderAnimatedOpacity) opacity *= node.opacity.value;
    node = node.parent;
  }
  return opacity;
}

/// Texto e ícones com pouco contraste no que está à vista.
///
/// Usa a cor declarada das letras e a cor de fundo pintada por trás delas.
/// Mínimos da WCAG 2.2 AA: 4,5:1 em texto normal, 3:1 em texto grande
/// (24 px, ou 18,66 px a negrito) e nos ícones.
Future<List<String>> contrastIssues(WidgetTester tester) async {
  final frame = await PaintedFrame.capture(tester);
  final covers = _Covers();
  final issues = <String>{};

  void check(Element element, RenderBox box, String label, TextStyle style) {
    if (label.trim().isEmpty || !box.hasSize) return;
    final color = style.color;
    if (color == null) return;
    final opacity = _inheritedOpacity(box) * color.a;
    if (opacity == 0) return;
    final rect = visibleRect(box).intersect(
      Rect.fromLTWH(0, 0, frame.width.toDouble(), frame.height.toDouble()),
    );
    if (rect.width < 4 || rect.height < 4) return;
    if (!_isOnCurrentRoute(element) || _isDisabled(element)) return;
    if (covers.hides(element, rect)) return;
    final opaque = color.withValues(alpha: 1);
    final background = frame.dominantColor(rect, skip: opaque) ?? opaque;
    final painted = Color.alphaBlend(
      opaque.withValues(alpha: opacity),
      background,
    );
    final ratio = contrastRatio(painted, background);
    final isIcon = style.fontFamily?.contains('MaterialIcons') ?? false;
    final size = style.fontSize ?? 14;
    final bold = (style.fontWeight ?? FontWeight.w400).value >= 700;
    final large = size >= 24 || (bold && size >= 18.66);
    final needed = isIcon || large ? 3.0 : 4.5;
    if (ratio < needed - 0.01) {
      issues.add(
        '${isIcon ? 'ícone' : '«$label»'} ${ratio.toStringAsFixed(2)}:1 '
        '(mínimo $needed) ${hexColor(painted)} sobre ${hexColor(background)}',
      );
    }
  }

  void visit(Element element) {
    final object = element is RenderObjectElement ? element.renderObject : null;
    if (object is RenderParagraph) {
      final root = object.text;
      final children = root is TextSpan ? root.children : null;
      TextStyle? style = root.style;
      if (root is TextSpan && root.text == null && children?.length == 1) {
        style = style?.merge(children!.single.style) ?? children!.single.style;
      }
      if (style != null) {
        check(element, object, root.toPlainText(), style);
      }
    } else if (object is RenderEditable) {
      final text = object.text;
      final style = text?.style;
      if (text != null && style != null) {
        check(element, object, text.toPlainText(), style);
      }
    }
    element.visitChildren(visit);
  }

  tester.binding.rootElement!.visitChildren(visit);
  return issues.toList();
}

/// Contornos que mostram onde está um comando (caixas, campos, botões com
/// contorno e chips): têm de se ver a 3:1 contra o fundo (WCAG 1.4.11).
///
/// Uma linha de 1 dp a meio de dois píxeis sai esbatida na imagem, por isso o
/// que falha à primeira é medido outra vez com a zona ampliada.
Future<List<String>> outlineIssues(WidgetTester tester) async {
  final frame = await PaintedFrame.capture(tester);
  final covers = _Covers();
  final screen = Rect.fromLTWH(
    0,
    0,
    frame.width.toDouble(),
    frame.height.toDouble(),
  );
  final suspects = <(Rect, String, double)>[];

  /// Melhor contraste na margem esquerda de [rect], do fundo para dentro.
  (double, Color, Color) bestEdge(
    PaintedFrame image,
    Rect rect,
    double depth, {
    Offset origin = Offset.zero,
    double zoom = 1,
  }) {
    final y = ((rect.center.dy - origin.dy) * zoom).round();
    final left = ((rect.left - origin.dx) * zoom).floor();
    final outside = image.pixel(left - (2 * zoom).round(), y);
    if (outside == null) return (21, Colors.black, Colors.white);
    var best = (1.0, outside, outside);
    for (var x = left; x <= left + depth * zoom; x++) {
      final candidate = image.pixel(x, y);
      if (candidate == null) continue;
      final ratio = contrastRatio(candidate, outside);
      if (ratio > best.$1) best = (ratio, candidate, outside);
    }
    return best;
  }

  void check(Element element, RenderBox box, String what, {double? depth}) {
    if (!box.hasSize || box.size.shortestSide < 12) return;
    final full = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    // Um comando cortado pela margem da lista mede-se noutra posição.
    final seen = visibleRect(box).intersect(screen);
    if ((seen.size - full.size as Offset).distance > 1) return;
    if (full.left < 3 || !_isOnCurrentRoute(element)) return;
    if (_isDisabled(element) || covers.hides(element, full)) return;
    final reach = depth ?? 5;
    if (bestEdge(frame, full, reach).$1 < 2.99) {
      suspects.add((full, what, reach));
    }
  }

  RenderBox? materialBox(Element element) {
    RenderBox? found;
    void find(Element e) {
      if (found != null) return;
      final box = e.renderObject;
      if (e.widget is Material && box is RenderBox) {
        found = box;
        return;
      }
      e.visitChildren(find);
    }

    element.visitChildren(find);
    return found;
  }

  RenderBox? fieldBox(Element element) {
    RenderBox? found;
    void find(Element e) {
      if (found != null) return;
      final box = e.renderObject;
      final widget = e.widget;
      // A margem do campo pinta-se por cima; os botões lá dentro, por baixo.
      if (widget is CustomPaint &&
          widget.foregroundPainter != null &&
          box is RenderBox &&
          e.findAncestorWidgetOfExactType<InputDecorator>() == element.widget) {
        found = box;
        return;
      }
      e.visitChildren(find);
    }

    element.visitChildren(find);
    return found;
  }

  void visit(Element element) {
    final widget = element.widget;
    if (widget is OutlinedButton || widget is RawChip) {
      final box = materialBox(element);
      final inactive = widget is OutlinedButton && !widget.enabled;
      if (box != null && !inactive) {
        check(element, box, widget is RawChip ? 'chip' : 'botão contornado');
      }
    } else if (widget is Checkbox || widget is Radio || widget is Switch) {
      final box = element.renderObject;
      if (box is RenderBox && box.hasSize) {
        check(
          element,
          box,
          '${widget.runtimeType}'.split('<').first,
          depth: box.size.width / 2,
        );
      }
    } else if (widget is InputDecorator) {
      final box = fieldBox(element);
      if (box != null) check(element, box, 'campo');
    }
    element.visitChildren(visit);
  }

  tester.binding.rootElement!.visitChildren(visit);

  final issues = <String>{};
  for (final (rect, what, depth) in suspects) {
    const zoom = 4.0;
    final region = rect.inflate(4).intersect(screen);
    final close = await PaintedFrame.capture(
      tester,
      region: region,
      zoom: zoom,
    );
    final (ratio, color, outside) = bestEdge(
      close,
      rect,
      depth,
      origin: region.topLeft,
      zoom: zoom,
    );
    if (ratio < 2.99) {
      issues.add(
        '$what ${ratio.toStringAsFixed(2)}:1 (mínimo 3.0) '
        '${hexColor(color)} sobre ${hexColor(outside)}',
      );
    }
  }
  return issues.toList();
}

/// Alvos de toque menores do que [minimum] ou sem nome para o leitor de ecrã.
///
/// Parte da árvore de semântica (o que responde ao toque) e mede a caixa
/// verdadeira de cada comando. A regra do Flutter mede só a parte à vista e
/// salta tudo o que encosta à margem de uma lista, incluindo as linhas que a
/// ocupam de lado a lado.
Future<List<String>> touchIssues(
  WidgetTester tester, {
  Size minimum = touchTarget,
}) async {
  final handle = tester.ensureSemantics();
  try {
    await tester.pump();
    final issues = <String>{};
    void visit(RenderObject object) {
      object.visitChildren(visit);
      final node = object.debugSemantics;
      if (node == null || !node.attached || node.isMergedIntoParent) return;
      final data = node.getSemanticsData();
      if (data.flagsCollection.isHidden || data.flagsCollection.isLink) return;
      if (!data.hasAction(SemanticsAction.tap) &&
          !data.hasAction(SemanticsAction.longPress)) {
        return;
      }
      final area = MatrixUtils.transformRect(
        object.getTransformTo(null),
        object.semanticBounds,
      );
      final name = [
        data.label,
        data.tooltip,
        data.value,
        data.hint,
      ].firstWhere((text) => text.trim().isNotEmpty, orElse: () => '');
      if (name.isEmpty) issues.add('comando sem nome em ${_place(area)}');
      if (area.height < minimum.height - 0.05 ||
          area.width < minimum.width - 0.05) {
        issues.add(
          'alvo «${name.replaceAll('\n', ' ')}» com '
          '${area.width.toStringAsFixed(1)}x${area.height.toStringAsFixed(1)}',
        );
      }
    }

    tester.binding.renderViews.forEach(visit);
    return issues.toList();
  } finally {
    handle.dispose();
  }
}

String _place(Rect rect) =>
    '${rect.left.round()},${rect.top.round()} '
    '${rect.width.round()}x${rect.height.round()}';

/// Corre [check] no princípio da lista e depois a cada meio ecrã até ao fim,
/// para apanhar também o que só aparece ao deslocar.
Future<List<String>> alongTheScroll(
  WidgetTester tester,
  Future<List<String>> Function() check,
) async {
  // Ligada durante todo o percurso: ao voltar a ligar-se a meio, a árvore de
  // semântica pode trazer recortes de uma posição anterior.
  final handle = tester.ensureSemantics();
  try {
    final issues = {...await check()};
    final scrollable = mainScrollable(tester);
    if (scrollable.evaluate().isEmpty) return issues.toList();
    final position = tester.state<ScrollableState>(scrollable).position;
    while (position.pixels < position.maxScrollExtent - 0.5) {
      position.jumpTo(
        math.min(
          position.pixels + position.viewportDimension / 2,
          position.maxScrollExtent,
        ),
      );
      await tester.pumpAndSettle();
      issues.addAll(await check());
    }
    position.jumpTo(0);
    await tester.pumpAndSettle();
    return issues.toList();
  } finally {
    handle.dispose();
  }
}

/// Texto que não se lê todo: acabado em reticências, esbatido, cortado pela
/// caixa onde está ou com uma palavra partida a meio por falta de largura.
Future<List<String>> cutTextIssues(WidgetTester tester) async {
  final issues = <String>{};
  void visit(Element element) {
    final object = element is RenderObjectElement ? element.renderObject : null;
    if (object is RenderParagraph && object.attached && object.hasSize) {
      final issue = _cutText(element, object);
      if (issue != null) issues.add(issue);
    }
    element.visitChildren(visit);
  }

  tester.binding.rootElement!.visitChildren(visit);
  return issues.toList();
}

String? _cutText(Element element, RenderParagraph paragraph) {
  final label = paragraph.text.toPlainText();
  if (label.trim().isEmpty || label.contains('\uFFFC')) return null;
  // Os ícones também são texto, de uma letra só e sem palavras.
  if (label.runes.length == 1 && label.runes.first >= 0xE000) return null;
  if (!_isOnCurrentRoute(element) || visibleRect(paragraph).isEmpty) {
    return null;
  }
  if (paragraph.didExceedMaxLines ||
      paragraph.textSize.height > paragraph.size.height + 1 ||
      paragraph.textSize.width > paragraph.size.width + 1) {
    return '«$label» não cabe';
  }
  // Recortes de quem está à volta, até à lista (essa pode deslocar-se).
  final rect = MatrixUtils.transformRect(
    paragraph.getTransformTo(null),
    Offset.zero & paragraph.size,
  );
  RenderObject child = paragraph;
  for (
    var parent = paragraph.parent;
    parent != null && parent is! RenderAbstractViewport;
    parent = parent.parent
  ) {
    final clip = parent.describeApproximatePaintClip(child);
    if (clip != null) {
      final shown = MatrixUtils.transformRect(
        parent.getTransformTo(null),
        clip,
      ).intersect(rect);
      if (shown.height < rect.height - 1 || shown.width < rect.width - 1) {
        return '«$label» sai cortado';
      }
    }
    child = parent;
  }
  final painter = TextPainter(
    text: paragraph.text,
    textAlign: paragraph.textAlign,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    maxLines: paragraph.maxLines,
    locale: paragraph.locale,
    strutStyle: paragraph.strutStyle,
  )..layout(maxWidth: paragraph.size.width);
  try {
    final letter = RegExp(r'[A-Za-zÀ-ÿ]');
    var start = 0;
    while (start < label.length) {
      final end = painter.getLineBoundary(TextPosition(offset: start)).end;
      if (end <= start || end >= label.length) break;
      if (letter.hasMatch(label[end - 1]) && letter.hasMatch(label[end])) {
        return '«$label» tem uma palavra partida';
      }
      start = end;
    }
  } finally {
    painter.dispose();
  }
  return null;
}

/// Uma paragem do foco ao percorrer o ecrã com a tecla Tab.
class FocusStop {
  const FocusStop({
    required this.name,
    required this.rect,
    required this.shown,
    required this.fillsView,
    required this.marked,
    required this.inRoute,
  });

  /// Chave do comando ou, se não tiver, o texto dele.
  final String name;
  final Rect rect;

  /// Parte do comando que está à vista, de 0 a 1.
  final double shown;

  /// O comando é mais alto do que a lista onde está e ocupa-a toda.
  final bool fillsView;

  /// Vê-se onde está o foco: contorno da app ou margem do próprio campo.
  final bool marked;

  /// O comando pertence ao ecrã ou diálogo de cima.
  final bool inRoute;

  @override
  String toString() => name;
}

/// Percorre o ecrã com a tecla Tab, como quem não usa rato, até voltar ao
/// comando onde começou.
Future<List<FocusStop>> focusWalk(
  WidgetTester tester, {
  int maxStops = 120,
}) async {
  final stops = <FocusStop>[];
  final seen = <FocusNode>{};
  for (var i = 0; i < maxStops; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final node = FocusManager.instance.primaryFocus;
    if (node == null || node is FocusScopeNode || !seen.add(node)) break;
    stops.add(_describeStop(tester, node));
  }
  return stops;
}

FocusStop _describeStop(WidgetTester tester, FocusNode node) {
  final element = node.context! as Element;
  final box = element.renderObject! as RenderBox;
  final whole = MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
  final shown = visibleRect(box);
  final area = whole.width * whole.height;
  final ring = focusRingTarget(tester);
  InputDecorator? field = element
      .findAncestorWidgetOfExactType<InputDecorator>();
  if (field == null) {
    void search(Element child) {
      if (field != null) return;
      final widget = child.widget;
      if (widget is InputDecorator) {
        field = widget;
      } else {
        child.visitChildren(search);
      }
    }

    element.visitChildren(search);
  }
  return FocusStop(
    name: _focusName(element),
    rect: whole,
    shown: area == 0 || shown.width <= 0 || shown.height <= 0
        ? 0
        : shown.width * shown.height / area,
    fillsView: switch (Scrollable.maybeOf(element)?.context
        .findRenderObject()) {
      final RenderBox list => shown.height >= visibleRect(list).height - 1,
      _ => false,
    },
    marked:
        (ring != null && ring.inflate(1).overlaps(shown)) ||
        (field?.isFocused ?? false),
    inRoute: _isOnCurrentRoute(element),
  );
}

/// Onde está desenhado o contorno do foco, se houver.
Rect? focusRingTarget(WidgetTester tester) {
  for (final element in find.byType(CustomPaint).evaluate()) {
    final painter = (element.widget as CustomPaint).painter;
    if (painter is FocusRingPainter) return painter.target.value?.rect;
  }
  return null;
}

String _focusName(Element element) {
  String? keyOf(Widget widget) {
    final key = widget.key;
    return key is ValueKey<String> ? key.value : null;
  }

  var name = keyOf(element.widget);
  final texts = <String>[];
  var steps = 0;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    name ??= keyOf(widget);
    if (widget is IconButton && widget.tooltip != null) {
      texts.add(widget.tooltip!);
    }
    return name == null && ++steps < 40;
  });
  void collect(Element child) {
    final widget = child.widget;
    if (widget is Text && (widget.data ?? '').isNotEmpty) {
      texts.add(widget.data!);
    } else if (widget is Tooltip && widget.message != null) {
      texts.add(widget.message!);
    }
    child.visitChildren(collect);
  }

  element.visitChildren(collect);
  final text = texts.take(2).join(' ');
  return [
    ?name,
    if (text.isNotEmpty) '«$text»',
    if (name == null && text.isEmpty) '${element.widget.runtimeType}',
  ].join(' ');
}

/// Problemas ao usar o ecrã só com o teclado: foco que não se vê, comando
/// tapado ou foco que foge para trás de um diálogo.
List<String> focusIssues(List<FocusStop> stops) => [
  if (stops.isEmpty) 'a tecla Tab não leva a lado nenhum',
  for (final stop in stops) ...[
    if (!stop.marked) '$stop: não se vê o foco',
    if (stop.shown < 0.99 && !stop.fillsView)
      '$stop: só se vê ${(stop.shown * 100).round()}%',
    if (!stop.inRoute) '$stop: está por trás do diálogo',
  ],
];

/// Texto que fica por baixo da barra do sistema, de um botão flutuante ou
/// fora do ecrã depois de deslocar a lista até ao fim.
Future<List<String>> scrollEndIssues(
  WidgetTester tester, {
  double systemBarHeight = 0,
}) async {
  final scrollable = mainScrollable(tester);
  if (scrollable.evaluate().isEmpty) return const [];
  final position = tester.state<ScrollableState>(scrollable).position;
  // O fim foge enquanto a lista constrói (e carrega) o que está mais abaixo.
  for (var i = 0; i < 40; i++) {
    final before = position.maxScrollExtent;
    position.jumpTo(before);
    await tester.pumpAndSettle();
    if (position.maxScrollExtent == before) break;
  }
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  final limit = screen.height - systemBarHeight;
  final box = scrollable.evaluate().single.renderObject! as RenderBox;
  final viewport = visibleRect(box);
  final fabs = [
    for (final e in find.byType(FloatingActionButton).evaluate())
      visibleRect(e.renderObject! as RenderBox),
  ];
  final issues = <String>[];
  void visit(Element element) {
    final object = element is RenderObjectElement ? element.renderObject : null;
    if (object is RenderParagraph && object.hasSize) {
      final label = object.text.toPlainText();
      final rect = MatrixUtils.transformRect(
        object.getTransformTo(null),
        Offset.zero & object.size,
      );
      if (label.trim().isNotEmpty &&
          rect.bottom > viewport.top &&
          rect.top < viewport.bottom) {
        if (rect.bottom > math.min(limit, viewport.bottom) + 0.5) {
          issues.add('«$label» acaba em ${rect.bottom.round()} de $limit');
        }
        for (final fab in fabs) {
          final overlap = fab.intersect(rect);
          if (overlap.width > 1 && overlap.height > 1) {
            issues.add('«$label» fica por baixo do botão flutuante');
          }
        }
      }
    }
    element.visitChildren(visit);
  }

  scrollable.evaluate().single.visitChildren(visit);
  return issues;
}

/// Imagem PNG do ecrã, para se ver o que a medição encontrou.
Future<Uint8List> capturePng(WidgetTester tester, {double scale = 1}) async {
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  late final Uint8List png;
  await tester.binding.runAsync(() async {
    final image = await layer.toImage(view.paintBounds, pixelRatio: scale);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    png = data!.buffer.asUint8List();
    image.dispose();
  });
  return png;
}
