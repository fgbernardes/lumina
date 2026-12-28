/// Servidor de faz de conta com memória, para os testes de ponta a ponta.
///
/// Guarda contas, espaços e tudo o que lá vive e cumpre as mesmas regras da
/// base de dados (migrações 0001 a 0041): quem vê, quem muda, quem confirma e
/// o que fica ligado a quê. O que uma pessoa faz no seu telemóvel aparece no
/// das outras, e o que a base de dados recusa também aqui é recusado, com o
/// mesmo código de erro. As regras em si são testadas em pgTAP.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lumina/app.dart';
import 'package:lumina/core/errors/friendly_error.dart';
import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/data/repositories/account_repository.dart';
import 'package:lumina/data/repositories/auth_repository.dart';
import 'package:lumina/data/repositories/avatars_repository.dart';
import 'package:lumina/domain/models/avatar_recipe.dart';
import 'package:lumina/domain/models/saved_avatar.dart';
import 'package:lumina/data/repositories/current_space_store.dart';
import 'package:lumina/data/repositories/expenses_repository.dart';
import 'package:lumina/data/repositories/floorplan_repository.dart';
import 'package:lumina/data/repositories/luma_repository.dart';
import 'package:lumina/data/repositories/my_spaces_repository.dart';
import 'package:lumina/data/repositories/points_repository.dart';
import 'package:lumina/data/repositories/privacy_repository.dart';
import 'package:lumina/data/repositories/shopping_repository.dart';
import 'package:lumina/data/repositories/space_invites_repository.dart';
import 'package:lumina/data/repositories/space_members_repository.dart';
import 'package:lumina/data/repositories/tasks_repository.dart';
import 'package:lumina/data/supabase_client.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/expense.dart';
import 'package:lumina/domain/models/floorplan.dart';
import 'package:lumina/domain/models/plant.dart';
import 'package:lumina/domain/models/zone_decoration.dart';
import 'package:lumina/data/repositories/zone_decoration_repository.dart';
import 'package:lumina/domain/models/luma.dart';
import 'package:lumina/domain/models/points_event.dart';
import 'package:lumina/domain/models/settlement.dart';
import 'package:lumina/domain/models/shopping_item.dart';
import 'package:lumina/domain/models/space.dart';
import 'package:lumina/domain/models/space_invite.dart';
import 'package:lumina/domain/models/space_member.dart';
import 'package:lumina/domain/models/task.dart';
import 'package:lumina/domain/models/task_supply.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'fakes.dart';

const _raised = 'P0001';
const _noPermission = '42501';
const _invalid = '22023';
const _checkFailed = '23514';
const _duplicate = '23505';

/// Recusa da base de dados, com o código que a app traduz.
Never _refuse(String message, [String code = _raised]) =>
    throw PostgrestException(message: message, code: code);

class Person {
  Person._(this.id, this.email, this.password, this.name);
  final String id;
  final String email;
  final String password;
  String name;

  /// Falso até tocar na ligação do email de confirmação.
  bool confirmed = true;
}

class _Space {
  _Space(this.id, this.name, this.kind);
  final String id;
  final SpaceKind kind;
  String name;
}

class _Member {
  _Member(
    this.spaceId,
    this.userId,
    this.role,
    this.relationship,
    this.addedBy,
  );
  final String spaceId;
  final String userId;
  SpaceRole role;
  String relationship;
  String? addedBy;
  bool inRanking = false;
  bool seesExpenses = true;
  bool seesOthersTasks = true;

  bool get isAdmin => role == SpaceRole.admin;
  bool get isOwner => relationship == 'owner';

  /// `admin_visibility`: um admin vê sempre tudo.
  void becomeAdmin() {
    role = SpaceRole.admin;
    seesExpenses = true;
    seesOthersTasks = true;
  }
}

class _Expense {
  _Expense(this.row, this.shares);
  Expense row;
  final Map<String, int> shares;
}

class _Item {
  _Item(this.row, {this.supplyId});
  ShoppingItem row;
  final String? supplyId;
}

class HouseServer {
  /// Hora do servidor e de todos os aparelhos. Cada escrita avança um segundo.
  DateTime now = DateTime(2026, 12, 28, 10);

  /// Sem rede: todos os pedidos falham.
  bool offline = false;

  /// As escritas ficam guardadas, mas a resposta perde-se pelo caminho.
  bool lostReply = false;

  /// Enquanto existir, as escritas ficam a meio.
  Completer<void>? hold;

  /// Escritas que chegaram ao servidor, por ordem, para contar as repetidas.
  final writes = <String>[];

  final _people = <Person>[];
  final _spaces = <_Space>[];

  /// Por ordem de entrada em cada espaço.
  final _members = <_Member>[];
  final _invites = <SpaceInvite>[];
  final _plans = <Floorplan>[];
  final _zones = <Zone>[];
  final _decorations = <String, ZoneDecoration>{};
  final _avatars = <SavedAvatar>[];
  final _tasks = <Task>[];
  final _supplies = <TaskSupply>[];
  final _items = <_Item>[];
  final _expenses = <_Expense>[];
  final _settlements = <Settlement>[];
  final _points = <PointsEvent>[];
  final _rules = <TaskRule>[];
  final _proposals = <LumaProposal>[];

  int _serial = 0;
  String _id(String prefix) => '$prefix${++_serial}';
  DateTime _stamp() => now = now.add(const Duration(seconds: 1));

  Future<T> _read<T>(T Function() query) async {
    _checkNetwork();
    return query();
  }

  Future<T> _write<T>(String name, T Function() change) async {
    writes.add(name);
    if (hold != null) await hold!.future;
    _checkNetwork();
    final saved = change();
    if (lostReply) throw TimeoutException('sem resposta');
    return saved;
  }

  void _checkNetwork() {
    if (offline) throw Exception('SocketException: Failed host lookup');
  }

  /// Conta já registada e confirmada.
  Person register(String name, {String? email, String password = 'segredo1'}) {
    final person = Person._(
      _id('pessoa'),
      email ?? '${name.toLowerCase()}@exemplo.pt',
      password,
      name,
    );
    _people.add(person);
    return person;
  }

  /// Casa já montada, para os fluxos que começam com ela a funcionar. Quem é
  /// dono é admin; as outras pessoas entram como membros.
  String openHouse(
    String name,
    Person owner, [
    List<Person> others = const [],
  ]) {
    final space = _Space(_id('espaco'), name, SpaceKind.house);
    _spaces.add(space);
    _members.add(_Member(space.id, owner.id, SpaceRole.admin, 'owner', null));
    for (final p in others) {
      _members.add(
        _Member(space.id, p.id, SpaceRole.member, 'resident', owner.id),
      );
    }
    return space.id;
  }

  /// Convite criado por [by], sem passar pela app. Devolve o código.
  String invite(String spaceId, Person by) {
    final token = _id('codigo');
    _invites.add(
      SpaceInvite(
        id: _id('convite'),
        spaceId: spaceId,
        token: token,
        role: SpaceRole.member,
        invitedBy: by.id,
        expiresAt: now.add(const Duration(days: 7)),
      ),
    );
    return token;
  }

  // O que os testes consultam sem passar pela app.

  List<SavedAvatar> get allAvatars => List.unmodifiable(_avatars);

  Person person(String name) => _people.firstWhere((p) => p.name == name);
  bool hasPerson(String email) => _people.any((p) => p.email == email);
  List<String> get spaceNames => [for (final s in _spaces) s.name];
  String spaceId(String name) => _spaces.firstWhere((s) => s.name == name).id;
  Task task(String title) => _tasks.lastWhere((t) => t.title == title);
  List<Task> get allTasks => List.unmodifiable(_tasks);
  Zone zone(String name) => _zones.firstWhere((z) => z.name == name);
  List<Zone> get allZones => List.unmodifiable(_zones);
  ZoneDecoration? decorationOf(String zone) => _decorations[this.zone(zone).id];

  /// `on delete cascade`: a decoração vai com a divisão.
  void _dropOrphanDecorations() =>
      _decorations.removeWhere((id, _) => !_zones.any((zone) => zone.id == id));
  TaskSupply supply(String name) => _supplies.lastWhere((s) => s.name == name);
  ShoppingItem item(String name) =>
      _items.lastWhere((i) => i.row.name == name).row;
  List<ShoppingItem> get allItems => [for (final i in _items) i.row];
  Expense expense(String title) =>
      _expenses.lastWhere((e) => e.row.title == title).row;
  Map<String, int> shares(String title) =>
      _expenses.lastWhere((e) => e.row.title == title).shares;
  List<Settlement> get allSettlements => List.unmodifiable(_settlements);
  List<SpaceInvite> get allInvites => List.unmodifiable(_invites);
  LumaProposal get lastProposal => _proposals.last;
  List<LumaProposal> get allProposals => List.unmodifiable(_proposals);
  TaskRule rule(String title) => _rules.lastWhere((r) => r.title == title);
  List<PointsEvent> pointsOf(Person person) => [
    for (final e in _points)
      if (e.userId == person.id) e,
  ];

  int balance(String spaceId, String userId) {
    var cents = 0;
    for (final e in _expenses) {
      if (e.row.spaceId != spaceId) continue;
      if (e.row.paidBy == userId) cents += e.row.amountCents;
      cents -= e.shares[userId] ?? 0;
    }
    for (final s in _settlements) {
      if (s.spaceId != spaceId) continue;
      if (s.fromUser == userId) cents += s.amountCents;
      if (s.toUser == userId) cents -= s.amountCents;
    }
    return cents;
  }

  /// Papel e relação de alguém num espaço, ou null se não for membro.
  (SpaceRole, String)? roleIn(String spaceId, Person person) {
    final m = _member(spaceId, person.id);
    return m == null ? null : (m.role, m.relationship);
  }

  _Member? _member(String spaceId, String userId) => _members
      .where((m) => m.spaceId == spaceId && m.userId == userId)
      .firstOrNull;

  bool _isMember(String spaceId, String userId) =>
      _member(spaceId, userId) != null;
  bool _isAdmin(String spaceId, String userId) =>
      _member(spaceId, userId)?.isAdmin ?? false;
  bool _seesExpenses(String spaceId, String userId) =>
      _member(spaceId, userId)?.seesExpenses ?? false;

  /// `tasks_select`: a própria, a que criou ou a permissão para ver as outras.
  bool _seesTask(Task t, String userId) {
    final m = _member(t.spaceId, userId);
    if (m == null) return false;
    return m.seesOthersTasks || t.assigneeId == userId || t.createdBy == userId;
  }

  /// `tasks_update` e `supplies_write`.
  bool _changesTask(Task t, String userId) =>
      _isAdmin(t.spaceId, userId) ||
      (_isMember(t.spaceId, userId) &&
          (t.assigneeId == userId || t.createdBy == userId));

  String? _nameOf(String userId) =>
      _people.where((p) => p.id == userId).firstOrNull?.name;

  void _replaceTask(Task task) =>
      _tasks[_tasks.indexWhere((t) => t.id == task.id)] = task;

  void _replaceSupply(TaskSupply s) =>
      _supplies[_supplies.indexWhere((x) => x.id == s.id)] = s;

  void _award(Task t, String userId, PointsReason reason, int points) =>
      _points.add(
        PointsEvent(
          id: _id('pontos'),
          spaceId: t.spaceId,
          userId: userId,
          reason: reason,
          points: points,
          createdAt: _stamp(),
          taskId: t.id,
        ),
      );

  /// Saída de um membro: `ensure_admin_left`, `cleanup_rules_on_leave`,
  /// `clear_zone_responsible` e `expire_invites_on_admin_leave`.
  void _removeMember(_Member m, {bool accountDeleted = false}) {
    final others = _members.where((x) => x.spaceId == m.spaceId && x != m);
    if (!accountDeleted) {
      if (m.isAdmin && !others.any((x) => x.isAdmin)) {
        _refuse('O espaço precisa de pelo menos um admin');
      }
      if (m.isOwner) {
        _refuse('Só o dono mexe na posse do espaço', _noPermission);
      }
    }
    _members.remove(m);
    for (final t in [..._tasks]) {
      if (t.spaceId == m.spaceId && t.assigneeId == m.userId && t.isOpen) {
        _replaceTask(t.copyWith(clearAssignee: true));
      }
    }
    for (var i = 0; i < _rules.length; i++) {
      final r = _rules[i];
      if (r.spaceId != m.spaceId) continue;
      final stops = r.fixedUserId == m.userId;
      _rules[i] = _ruleWith(
        r,
        active: r.active && !stops,
        fixedUserId: stops ? null : r.fixedUserId,
        members: [
          for (final x in r.members)
            if (x.userId != m.userId) x,
        ],
      );
    }
    for (var i = 0; i < _proposals.length; i++) {
      final p = _proposals[i];
      if (p.spaceId != m.spaceId || !p.isPending) continue;
      _proposals[i] = _proposalWith(
        p,
        items: [
          for (final x in p.items)
            if (x.assigneeId != m.userId) x,
        ],
      );
    }
    if (m.isAdmin) _expireInvites(m.spaceId);
  }

  void _expireInvites(String spaceId) =>
      _invites.removeWhere((i) => i.spaceId == spaceId && i.isPending);

  void _deleteSpace(String spaceId) {
    _spaces.removeWhere((s) => s.id == spaceId);
    _members.removeWhere((m) => m.spaceId == spaceId);
    _invites.removeWhere((i) => i.spaceId == spaceId);
    _plans.removeWhere((p) => p.spaceId == spaceId);
    _zones.removeWhere((z) => z.spaceId == spaceId);
    _dropOrphanDecorations();
    _tasks.removeWhere((t) => t.spaceId == spaceId);
    _supplies.removeWhere((s) => s.spaceId == spaceId);
    _items.removeWhere((i) => i.row.spaceId == spaceId);
    _expenses.removeWhere((e) => e.row.spaceId == spaceId);
    _settlements.removeWhere((s) => s.spaceId == spaceId);
    _points.removeWhere((p) => p.spaceId == spaceId);
    _rules.removeWhere((r) => r.spaceId == spaceId);
    _proposals.removeWhere((p) => p.spaceId == spaceId);
  }

  /// `delete_my_account` e `handle_user_deleted`: a posse passa para a
  /// primeira pessoa que quem sai convidou, ou para a mais antiga (R-25), e
  /// um espaço sem mais ninguém desaparece com a conta.
  void _deletePerson(String userId) {
    _avatars.removeWhere((a) => a.ownerId == userId);
    for (final m in _members.where((m) => m.userId == userId).toList()) {
      final others = _members
          .where((x) => x.spaceId == m.spaceId && x != m)
          .toList();
      if (m.isOwner && others.isEmpty) {
        _deleteSpace(m.spaceId);
        continue;
      }
      if (m.isOwner) {
        final heir =
            others.where((x) => x.addedBy == userId).firstOrNull ??
            others.first;
        heir
          ..becomeAdmin()
          ..relationship = 'owner';
      }
      _removeMember(m, accountDeleted: true);
    }
    // Os registos ficam para as outras pessoas, mas já sem autor.
    String? keep(String? id) => id == userId ? null : id;
    for (final m in _members) {
      m.addedBy = keep(m.addedBy);
    }
    for (final i in _items) {
      i.row = _itemWith(i.row, addedBy: keep(i.row.addedBy));
    }
    for (final e in _expenses) {
      e.row = Expense(
        id: e.row.id,
        spaceId: e.row.spaceId,
        title: e.row.title,
        amountCents: e.row.amountCents,
        currency: e.row.currency,
        paidBy: e.row.paidBy,
        split: e.row.split,
        spentAt: e.row.spentAt,
        createdBy: keep(e.row.createdBy),
        createdAt: e.row.createdAt,
        shoppingItemId: e.row.shoppingItemId,
        taskId: e.row.taskId,
      );
    }
    for (var i = 0; i < _tasks.length; i++) {
      final t = _tasks[i];
      _tasks[i] = Task(
        id: t.id,
        spaceId: t.spaceId,
        title: t.title,
        status: t.status,
        createdAt: t.createdAt,
        completedAt: t.completedAt,
        zoneId: t.zoneId,
        dueAt: t.dueAt,
        points: t.points,
        executedBy: keep(t.executedBy),
        verifiedAt: t.verifiedAt,
        createdBy: keep(t.createdBy),
        assigneeId: keep(t.assigneeId),
        conceivedBy: keep(t.conceivedBy),
        plannedBy: keep(t.plannedBy),
        ruleId: t.ruleId,
      );
    }
    _points.removeWhere((p) => p.userId == userId);
    _people.removeWhere((p) => p.id == userId);
  }
}

LumaProposal _proposalWith(
  LumaProposal p, {
  ProposalStatus? status,
  String? reviewedBy,
  DateTime? reviewedAt,
  List<LumaProposalItem>? items,
}) => LumaProposal(
  id: p.id,
  spaceId: p.spaceId,
  periodStart: p.periodStart,
  periodEnd: p.periodEnd,
  status: status ?? p.status,
  createdAt: p.createdAt,
  reviewedBy: reviewedBy ?? p.reviewedBy,
  reviewedAt: reviewedAt ?? p.reviewedAt,
  items: items ?? p.items,
);

TaskRule _ruleWith(
  TaskRule r, {
  required bool active,
  required String? fixedUserId,
  required List<TaskRuleMember> members,
  int? rotationIndex,
}) => TaskRule(
  id: r.id,
  spaceId: r.spaceId,
  title: r.title,
  points: r.points,
  recurrence: r.recurrence,
  weekday: r.weekday,
  mode: r.mode,
  fixedUserId: fixedUserId,
  rotationIndex: rotationIndex ?? r.rotationIndex,
  active: active,
  conceivedBy: r.conceivedBy,
  createdAt: r.createdAt,
  zoneId: r.zoneId,
  members: members,
);

/// O telemóvel (ou navegador) de uma pessoa: tem a sua sessão e o seu espaço
/// escolhido, que continuam lá quando a app volta a abrir.
class HouseDevice {
  HouseDevice(this.server, {Person? signedInAs}) {
    auth = HouseAuth(server, signedInAs);
  }

  final HouseServer server;
  late final HouseAuth auth;
  final store = MemoryCurrentSpaceStore();
  final _links = StreamController<Uri>.broadcast();
  int _launches = 0;

  /// Toque numa ligação de convite com a app aberta.
  void openLink(String link) => _links.add(Uri.parse(link));

  /// Abre a app de novo neste aparelho.
  Widget launch() => KeyedSubtree(
    key: ValueKey((this, _launches++)),
    child: scoped(
      const LuminaApp(),
      auth: auth,
      store: store,
      spaces: _SpacesTable(server, auth),
      members: _MembersTable(server, auth),
      invites: _InvitesTable(server, auth),
      floorplan: _FloorplanTables(server, auth),
      decorations: _DecorationTables(server, auth),
      avatars: _AvatarsTable(server, auth),
      tasks: _TasksTable(server, auth),
      shopping: _ShoppingTable(server, auth),
      expenses: _ExpenseTables(server, auth),
      points: _PointsTable(server, auth),
      luma: _LumaTables(server, auth),
      account: _ProfilesTable(server, auth),
      privacy: _Export(server, auth),
      rpc: _Dashboards(server, auth),
      clock: () => server.now,
      deepLinks: _links.stream,
    ),
  );
}

class HouseAuth extends AuthRepository {
  HouseAuth(this._server, [this._session]);
  final HouseServer _server;
  final _changes = StreamController<void>.broadcast();
  Person? _session;
  Person? _unconfirmed;

  /// Pedido de quem tem sessão, ou recusa se já não houver.
  String get me => userId ?? _refuse('Sessão necessária', '28000');

  @override
  bool get isSignedIn => _session != null;
  @override
  String? get userId => _session?.id;
  @override
  String? get userEmail => _session?.email;
  @override
  Stream<void> authChanges() => _changes.stream;

  void _open(Person? person) {
    _session = person;
    _changes.add(null);
  }

  /// Toque na ligação do email de confirmação: a app abre com sessão.
  void openConfirmationEmail() => _open(_unconfirmed!..confirmed = true);

  @override
  Future<void> signIn({required String email, required String password}) =>
      _server._write('signIn', () {
        final person = _server._people
            .where((p) => p.email == email.trim() && p.password == password)
            .firstOrNull;
        if (person == null) {
          throw const AuthError(AuthFailure.invalidCredentials);
        }
        if (!person.confirmed) {
          throw const AuthError(AuthFailure.emailNotConfirmed);
        }
        _open(person);
      });

  @override
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String displayName,
    String? from,
  }) => _server._write('signUp', () {
    if (_server.hasPerson(email.trim())) {
      throw const AuthError(AuthFailure.userExists);
    }
    _unconfirmed = _server.register(
      displayName.trim(),
      email: email.trim(),
      password: password,
    )..confirmed = false;
    return SignUpOutcome.confirmEmail;
  });

  @override
  Future<void> signOut() async => _open(null);

  @override
  Future<Set<SocialProvider>> enabledSocialProviders() async => const {};
  @override
  Future<void> signInWithProvider(
    SocialProvider provider, {
    String? from,
  }) async => throw const AuthError(AuthFailure.notConfigured);
  @override
  AuthFailure? takeCallbackFailure() => null;
  @override
  Future<void> resendConfirmation({
    required String email,
    String? from,
  }) async {}
  @override
  Future<void> resetPassword({required String email}) async {}
  @override
  Future<void> updatePassword({required String password}) async {}
}

abstract class _Table {
  _Table(this.server, this.auth);
  final HouseServer server;
  final HouseAuth auth;
  String get me => auth.me;

  /// Linha que a pessoa pode mudar; sem ela, o servidor não muda nada.
  T changeable<T>(T? row) => row ?? (throw const NoRowUpdatedException());
}

class _SpacesTable extends _Table implements MySpacesRepository {
  _SpacesTable(super.server, super.auth);

  String _validName(String raw) {
    final name = raw.trim();
    if (name.isEmpty || name.length > 80) {
      _refuse('O nome do espaço tem de ter entre 1 e 80 caracteres', _invalid);
    }
    return name;
  }

  _Space _owned(String spaceId) => changeable(
    (server._member(spaceId, me)?.isOwner ?? false)
        ? server._spaces.firstWhere((s) => s.id == spaceId)
        : null,
  );

  @override
  Future<List<SpaceSummary>> listMine() => server._read(
    () => sortSpaces([
      for (final m in server._members)
        if (m.userId == me)
          for (final s in server._spaces)
            if (s.id == m.spaceId)
              SpaceSummary(
                id: s.id,
                name: s.name,
                kind: s.kind,
                role: m.role,
                relationship: m.relationship,
              ),
    ]),
  );

  @override
  Future<String> create({required String name, required SpaceKind kind}) =>
      server._write('create_space', () {
        final space = _Space(server._id('espaco'), _validName(name), kind);
        server._spaces.add(space);
        server._members.add(
          _Member(space.id, me, SpaceRole.admin, 'owner', null),
        );
        return space.id;
      });

  @override
  Future<void> rename({required String spaceId, required String name}) => server
      ._write('rename_space', () => _owned(spaceId).name = _validName(name));

  @override
  Future<void> delete({required String spaceId}) => server._write(
    'delete_space',
    () => server._deleteSpace(_owned(spaceId).id),
  );
}

class _MembersTable extends _Table implements SpaceMembersRepository {
  _MembersTable(super.server, super.auth);

  _Member _managed(String spaceId, String userId) => changeable(
    server._isAdmin(spaceId, me) ? server._member(spaceId, userId) : null,
  );

  @override
  Future<List<SpaceMember>> listForSpace(String spaceId) => server._read(
    () => sortMembers([
      if (server._isMember(spaceId, me))
        for (final m in server._members)
          if (m.spaceId == spaceId)
            SpaceMember(
              userId: m.userId,
              role: m.role,
              displayName: server._nameOf(m.userId) ?? '',
              relationship: m.relationship,
              showInRanking: m.inRanking,
              canSeeExpenses: m.seesExpenses,
              canSeeOthersTasks: m.seesOthersTasks,
            ),
    ]),
  );

  @override
  Future<void> setVisibility(
    String spaceId,
    String userId, {
    bool? canSeeExpenses,
    bool? canSeeOthersTasks,
  }) => server._write('set_visibility', () {
    final m = _managed(spaceId, userId);
    if (m.isAdmin) return;
    m
      ..seesExpenses = canSeeExpenses ?? m.seesExpenses
      ..seesOthersTasks = canSeeOthersTasks ?? m.seesOthersTasks;
  });

  @override
  Future<void> setMyRanking(String spaceId, {required bool show}) =>
      server._write('set_my_ranking', () {
        final m = server._member(spaceId, me);
        if (m == null) _refuse('Não és membro deste espaço');
        m.inRanking = show;
      });

  @override
  Future<void> leaveSpace(String spaceId) => server._write(
    'leave_space',
    () => server._removeMember(changeable(server._member(spaceId, me))),
  );

  @override
  Future<void> setRole(String spaceId, String userId, SpaceRole role) =>
      server._write('set_role', () {
        final m = _managed(spaceId, userId);
        if (m.isOwner) {
          _refuse('Só o dono mexe na posse do espaço', _noPermission);
        }
        if (role == SpaceRole.admin) return m.becomeAdmin();
        if (m.isAdmin) server._expireInvites(spaceId);
        m.role = role;
      });

  @override
  Future<void> removeMember(String spaceId, String userId) => server._write(
    'remove_member',
    () => server._removeMember(_managed(spaceId, userId)),
  );

  @override
  Future<void> transferOwnership({
    required String spaceId,
    required String newOwnerUserId,
  }) => server._write('transfer_ownership', () {
    final from = server._member(spaceId, me);
    if (from == null || !from.isOwner) {
      _refuse('Só o dono passa a posse do espaço', _noPermission);
    }
    final to = server._member(spaceId, newOwnerUserId);
    if (to == null || to == from) {
      _refuse('O novo dono tem de ser membro do espaço', _invalid);
    }
    from.relationship = 'other';
    to
      ..becomeAdmin()
      ..relationship = 'owner';
  });
}

class _InvitesTable extends _Table implements SpaceInvitesRepository {
  _InvitesTable(super.server, super.auth);

  bool _isOpen(SpaceInvite i) => i.isPending && i.expiresAt.isAfter(server.now);

  @override
  Future<List<SpaceInvite>> listPending(String spaceId) => server._read(
    () => sortInvites([
      if (server._isAdmin(spaceId, me))
        for (final i in server._invites)
          if (i.spaceId == spaceId && _isOpen(i)) i,
    ]),
  );

  @override
  Future<SpaceInvite> create({
    required String spaceId,
    SpaceRole role = SpaceRole.member,
  }) => server._write('create_invite', () {
    if (!server._isAdmin(spaceId, me)) {
      _refuse('new row violates row-level security policy', _noPermission);
    }
    final invite = SpaceInvite(
      id: server._id('convite'),
      spaceId: spaceId,
      token: server._id('codigo'),
      role: role,
      invitedBy: me,
      expiresAt: server._stamp().add(const Duration(days: 7)),
    );
    server._invites.add(invite);
    return invite;
  });

  @override
  Future<void> revoke({required String spaceId, required String inviteId}) =>
      server._write('revoke_invite', () {
        final invite = changeable(
          server._isAdmin(spaceId, me)
              ? server._invites
                    .where((i) => i.id == inviteId && i.spaceId == spaceId)
                    .firstOrNull
              : null,
        );
        server._invites.remove(invite);
      });

  SpaceInvite? _usable(String token) => server._invites
      .where(
        (i) =>
            i.token == normalizeInviteToken(token) &&
            _isOpen(i) &&
            server._isAdmin(i.spaceId, i.invitedBy ?? ''),
      )
      .firstOrNull;

  /// `invite_space_name`: o nome do espaço, ou null se o convite não servir.
  @override
  Future<String?> spaceName(String token) => server._read(() {
    final invite = _usable(token);
    return invite == null
        ? null
        : server._spaces.firstWhere((s) => s.id == invite.spaceId).name;
  });

  /// `accept_invite`: só serve por usar, dentro do prazo e enquanto quem
  /// convidou for admin.
  @override
  Future<String> accept(String token) => server._write('accept_invite', () {
    final invite = _usable(token);
    if (invite == null) _refuse('Convite inválido ou expirado');
    if (server._isMember(invite.spaceId, me)) return invite.spaceId;
    final joined = _Member(
      invite.spaceId,
      me,
      invite.role,
      'resident',
      invite.invitedBy,
    );
    if (joined.isAdmin) joined.becomeAdmin();
    server._members.add(joined);
    server._invites[server._invites.indexOf(invite)] = SpaceInvite(
      id: invite.id,
      spaceId: invite.spaceId,
      token: invite.token,
      role: invite.role,
      invitedBy: invite.invitedBy,
      expiresAt: invite.expiresAt,
      acceptedAt: server._stamp(),
    );
    return invite.spaceId;
  });
}

class _FloorplanTables extends _Table implements FloorplanRepository {
  _FloorplanTables(super.server, super.auth);

  /// Divisões do modelo T2, como no seed da base de dados.
  static const _t2 = [
    ('zone.living_room', ZoneKind.livingRoom, 0, 0, 7, 5),
    ('zone.kitchen', ZoneKind.kitchen, 7, 0, 5, 5),
    ('zone.hallway', ZoneKind.hallway, 0, 5, 12, 2),
    ('zone.bedroom_1', ZoneKind.bedroom, 0, 7, 5, 5),
    ('zone.bedroom_2', ZoneKind.bedroom, 5, 7, 4, 5),
    ('zone.bathroom', ZoneKind.bathroom, 9, 7, 3, 3),
    ('zone.laundry', ZoneKind.laundry, 9, 10, 3, 2),
  ];

  void _onlyAdmin(String spaceId) {
    if (!server._isAdmin(spaceId, me)) _refuse('Só admins');
  }

  /// Uma planta por espaço: guardar outra vez fica com a mesma.
  Floorplan _plan(String spaceId, {String? templateId}) {
    final old = server._plans.where((p) => p.spaceId == spaceId).firstOrNull;
    final plan = Floorplan(
      id: old?.id ?? server._id('planta'),
      spaceId: spaceId,
      templateId: templateId,
    );
    server._plans
      ..remove(old)
      ..add(plan);
    return plan;
  }

  @override
  Future<Floorplan?> getForSpace(String spaceId) => server._read(
    () => server._isMember(spaceId, me)
        ? server._plans.where((p) => p.spaceId == spaceId).firstOrNull
        : null,
  );

  @override
  Future<List<Zone>> listZones(String spaceId) => server._read(
    () => sortZones([
      if (server._isMember(spaceId, me))
        for (final z in server._zones)
          if (z.spaceId == spaceId) z,
    ]),
  );

  @override
  Future<List<FloorplanTemplate>> listTemplates() =>
      server._read(() => [t2Template]);

  @override
  Future<String> applyTemplate(String spaceId, String templateId) =>
      server._write('apply_floorplan_template', () {
        _onlyAdmin(spaceId);
        final plan = _plan(spaceId, templateId: templateId);
        for (final z in server._zones.where((z) => z.spaceId == spaceId)) {
          _releaseTasks(z.id);
        }
        server._zones.removeWhere((z) => z.spaceId == spaceId);
        server._dropOrphanDecorations();
        for (final (order, (name, kind, x, y, w, h)) in _t2.indexed) {
          server._zones.add(
            Zone(
              id: server._id('zona'),
              floorplanId: plan.id,
              spaceId: spaceId,
              name: name,
              kind: kind,
              x: x,
              y: y,
              width: w,
              height: h,
              sortOrder: order + 1,
            ),
          );
        }
        return plan.id;
      });

  /// `on delete set null`: as tarefas de uma divisão apagada ficam sem ela.
  void _releaseTasks(String zoneId) {
    for (final t in [...server._tasks]) {
      if (t.zoneId == zoneId) server._replaceTask(t.copyWith(clearZone: true));
    }
  }

  @override
  Future<Floorplan> createEmpty(String spaceId) =>
      server._write('create_floorplan', () {
        _onlyAdmin(spaceId);
        return _plan(spaceId);
      });

  @override
  Future<Zone> createZone({
    required String floorplanId,
    required String spaceId,
    required String name,
    required ZoneKind kind,
    required int x,
    required int y,
    required int width,
    required int height,
    int sortOrder = 0,
  }) => server._write('create_zone', () {
    _onlyAdmin(spaceId);
    final zone = Zone(
      id: server._id('zona'),
      floorplanId: floorplanId,
      spaceId: spaceId,
      name: name.trim(),
      kind: kind,
      x: x,
      y: y,
      width: width,
      height: height,
      sortOrder: sortOrder,
    );
    server._zones.add(zone);
    return zone;
  });

  Zone _managed(String id) => changeable(
    server._zones
        .where((z) => z.id == id && server._isAdmin(z.spaceId, me))
        .firstOrNull,
  );

  @override
  Future<Zone> updateZone(Zone zone) => server._write('update_zone', () {
    server._zones[server._zones.indexOf(_managed(zone.id))] = zone;
    return zone;
  });

  @override
  Future<void> deleteZone(String id) => server._write('delete_zone', () {
    server._zones.remove(_managed(id));
    server._dropOrphanDecorations();
    _releaseTasks(id);
  });
}

class _DecorationTables extends _Table implements ZoneDecorationRepository {
  _DecorationTables(super.server, super.auth);

  @override
  Future<Map<String, ZoneDecoration>> listForSpace(String spaceId) =>
      server._read(
        () => {
          if (server._isMember(spaceId, me))
            for (final z in server._zones)
              if (z.spaceId == spaceId) z.id: ?server._decorations[z.id],
        },
      );

  @override
  Future<String> save(String zoneId, ZoneDecoration decoration) =>
      server._write('save_zone_decoration', () {
        final zone = server._zones.where((z) => z.id == zoneId).firstOrNull;
        if (zone == null || !server._isAdmin(zone.spaceId, me)) {
          throw const PostgrestException(message: 'sem acesso', code: '42501');
        }
        if (server._decorations[zoneId]?.version != decoration.version) {
          throw const PostgrestException(message: 'conflito', code: 'PT409');
        }
        final version = server._id('versao');
        server._decorations[zoneId] = ZoneDecoration(
          floorKey: decoration.floorKey,
          wallColorKey: decoration.wallColorKey,
          objects: decoration.objects,
          version: version,
        );
        return version;
      });

  @override
  Future<void> care(String objectId, PlantAction action) =>
      server._write('care_for_plant', () {
        final zone = server._zones
            .where(
              (z) =>
                  server._isMember(z.spaceId, me) &&
                  (server._decorations[z.id]?.plants ?? const []).any(
                    (o) => o.id == objectId,
                  ),
            )
            .firstOrNull;
        if (zone == null) {
          throw const PostgrestException(message: 'vazio', code: 'PGRST116');
        }
        server._decorations[zone.id] = careForPlant(
          server._decorations[zone.id]!,
          objectId,
          action,
        );
      });
}

/// Tabela `avatars` (0041): cada pessoa muda os seus, e vê também os de quem
/// partilha um espaço com ela.
class _AvatarsTable extends _Table implements AvatarsRepository {
  _AvatarsTable(super.server, super.auth);

  late final _rows = FakeAvatars(server._avatars, () => me);

  Future<T> _save<T>(Future<T> Function() change) async {
    await server._write('avatars', () {});
    return change();
  }

  @override
  Future<List<SavedAvatar>> listVisible() => server._read(
    () => [
      for (final a in server._avatars)
        if (a.ownerId == me ||
            server._members.any(
              (m) => m.userId == a.ownerId && server._isMember(m.spaceId, me),
            ))
          a,
    ],
  );

  @override
  Future<void> savePerson(PersonAvatarRecipe recipe) =>
      _save(() => _rows.savePerson(recipe));

  @override
  Future<String> addAnimal(String name, AnimalAvatarRecipe recipe) =>
      _save(() => _rows.addAnimal(name, recipe));

  @override
  Future<void> saveAnimal(String id, AnimalAvatarRecipe recipe) =>
      _save(() => _rows.saveAnimal(id, recipe));

  @override
  Future<void> renameAnimal(String id, String name) =>
      _save(() => _rows.renameAnimal(id, name));

  @override
  Future<void> deleteAnimal(String id) => _save(() => _rows.deleteAnimal(id));
}

class _TasksTable extends _Table implements TasksRepository {
  _TasksTable(super.server, super.auth);

  Task _visible(String id) => changeable(
    server._tasks
        .where((t) => t.id == id && server._seesTask(t, me))
        .firstOrNull,
  );

  /// Tarefa que a pessoa pode mudar (`tasks_update` e `guard_task_update`).
  Task _changeable(String id) {
    final task = _visible(id);
    if (!server._changesTask(task, me)) throw const NoRowUpdatedException();
    if (task.isVerified && !server._isAdmin(task.spaceId, me)) {
      _refuse('Só o admin altera uma tarefa confirmada', _noPermission);
    }
    return task;
  }

  @override
  Future<List<Task>> listForSpace(String spaceId, {int historyLimit = 200}) =>
      server._read(
        () => recentTasks([
          for (final t in server._tasks)
            if (t.spaceId == spaceId && server._seesTask(t, me)) t,
        ], historyLimit),
      );

  /// `guard_task_insert`: quem não é admin cria tarefas por fazer, sem
  /// responsável e a valer 0 pontos.
  @override
  Future<Task> create({
    required String spaceId,
    required String title,
    String? zoneId,
    DateTime? dueAt,
    String? assigneeId,
    int? points,
  }) => server._write('create_task', () {
    if (!server._isMember(spaceId, me)) {
      _refuse('new row violates row-level security policy', _noPermission);
    }
    final admin = server._isAdmin(spaceId, me);
    if (!admin && (assigneeId != null || (points ?? 0) != 0)) {
      _refuse('Só admins escolhem os pontos e o responsável', _noPermission);
    }
    if (assigneeId != null && !server._isMember(spaceId, assigneeId)) {
      _refuse('Responsável/executor tem de ser membro do espaço');
    }
    if (!isTaskTitleValid(title)) _refuse('tasks_title_check', _checkFailed);
    final task = Task(
      id: server._id('tarefa'),
      spaceId: spaceId,
      title: title.trim(),
      status: TaskStatus.todo,
      createdAt: server._stamp(),
      zoneId: zoneId,
      dueAt: dueAt,
      points: admin ? points ?? 10 : 0,
      createdBy: me,
      conceivedBy: me,
      assigneeId: assigneeId,
    );
    server._tasks.add(task);
    return task;
  });

  @override
  Future<void> updateDetails(
    String taskId, {
    String? zoneId,
    DateTime? dueAt,
    String? assigneeId,
    int? points,
    bool updateZone = true,
    bool updateDue = true,
    bool updateAssignee = false,
    bool updatePoints = false,
  }) => server._write('update_task', () {
    final task = _changeable(taskId);
    if (!server._isAdmin(task.spaceId, me)) {
      if (updateAssignee || updatePoints) {
        _refuse('Só admins alteram a atribuição e os pontos de uma tarefa');
      }
      final late = task.dueAt?.isBefore(server.now) ?? false;
      if (updateDue && dueAt != task.dueAt && late) {
        _refuse('Só o admin muda um prazo que já passou', _noPermission);
      }
    }
    server._replaceTask(
      task.copyWith(
        zoneId: updateZone ? zoneId : null,
        clearZone: updateZone && zoneId == null,
        dueAt: updateDue ? dueAt : null,
        clearDue: updateDue && dueAt == null,
        assigneeId: updateAssignee ? assigneeId : null,
        clearAssignee: updateAssignee && assigneeId == null,
        points: updatePoints ? points : null,
      ),
    );
  });

  @override
  Future<void> startTask(String taskId) => server._write(
    'start_task',
    () => server._replaceTask(
      _changeable(taskId).copyWith(status: TaskStatus.inProgress),
    ),
  );

  /// W3-A: com responsável, só ele ou um admin concluem a tarefa.
  @override
  Future<void> markDone(String taskId) => server._write('complete_task', () {
    final task = _changeable(taskId);
    if (task.assigneeId != null &&
        task.assigneeId != me &&
        !server._isAdmin(task.spaceId, me)) {
      _refuse('Só o responsável conclui esta tarefa', _noPermission);
    }
    server._replaceTask(
      task.copyWith(
        status: TaskStatus.done,
        executedBy: me,
        completedAt: server._stamp(),
      ),
    );
  });

  /// `reset_verification`: reabrir uma tarefa confirmada estorna os pontos.
  void _leaveDone(Task task, TaskStatus status) {
    if (task.isVerified) {
      var net = 0;
      for (final e in server._points) {
        if (e.taskId == task.id && e.reason != PointsReason.manualAdjust) {
          net += e.points;
        }
      }
      if (net != 0 && task.executedBy != null) {
        server._award(task, task.executedBy!, PointsReason.taskReopened, -net);
      }
    }
    server._replaceTask(
      task.copyWith(
        status: status,
        clearExecuted: true,
        clearCompleted: true,
        clearVerified: true,
      ),
    );
  }

  @override
  Future<void> reopen(String taskId) => server._write(
    'reopen_task',
    () => _leaveDone(_changeable(taskId), TaskStatus.todo),
  );

  @override
  Future<void> cancelTask(String taskId) => server._write(
    'cancel_task',
    () => _leaveDone(_changeable(taskId), TaskStatus.cancelled),
  );

  @override
  Future<void> deleteTask(String taskId) => server._write('delete_task', () {
    final task = _visible(taskId);
    final mine = task.createdBy == me && !task.isVerified;
    if (!mine && !server._isAdmin(task.spaceId, me)) {
      throw const NoRowUpdatedException();
    }
    server._tasks.remove(task);
    server._supplies.removeWhere((s) => s.taskId == taskId);
  });

  /// `verify_task`: outra pessoa confirma, e quem fez recebe os pontos, com
  /// mais 20% se acabou dentro do prazo (B1).
  @override
  Future<void> verifyTask(String taskId) => server._write('verify_task', () {
    final task = server._tasks.where((t) => t.id == taskId).firstOrNull;
    if (task == null || !server._isMember(task.spaceId, me)) {
      _refuse('Tarefa inválida');
    }
    if (!server._seesTask(task, me)) {
      _refuse('Não podes confirmar uma tarefa que não vês', _noPermission);
    }
    if (task.status != TaskStatus.done) {
      _refuse('A tarefa ainda não está concluída');
    }
    if (task.isVerified) _refuse('Já confirmada');
    final doer = task.executedBy;
    if (doer == null) _refuse('A tarefa concluída não tem executor', _invalid);
    if (doer == me) _refuse('Não podes confirmar a tua própria tarefa');
    server._replaceTask(task.copyWith(verifiedAt: server._stamp()));
    server._award(task, doer, PointsReason.taskDone, task.points);
    final due = task.dueAt;
    if (due != null && !task.completedAt!.isAfter(due)) {
      final bonus = (task.points * 0.2).ceil();
      server._award(task, doer, PointsReason.onTimeBonus, bonus);
    }
  });

  @override
  Future<void> setMyRanking(String spaceId, {required bool show}) =>
      _MembersTable(server, auth).setMyRanking(spaceId, show: show);

  @override
  Future<List<TaskSupply>> listSupplies(String taskId) => server._read(
    () => [
      for (final s in server._supplies)
        if (s.taskId == taskId &&
            server._tasks.any((t) => t.id == taskId && server._seesTask(t, me)))
          s,
    ],
  );

  @override
  Future<TaskSupply> addSupply({
    required String taskId,
    required String spaceId,
    required String name,
    bool isMissing = true,
  }) => server._write('add_supply', () {
    final task = server._tasks.firstWhere((t) => t.id == taskId);
    final locked = task.isVerified && !server._isAdmin(task.spaceId, me);
    if (!server._changesTask(task, me) || locked) {
      _refuse('new row violates row-level security policy', _noPermission);
    }
    final supply = TaskSupply(
      id: server._id('material'),
      taskId: taskId,
      spaceId: spaceId,
      name: name.trim(),
      isMissing: isMissing,
      createdAt: server._stamp(),
    );
    server._supplies.add(supply);
    if (isMissing) _wantInShopping(supply);
    return supply;
  });

  /// `sync_supply_to_shopping`: o que falta entra nas compras, ou volta a
  /// ficar por comprar se já lá estava.
  void _wantInShopping(TaskSupply supply) {
    final old = server._items.where((i) => i.supplyId == supply.id).firstOrNull;
    if (old != null) {
      old.row = old.row.copyWith(
        status: ShoppingStatus.needed,
        clearBought: true,
      );
      return;
    }
    server._items.add(
      _Item(
        ShoppingItem(
          id: server._id('compra'),
          spaceId: supply.spaceId,
          name: supply.name,
          status: ShoppingStatus.needed,
          createdAt: server._stamp(),
          sourceTaskId: supply.taskId,
          addedBy: me,
        ),
        supplyId: supply.id,
      ),
    );
  }

  @override
  Future<void> setSupplyMissing(String supplyId, {required bool isMissing}) =>
      server._write('set_supply', () {
        final supply = changeable(
          server._supplies.where((s) => s.id == supplyId).firstOrNull,
        );
        _changeable(supply.taskId);
        server._replaceSupply(supply.copyWith(isMissing: isMissing));
        if (isMissing) return _wantInShopping(supply);
        for (final i in server._items) {
          if (i.supplyId == supplyId && i.row.status == ShoppingStatus.needed) {
            i.row = i.row.copyWith(status: ShoppingStatus.cancelled);
          }
        }
      });
}

/// O que o `copyWith` dos fakes não muda: quem adicionou e a tarefa de origem.
ShoppingItem _itemWith(
  ShoppingItem i, {
  required String? addedBy,
  String? taskTitle,
}) => ShoppingItem(
  id: i.id,
  spaceId: i.spaceId,
  name: i.name,
  status: i.status,
  createdAt: i.createdAt,
  quantity: i.quantity,
  unit: i.unit,
  sourceTaskId: i.sourceTaskId,
  sourceTaskTitle: taskTitle,
  boughtAt: i.boughtAt,
  addedBy: addedBy,
);

class _ShoppingTable extends _Table implements ShoppingRepository {
  _ShoppingTable(super.server, super.auth);

  _Item _item(String id) => changeable(
    server._items
        .where((i) => i.row.id == id && server._isMember(i.row.spaceId, me))
        .firstOrNull,
  );

  bool _manages(_Item i) =>
      i.row.addedBy == me || server._isAdmin(i.row.spaceId, me);

  /// `shopping_bought_sync`: comprado ou cancelado, o material deixa de faltar.
  void _supplyArrived(_Item i) {
    for (final s in [...server._supplies]) {
      if (s.id == i.supplyId && s.isMissing) {
        server._replaceSupply(s.copyWith(isMissing: false));
      }
    }
  }

  @override
  Future<List<ShoppingItem>> listForSpace(
    String spaceId, {
    int historyLimit = 200,
  }) => server._read(
    () => recentShopping([
      if (server._isMember(spaceId, me))
        for (final i in server._items)
          if (i.row.spaceId == spaceId)
            _itemWith(
              i.row,
              addedBy: i.row.addedBy,
              // A tarefa só se lê se a pessoa a puder ver.
              taskTitle: server._tasks
                  .where(
                    (t) =>
                        t.id == i.row.sourceTaskId && server._seesTask(t, me),
                  )
                  .firstOrNull
                  ?.title,
            ),
    ], historyLimit),
  );

  @override
  Future<ShoppingItem> create({
    required String spaceId,
    required String name,
    num quantity = 1,
    String? unit,
  }) => server._write('create_item', () {
    if (!server._isMember(spaceId, me)) {
      _refuse('new row violates row-level security policy', _noPermission);
    }
    if (!isShoppingNameValid(name)) {
      _refuse('shopping_items_name_check', _checkFailed);
    }
    final item = ShoppingItem(
      id: server._id('compra'),
      spaceId: spaceId,
      name: name.trim(),
      status: ShoppingStatus.needed,
      createdAt: server._stamp(),
      quantity: quantity,
      unit: unit,
      addedBy: me,
    );
    server._items.add(_Item(item));
    return item;
  });

  @override
  Future<void> markBought(String itemId) => server._write('buy_item', () {
    final item = _item(itemId);
    item.row = item.row.copyWith(
      status: ShoppingStatus.bought,
      boughtAt: server._stamp(),
    );
    _supplyArrived(item);
  });

  /// `guard_shopping` (J6, R-10): editar e cancelar só quem adicionou ou um
  /// admin.
  _Item _managed(String itemId) {
    final item = _item(itemId);
    if (!_manages(item)) {
      _refuse(
        'Só um admin ou quem adicionou o item pode editá-lo ou cancelá-lo',
        _noPermission,
      );
    }
    return item;
  }

  @override
  Future<void> updateQuantity(String itemId, {required num quantity}) =>
      server._write('edit_item', () {
        final item = _managed(itemId);
        item.row = item.row.copyWith(quantity: quantity);
      });

  @override
  Future<void> cancelItem(String itemId) => server._write('cancel_item', () {
    final item = _managed(itemId);
    item.row = item.row.copyWith(status: ShoppingStatus.cancelled);
    _supplyArrived(item);
  });

  @override
  Future<void> deleteItem(String itemId) => server._write('delete_item', () {
    final item = _item(itemId);
    if (!_manages(item)) throw const NoRowUpdatedException();
    server._items.remove(item);
    if (item.row.status == ShoppingStatus.needed) _supplyArrived(item);
  });
}

class _ExpenseTables extends _Table implements ExpenseStore {
  _ExpenseTables(super.server, super.auth);

  @override
  Future<List<Expense>> listForSpace(String spaceId, {int limit = 200}) =>
      server._read(
        () => sortExpenses([
          if (server._isMember(spaceId, me))
            for (final e in server._expenses)
              if (e.row.spaceId == spaceId &&
                  (server._seesExpenses(spaceId, me) ||
                      e.row.paidBy == me ||
                      e.shares.containsKey(me)))
                e.row,
        ]).take(limit).toList(),
      );

  void _validAmount(int cents) {
    if (cents < 1 || cents > maxExpenseAmountCents) {
      _refuse('expenses_amount_max', _checkFailed);
    }
  }

  /// `create_expense`: maiores restos, para as partes somarem sempre o total.
  @override
  Future<String> createExpense({
    required String spaceId,
    required String title,
    required int amountCents,
    required String paidBy,
    required SplitMethod split,
    required List<ExpenseParticipant> participants,
    DateTime? spentAt,
    String? shoppingItemId,
    String? taskId,
  }) => server._write('create_expense', () {
    if (!server._isMember(spaceId, me)) _refuse('Não és membro deste espaço');
    if (participants.isEmpty) _refuse('A despesa precisa de participantes');
    if (!server._isMember(spaceId, paidBy) ||
        participants.any((p) => !server._isMember(spaceId, p.userId))) {
      _refuse('Todos os envolvidos têm de ser membros');
    }
    _validAmount(amountCents);
    final shares = <String, int>{};
    if (split == SplitMethod.exact) {
      for (final p in participants) {
        shares[p.userId] =
            p.amountCents ??
            _refuse('No rateio exato cada participante leva um valor');
      }
    } else {
      // Pesos em centésimos, para as contas serem todas exatas.
      final weights = {
        for (final p in participants)
          p.userId: split == SplitMethod.shares
              ? ((p.weight ?? 1) * 100).round()
              : 100,
      };
      if (weights.values.any((w) => w <= 0)) {
        _refuse('Os pesos têm de ser maiores do que zero', _invalid);
      }
      final total = weights.values.fold(0, (a, b) => a + b);
      final rest = <String, int>{};
      weights.forEach((uid, weight) {
        shares[uid] = amountCents * weight ~/ total;
        rest[uid] = amountCents * weight % total;
      });
      final order = weights.keys.toList()
        ..sort((a, b) {
          final byRest = rest[b]!.compareTo(rest[a]!);
          if (byRest != 0) return byRest;
          if ((a == paidBy) != (b == paidBy)) return a == paidBy ? -1 : 1;
          return a.compareTo(b);
        });
      final given = shares.values.fold(0, (a, b) => a + b);
      for (final uid in order.take(amountCents - given)) {
        shares[uid] = shares[uid]! + 1;
      }
    }
    if (shares.values.fold(0, (a, b) => a + b) != amountCents) {
      _refuse('As partes não somam o total');
    }
    final created = server._stamp();
    final expense = Expense(
      id: server._id('despesa'),
      spaceId: spaceId,
      title: title.trim(),
      amountCents: amountCents,
      currency: 'EUR',
      paidBy: paidBy,
      split: split,
      spentAt: spentAt ?? created,
      createdBy: me,
      createdAt: created,
      shoppingItemId: shoppingItemId,
      taskId: taskId,
    );
    server._expenses.add(_Expense(expense, shares));
    return expense.id;
  });

  @override
  Future<int> myBalance(String spaceId) =>
      server._read(() => server.balance(spaceId, me));

  @override
  Future<List<Settlement>> listSettlements(String spaceId, {int limit = 200}) =>
      server._read(
        () => sortSettlements([
          if (server._isMember(spaceId, me))
            for (final s in server._settlements)
              if (s.spaceId == spaceId &&
                  (server._seesExpenses(spaceId, me) ||
                      s.fromUser == me ||
                      s.toUser == me))
                s,
        ]).take(limit).toList(),
      );

  /// `settlement_people`: quem já saiu mas tem contas comigo.
  @override
  Future<List<SettlementPerson>> listSettlementPeople(String spaceId) =>
      server._read(() {
        final ids = <String>{};
        for (final e in server._expenses) {
          if (e.row.spaceId != spaceId) continue;
          final involved = {e.row.paidBy, ...e.shares.keys};
          if (involved.contains(me)) ids.addAll(involved);
        }
        for (final s in server._settlements) {
          if (s.spaceId != spaceId) continue;
          if (s.fromUser == me || s.toUser == me) {
            ids.addAll({s.fromUser, s.toUser});
          }
        }
        return [
          for (final id in ids)
            if (id != me && !server._isMember(spaceId, id))
              SettlementPerson(id: id, displayName: server._nameOf(id)),
        ];
      });

  /// `settlements_insert`: regista quem recebeu, ou um admin por outros.
  @override
  Future<Settlement> createSettlement({
    required String spaceId,
    required String fromUser,
    required String toUser,
    required int amountCents,
  }) => server._write('create_settlement', () {
    final known = {
      for (final m in server._members)
        if (m.spaceId == spaceId) m.userId,
      for (final e in server._expenses)
        if (e.row.spaceId == spaceId) ...[e.row.paidBy, ...e.shares.keys],
    };
    if (!server._isMember(spaceId, me) ||
        !(toUser == me || server._isAdmin(spaceId, me)) ||
        !known.containsAll({fromUser, toUser})) {
      _refuse('new row violates row-level security policy', _noPermission);
    }
    if (fromUser == toUser) _refuse('settlements_check', _checkFailed);
    _validAmount(amountCents);
    final settlement = Settlement(
      id: server._id('acerto'),
      spaceId: spaceId,
      fromUser: fromUser,
      toUser: toUser,
      amountCents: amountCents,
      settledAt: server._stamp(),
      createdBy: me,
    );
    server._settlements.add(settlement);
    return settlement;
  });

  /// W2-A: apaga um admin, ou quem criou e pagou.
  @override
  Future<void> deleteExpense(String expenseId) =>
      server._write('delete_expense', () {
        final expense = changeable(
          server._expenses.where((e) => e.row.id == expenseId).firstOrNull,
        );
        final allowed = canDeleteExpense(
          expense: expense.row,
          userId: me,
          isAdmin: server._isAdmin(expense.row.spaceId, me),
        );
        if (!allowed) throw const NoRowUpdatedException();
        server._expenses.remove(expense);
      });

  /// W2-A: um acerto só o apaga um admin.
  @override
  Future<void> deleteSettlement(String settlementId) =>
      server._write('delete_settlement', () {
        final settlement = changeable(
          server._settlements
              .where(
                (s) => s.id == settlementId && server._isAdmin(s.spaceId, me),
              )
              .firstOrNull,
        );
        server._settlements.remove(settlement);
      });
}

class _PointsTable extends _Table implements PointsRepository {
  _PointsTable(super.server, super.auth);

  @override
  Future<List<PointsEvent>> listMine(
    String spaceId, {
    int limit = PointsRepository.defaultListLimit,
  }) => server._read(() {
    final mine = [
      for (final e in server._points)
        if (e.spaceId == spaceId && e.userId == me) e,
    ];
    return mine.reversed.take(limit).toList();
  });

  @override
  Future<void> adjust({
    required String spaceId,
    required String userId,
    required int points,
    required String note,
  }) => server._write('adjust_points', () {
    if (!server._isAdmin(spaceId, me)) _refuse('Só admins');
    if (!server._isMember(spaceId, userId)) {
      _refuse('Só se ajustam pontos de membros do espaço', _noPermission);
    }
    if (points == 0 || points.abs() > 10000 || note.trim().isEmpty) {
      _refuse('O ajuste tem de estar entre -10000 e 10000', _invalid);
    }
    server._points.add(
      PointsEvent(
        id: server._id('pontos'),
        spaceId: spaceId,
        userId: userId,
        reason: PointsReason.manualAdjust,
        points: points,
        createdAt: server._stamp(),
        note: note.trim(),
      ),
    );
  });
}

class _LumaTables extends _Table implements LumaStore {
  _LumaTables(super.server, super.auth);

  void _onlyAdmin(String spaceId) {
    if (!server._isAdmin(spaceId, me)) _refuse('Só admins');
  }

  @override
  Future<List<LumaProposal>> listProposals(String spaceId) => server._read(
    () => sortProposals([
      if (server._isAdmin(spaceId, me))
        for (final p in server._proposals)
          if (p.spaceId == spaceId) p,
    ]),
  );

  /// `luma_propose`: de 1 a 31 dias, uma pendente de cada vez e sem repetir
  /// dias já aprovados.
  @override
  Future<String> propose({
    required String spaceId,
    required DateTime start,
    required DateTime end,
  }) => server._write('luma_propose', () {
    _onlyAdmin(spaceId);
    if (!isProposalPeriodValid(start, end)) {
      _refuse('O período de uma proposta vai de 1 a 31 dias', _invalid);
    }
    final others = server._proposals.where((p) => p.spaceId == spaceId);
    if (others.any((p) => p.isPending)) {
      _refuse('Já há uma proposta pendente neste espaço', _duplicate);
    }
    if (others.any(
      (p) =>
          p.status == ProposalStatus.approved &&
          !p.periodStart.isAfter(end) &&
          !p.periodEnd.isBefore(start),
    )) {
      _refuse('O período sobrepõe-se a uma proposta já aprovada', _duplicate);
    }
    final id = server._id('proposta');
    final items = <LumaProposalItem>[];
    for (final rule in server._rules) {
      if (rule.spaceId != spaceId || !rule.active) continue;
      final turns = rule.membersInOrder;
      var turn = rule.rotationIndex;
      for (
        var day = start;
        !day.isAfter(end);
        day = DateTime(day.year, day.month, day.day + 1)
      ) {
        final due = switch (rule.recurrence) {
          Recurrence.daily => true,
          Recurrence.weekly => day.weekday == (rule.weekday ?? 1),
          Recurrence.monthly => day.day == 1,
        };
        final rotates = rule.mode == AssignmentMode.rotation;
        if (!due || (rotates && turns.isEmpty)) continue;
        items.add(
          LumaProposalItem(
            id: server._id('sugestao'),
            proposalId: id,
            ruleId: rule.id,
            ruleTitle: rule.title,
            assigneeId: rotates
                ? turns[turn++ % turns.length].userId
                : rule.fixedUserId,
            dueAt: DateTime(day.year, day.month, day.day, 20),
            reason: rotates ? 'rotação' : 'fixa',
          ),
        );
      }
    }
    server._proposals.add(
      LumaProposal(
        id: id,
        spaceId: spaceId,
        periodStart: start,
        periodEnd: end,
        status: ProposalStatus.pending,
        createdAt: server._stamp(),
        items: sortProposalItems(items),
      ),
    );
    return id;
  });

  LumaProposal _pending(String id) {
    final proposal = server._proposals.where((p) => p.id == id).firstOrNull;
    if (proposal == null) _refuse('Proposta inválida ou sem permissão');
    _onlyAdmin(proposal.spaceId);
    if (!proposal.isPending) _refuse('Proposta já revista');
    return proposal;
  }

  void _review(LumaProposal p, ProposalStatus status) =>
      server._proposals[server._proposals.indexOf(p)] = _proposalWith(
        p,
        status: status,
        reviewedBy: me,
        reviewedAt: server._stamp(),
      );

  /// `luma_reassign_item`: só numa proposta por rever e para quem é membro.
  @override
  Future<void> reassign(String itemId, String userId) =>
      server._write('luma_reassign_item', () {
        final proposal = _pending(
          server._proposals
              .firstWhere((p) => p.items.any((i) => i.id == itemId))
              .id,
        );
        if (!server._isMember(proposal.spaceId, userId)) {
          _refuse('A pessoa tem de ser membro do espaço', _invalid);
        }
        server._proposals[server._proposals.indexOf(proposal)] = withAssignee(
          proposal,
          itemId,
          userId,
        );
      });

  /// `luma_approve`: cria uma tarefa por sugestão e a rotação avança.
  @override
  Future<int> approve(String proposalId) => server._write('luma_approve', () {
    final proposal = _pending(proposalId);
    var created = 0;
    for (final item in proposal.items) {
      final who = item.assigneeId;
      if (who == null || !server._isMember(proposal.spaceId, who)) continue;
      final rule = server._rules.firstWhere((r) => r.id == item.ruleId);
      server._tasks.add(
        Task(
          id: server._id('tarefa'),
          spaceId: proposal.spaceId,
          title: rule.title,
          status: TaskStatus.todo,
          createdAt: server._stamp(),
          zoneId: rule.zoneId,
          dueAt: item.dueAt,
          points: rule.points,
          createdBy: me,
          assigneeId: who,
          conceivedBy: rule.conceivedBy,
          plannedBy: me,
          ruleId: rule.id,
        ),
      );
      created++;
      if (rule.mode == AssignmentMode.rotation) {
        server._rules[server._rules.indexOf(rule)] = _ruleWith(
          rule,
          active: rule.active,
          fixedUserId: rule.fixedUserId,
          members: rule.members,
          rotationIndex: rule.rotationIndex + 1,
        );
      }
    }
    _review(proposal, ProposalStatus.approved);
    return created;
  });

  @override
  Future<void> reject(String proposalId) => server._write(
    'luma_reject',
    () => _review(_pending(proposalId), ProposalStatus.rejected),
  );

  @override
  Future<List<TaskRule>> listRules(String spaceId) => server._read(
    () => sortRules([
      if (server._isMember(spaceId, me))
        for (final r in server._rules)
          if (r.spaceId == spaceId) r,
    ]),
  );

  List<TaskRuleMember> _turns(List<String> ids) => [
    for (final (i, id) in ids.indexed) TaskRuleMember(userId: id, position: i),
  ];

  @override
  Future<TaskRule> createRule({
    required String spaceId,
    required String title,
    required int points,
    required Recurrence recurrence,
    required AssignmentMode mode,
    int? weekday,
    String? zoneId,
    String? fixedUserId,
    List<String> rotationUserIds = const [],
    bool active = true,
  }) => server._write('create_rule', () {
    _onlyAdmin(spaceId);
    final rule = TaskRule(
      id: server._id('regra'),
      spaceId: spaceId,
      title: title.trim(),
      points: points,
      recurrence: recurrence,
      weekday: weekday,
      mode: mode,
      fixedUserId: fixedUserId,
      rotationIndex: 0,
      active: active,
      conceivedBy: me,
      createdAt: server._stamp(),
      zoneId: zoneId,
      members: _turns(rotationUserIds),
    );
    server._rules.add(rule);
    return rule;
  });

  TaskRule _managed(String id) => changeable(
    server._rules
        .where((r) => r.id == id && server._isAdmin(r.spaceId, me))
        .firstOrNull,
  );

  @override
  Future<TaskRule> updateRule({
    required String ruleId,
    required String title,
    required int points,
    required Recurrence recurrence,
    required AssignmentMode mode,
    int? weekday,
    String? zoneId,
    String? fixedUserId,
    List<String> rotationUserIds = const [],
    required bool active,
  }) => server._write('update_rule', () {
    final old = _managed(ruleId);
    final rule = TaskRule(
      id: old.id,
      spaceId: old.spaceId,
      title: title.trim(),
      points: points,
      recurrence: recurrence,
      weekday: weekday,
      mode: mode,
      fixedUserId: fixedUserId,
      rotationIndex: old.rotationIndex,
      active: active,
      conceivedBy: old.conceivedBy,
      createdAt: old.createdAt,
      zoneId: zoneId,
      members: _turns(rotationUserIds),
    );
    server._rules[server._rules.indexOf(old)] = rule;
    return rule;
  });

  @override
  Future<void> deleteRule(String ruleId) => server._write(
    'delete_rule',
    () => server._rules.remove(_managed(ruleId)),
  );
}

class _ProfilesTable extends _Table implements AccountRepository {
  _ProfilesTable(super.server, super.auth);

  @override
  Future<String> getMyDisplayName() =>
      server._read(() => server._nameOf(me) ?? '');

  @override
  Future<void> updateDisplayName(String displayName) =>
      server._write('update_profile', () {
        final name = displayName.trim();
        if (name.isEmpty || name.length > kMaxDisplayNameLength) {
          _refuse('profiles_display_name_len', _checkFailed);
        }
        server._people.firstWhere((p) => p.id == me).name = name;
      });

  @override
  Future<void> deleteAccount() =>
      server._write('delete_my_account', () => server._deletePerson(me));
}

class _Export extends _Table implements PrivacyRepository {
  _Export(super.server, super.auth);

  /// `export_my_data`, com as partes que a app mostra.
  @override
  Future<Map<String, dynamic>> exportMyData() => server._read(
    () => {
      'user_id': me,
      'profile': {'display_name': server._nameOf(me)},
      'memberships': [
        for (final m in server._members)
          if (m.userId == me)
            {
              'space_name': server._spaces
                  .firstWhere((s) => s.id == m.spaceId)
                  .name,
              'role': toDbEnum(m.role),
            },
      ],
      'tasks': [
        for (final t in server._tasks)
          if ({t.createdBy, t.assigneeId, t.executedBy}.contains(me))
            {'title': t.title, 'status': toDbEnum(t.status)},
      ],
      'expenses_paid_or_created': [
        for (final e in server._expenses)
          if (e.row.paidBy == me || e.row.createdBy == me)
            {'title': e.row.title, 'amount_cents': e.row.amountCents},
      ],
    },
  );
}

/// `my_dashboard` e `space_dashboard`.
class _Dashboards extends _Table implements RpcClient {
  _Dashboards(super.server, super.auth);

  @override
  Future<dynamic> rpc(String fn, {Map<String, dynamic>? params}) =>
      server._read(() {
        final spaceId = params!['p_space'] as String;
        if (!server._isMember(spaceId, me)) {
          _refuse('Não és membro deste espaço');
        }
        return fn == 'my_dashboard' ? _mine(spaceId) : _space(spaceId);
      });

  int _pointsOf(String spaceId, String userId) => server._points
      .where((e) => e.spaceId == spaceId && e.userId == userId)
      .fold(0, (sum, e) => sum + e.points);

  Map<String, dynamic> _mine(String spaceId) {
    final open = server._tasks.where(
      (t) => t.spaceId == spaceId && t.assigneeId == me && t.isOpen,
    );
    final late = open.where((t) => t.dueAt?.isBefore(server.now) ?? false);
    final soon = open.where((t) {
      final due = t.dueAt;
      return due != null &&
          !due.isBefore(server.now) &&
          due.isBefore(server.now.add(const Duration(hours: 48)));
    });
    return {
      'open_tasks': open.length,
      'due_soon': soon.length,
      'overdue': late.length,
      'balance_cents': server.balance(spaceId, me),
      'points': _pointsOf(spaceId, me),
      'my_shopping_needed': server._items
          .where(
            (i) =>
                i.row.spaceId == spaceId &&
                i.row.addedBy == me &&
                i.row.status == ShoppingStatus.needed,
          )
          .length,
    };
  }

  Map<String, dynamic> _space(String spaceId) {
    final members = [
      for (final m in server._members)
        if (m.spaceId == spaceId) m,
    ];
    final tasks = [
      for (final t in server._tasks)
        if (t.spaceId == spaceId && server._seesTask(t, me)) t,
    ];
    Map<String, dynamic> zone(String? id, String? name) => {
      'zone_id': id,
      'name': name,
      for (final status in TaskStatus.values)
        toDbEnum(status): tasks
            .where((t) => t.zoneId == id && t.status == status)
            .length,
    };
    final ranking = [
      for (final m in members)
        if (m.inRanking)
          {
            'user_id': m.userId,
            'display_name': server._nameOf(m.userId),
            'total': _pointsOf(spaceId, m.userId),
          },
    ]..sort((a, b) => (b['total']! as int).compareTo(a['total']! as int));
    final accounts = {
      for (final e in server._expenses)
        if (e.row.spaceId == spaceId) ...{e.row.paidBy, ...e.shares.keys},
      for (final s in server._settlements)
        if (s.spaceId == spaceId) ...{s.fromUser, s.toUser},
    };
    return {
      'zones': [
        for (final z in sortZones([
          for (final z in server._zones)
            if (z.spaceId == spaceId) z,
        ]))
          zone(z.id, z.name),
        zone(null, null),
      ],
      'shopping_needed': server._items
          .where(
            (i) =>
                i.row.spaceId == spaceId &&
                i.row.status == ShoppingStatus.needed,
          )
          .length,
      'points_total': members.length < 3
          ? null
          : ranking.fold<int>(0, (sum, r) => sum + (r['total']! as int)),
      'ranking': ranking,
      'balances': server._seesExpenses(spaceId, me)
          ? [
              for (final id in accounts)
                {
                  'user_id': id,
                  'display_name': server._nameOf(id) ?? 'Membro removido',
                  'balance_cents': server.balance(spaceId, id),
                },
            ]
          : null,
    };
  }
}

/// Soma de todos os saldos de um espaço: tem de dar sempre zero.
int balancesSum(HouseServer server, String spaceId, Iterable<Person> people) =>
    people.fold(0, (sum, p) => sum + server.balance(spaceId, p.id));

/// Maior diferença entre duas partes, para provar uma divisão igual.
int sharesSpread(Iterable<int> shares) =>
    shares.reduce(math.max) - shares.reduce(math.min);
