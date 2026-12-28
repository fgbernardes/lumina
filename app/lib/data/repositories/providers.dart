import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/network/deadline.dart';
import '../../domain/models/avatar_recipe.dart';
import '../../domain/models/saved_avatar.dart';
import '../../domain/models/child_profile.dart';
import '../../domain/models/dashboard.dart';
import '../../domain/models/decor_access.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/space_animal.dart';
import '../../domain/models/space_edition.dart';
import '../../domain/models/space_goal.dart';
import '../../domain/models/space.dart';
import '../../domain/models/shopping_item.dart';
import '../../domain/models/shopping_suggestion.dart';
import '../../domain/models/task.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/floorplan.dart';
import '../../domain/models/fairness.dart';
import '../../domain/models/luma.dart';
import '../../domain/models/maintenance.dart';
import '../../domain/models/points_event.dart';
import '../../domain/models/settlement.dart';
import '../../domain/models/space_invite.dart';
import '../../domain/models/space_member.dart';
import '../../domain/models/task_supply.dart';
import '../../domain/models/zone_decoration.dart';
import '../supabase_client.dart';
import 'account_repository.dart';
import 'avatars_repository.dart';
import 'auth_repository.dart';
import 'children_repository.dart';
import 'current_space_store.dart';
import 'dashboard_repository.dart';
import 'decor_access_repository.dart';
import 'editions_repository.dart';
import 'expenses_repository.dart';
import 'fairness_repository.dart';
import 'floorplan_repository.dart';
import 'goals_repository.dart';
import 'list_limits.dart';
import 'space_animals_repository.dart';
import 'space_invites_repository.dart';
import 'space_members_repository.dart';
import 'luma_repository.dart';
import 'maintenance_repository.dart';
import 'my_spaces_repository.dart';
import 'points_repository.dart';
import 'privacy_repository.dart';
import 'shopping_repository.dart';
import 'shopping_suggestions_repository.dart';
import 'spaces_repository.dart';
import 'tasks_repository.dart';
import 'zone_decoration_repository.dart';

/// Relógio injetável para prazos, filtros e testes sem depender da hora real (R-03).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => Env.isConfigured
      ? SupabaseAuthRepository(ref.watch(supabaseClientProvider))
      : UnconfiguredAuthRepository(),
);

/// Contas externas a mostrar na entrada. Vêm do Supabase, para um botão só
/// aparecer quando o fornecedor está mesmo ligado. Se falhar, o Riverpod volta
/// a tentar sozinho.
final socialProvidersProvider = FutureProvider.autoDispose<Set<SocialProvider>>(
  (ref) => ref.watch(authRepositoryProvider).enabledSocialProviders(),
);
final mySpacesRepositoryProvider = Provider<MySpacesRepository>(
  (ref) => SupabaseMySpacesRepository(ref.watch(supabaseClientProvider)),
);

/// Utilizador com sessão iniciada, atualizado a cada mudança de autenticação
/// (entrar, sair, sessão expirada ou revogada). Null sem sessão.
class CurrentUserIdNotifier extends Notifier<String?> {
  @override
  String? build() {
    final auth = ref.watch(authRepositoryProvider);
    final sub = auth.authChanges().listen((_) {
      if (!ref.mounted) return;
      final next = _read(auth);
      if (next != state) state = next;
    });
    ref.onDispose(sub.cancel);
    return _read(auth);
  }

  static String? _read(AuthRepository auth) =>
      auth.isSignedIn ? auth.userId : null;

  /// Relê já a sessão, sem esperar pelo evento de autenticação.
  void sync() {
    final next = _read(ref.read(authRepositoryProvider));
    if (next != state) state = next;
  }
}

final currentUserIdProvider = NotifierProvider<CurrentUserIdNotifier, String?>(
  CurrentUserIdNotifier.new,
);

/// Lista de espaços do utilizador; invalida-se depois de criar um e ao sair.
/// Ligada ao utilizador atual (J4): sem sessão fica vazia, e ao mudar de
/// conta volta a carregar, tanto ao terminar sessão como quando a sessão
/// expira ou é revogada.
final mySpacesProvider = FutureProvider<List<SpaceSummary>>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return const [];
  final repository = ref.watch(mySpacesRepositoryProvider);
  return ref.withDeadline(repository.listMine);
});

final currentSpaceStoreProvider = Provider<CurrentSpaceStore>(
  (ref) => PrefsCurrentSpaceStore(),
);

/// Espaço escolhido, persistido por utilizador em [CurrentSpaceStore].
class CurrentSpaceNotifier extends Notifier<String?> {
  /// Utilizador para quem o espaço já foi reposto ou escolhido nesta sessão.
  String? _settledFor;

  /// Sobe a cada escolha ou reposição: uma reposição atrasada não a desfaz.
  int _revision = 0;

  /// Na Web, F5 abre a rota diretamente, sem passar por `/start`: o primeiro
  /// ecrã que precisa do espaço repõe-no aqui. `/invite` e `/reset-password`
  /// não o leem, por isso não disparam nada.
  ///
  /// Ligado ao utilizador atual: se a sessão expirar ou mudar de conta, o
  /// espaço da conta anterior sai da memória. O gravado em disco fica, porque
  /// é por utilizador.
  @override
  String? build() {
    ref.watch(currentUserIdProvider);
    _revision++;
    _settledFor = null;
    Future.microtask(_restoreOnce);
    return null;
  }

  String? get _uid => ref.read(authRepositoryProvider).userId;
  CurrentSpaceStore get _store => ref.read(currentSpaceStoreProvider);

  Future<void> _restoreOnce() async {
    if (!ref.mounted) return;
    final uid = _uid;
    if (uid == null || uid == _settledFor || state != null) return;
    if (ref.read(authRepositoryProvider).isPasswordRecovery) return;
    try {
      await restore();
    } catch (_) {
      // Sem rede: escolhe-se o espaço à mão, o gravado fica.
    }
  }

  /// Escolhe (ou limpa, com null) o espaço e grava-o para o utilizador atual.
  Future<void> select(String? id) async {
    _revision++;
    state = id;
    final uid = _uid;
    _settledFor = uid;
    if (uid == null) return;
    if (id == null) {
      await _store.clear(uid);
    } else {
      await _store.write(uid, id);
    }
  }

  /// Repõe o espaço gravado só se o utilizador ainda for membro;
  /// caso contrário apaga-o. Devolve o espaço reposto (ou null).
  /// Se entretanto houver uma escolha, ou a sessão mudar, não mexe em nada.
  Future<String?> restore() async {
    final revision = ++_revision;
    final uid = _uid;
    _settledFor = uid;
    if (uid == null) {
      state = null;
      return null;
    }
    bool isStale() => !ref.mounted || revision != _revision || _uid != uid;
    String? current() => ref.mounted && _uid == uid ? state : null;

    final saved = await _store.read(uid);
    if (isStale()) return current();
    if (saved == null) {
      state = null;
      return null;
    }
    final repository = ref.read(mySpacesRepositoryProvider);
    final mine = await ref.withDeadline(repository.listMine);
    if (isStale()) return current();
    if (mine.any((s) => s.id == saved)) {
      state = saved;
      return saved;
    }
    state = null;
    await _store.clear(uid);
    return current();
  }
}

final currentSpaceProvider = NotifierProvider<CurrentSpaceNotifier, String?>(
  CurrentSpaceNotifier.new,
);

/// Sair: limpa o espaço escolhido (memória e disco), fecha a sessão e esquece
/// a lista de espaços, para a conta seguinte não ver a anterior.
Future<void> signOutAndClear(WidgetRef ref) async {
  // O ecrã que chamou pode sair da árvore ao terminar a sessão e o `ref` deixa
  // de servir; o contentor continua válido.
  final container = ProviderScope.containerOf(ref.context, listen: false);
  await ref.read(currentSpaceProvider.notifier).select(null);
  final auth = container.read(authRepositoryProvider);
  try {
    await auth.signOut();
  } catch (_) {
    // Sem rede, o Supabase já apagou a sessão deste dispositivo antes de
    // falhar o pedido: para a pessoa, saiu.
    if (auth.isSignedIn) rethrow;
  }
  // A lista segue o utilizador atual; relê já para ficar vazia sem sessão.
  container.read(currentUserIdProvider.notifier).sync();
  container.invalidate(mySpacesProvider);
  // Recalcula já sem sessão: senão a lista antiga ficava visível enquanto a
  // da conta seguinte carrega.
  container.read(mySpacesProvider);
}

final spacesRepositoryProvider = Provider(
  (ref) => SpacesRepository(ref.watch(rpcClientProvider)),
);
final tasksRepositoryProvider = Provider<TasksRepository>(
  (ref) => SupabaseTasksRepository(ref.watch(supabaseClientProvider)),
);
final shoppingRepositoryProvider = Provider<ShoppingRepository>(
  (ref) => SupabaseShoppingRepository(ref.watch(supabaseClientProvider)),
);
final expensesRepositoryProvider = Provider(
  (ref) => ExpensesRepository(ref.watch(rpcClientProvider)),
);
final expenseStoreProvider = Provider<ExpenseStore>(
  (ref) => SupabaseExpenseStore(ref.watch(supabaseClientProvider)),
);
final spaceMembersRepositoryProvider = Provider<SpaceMembersRepository>(
  (ref) => SupabaseSpaceMembersRepository(ref.watch(supabaseClientProvider)),
);
final spaceInvitesRepositoryProvider = Provider<SpaceInvitesRepository>(
  (ref) => SupabaseSpaceInvitesRepository(ref.watch(supabaseClientProvider)),
);

/// Nome do espaço de um convite. Sem resposta, o ecrã do convite mostra um
/// texto neutro, por isso não insiste.
final inviteSpaceNameProvider = FutureProvider.autoDispose
    .family<String?, String>((ref, token) {
      final repository = ref.watch(spaceInvitesRepositoryProvider);
      return ref.withDeadline(() => repository.spaceName(token));
    }, retry: (_, _) => null);
final privacyRepositoryProvider = Provider<PrivacyRepository>(
  (ref) => SupabasePrivacyRepository(ref.watch(supabaseClientProvider)),
);
final lumaRepositoryProvider = Provider(
  (ref) => LumaRepository(ref.watch(rpcClientProvider)),
);
final lumaStoreProvider = Provider<LumaStore>(
  (ref) => SupabaseLumaStore(
    ref.watch(supabaseClientProvider),
    ref.watch(lumaRepositoryProvider),
  ),
);
final dashboardRepositoryProvider = Provider(
  (ref) => DashboardRepository(ref.watch(rpcClientProvider)),
);

/// Painel pessoal (`my_dashboard`). Sem retry automático: o ecrã tem
/// "Tentar outra vez" e puxar para atualizar.
final myDashboardProvider = FutureProvider.autoDispose
    .family<MyDashboard, String>((ref, spaceId) {
      final repository = ref.watch(dashboardRepositoryProvider);
      return ref.withDeadline(() => repository.my(spaceId));
    }, retry: (_, _) => null);

/// Painel do espaço. Os nomes do ranking e dos saldos vêm na própria RPC
/// (`display_name`, migração 0010).
final spaceDashboardProvider = FutureProvider.autoDispose
    .family<SpaceDashboard, String>((ref, spaceId) {
      final repository = ref.watch(dashboardRepositoryProvider);
      return ref.withDeadline(() => repository.space(spaceId));
    }, retry: (_, _) => null);

/// Lista de tarefas do espaço. Sem retry automático: o ecrã tem
/// "Tentar outra vez" e puxar para atualizar.
final tasksForSpaceProvider = FutureProvider.autoDispose
    .family<List<Task>, String>((ref, spaceId) {
      final limit = ref.watch(listLimitProvider((LongList.tasks, spaceId)));
      final repository = ref.watch(tasksRepositoryProvider);
      return ref.withDeadline(
        () => repository.listForSpace(spaceId, historyLimit: limit + 1),
      );
    }, retry: (_, _) => null);

/// Lista de compras do espaço. Sem retry automático: o ecrã tem
/// "Tentar outra vez" e puxar para atualizar.
final shoppingForSpaceProvider = FutureProvider.autoDispose
    .family<List<ShoppingItem>, String>((ref, spaceId) {
      final limit = ref.watch(listLimitProvider((LongList.shopping, spaceId)));
      final repository = ref.watch(shoppingRepositoryProvider);
      return ref.withDeadline(
        () => repository.listForSpace(spaceId, historyLimit: limit + 1),
      );
    }, retry: (_, _) => null);

/// Materiais de uma tarefa. Sem retry automático.
final suppliesForTaskProvider = FutureProvider.autoDispose
    .family<List<TaskSupply>, String>((ref, taskId) {
      final repository = ref.watch(tasksRepositoryProvider);
      return ref.withDeadline(() => repository.listSupplies(taskId));
    }, retry: (_, _) => null);

/// Lista de despesas do espaço. Sem retry automático.
final expensesForSpaceProvider = FutureProvider.autoDispose
    .family<List<Expense>, String>((ref, spaceId) {
      final limit = ref.watch(listLimitProvider((LongList.expenses, spaceId)));
      final repository = ref.watch(expenseStoreProvider);
      return ref.withDeadline(
        () => repository.listForSpace(spaceId, limit: limit + 1),
      );
    }, retry: (_, _) => null);

/// Saldo do utilizador atual neste espaço (`my_balance`).
final myBalanceProvider = FutureProvider.autoDispose.family<int, String>((
  ref,
  spaceId,
) {
  final repository = ref.watch(expenseStoreProvider);
  return ref.withDeadline(() => repository.myBalance(spaceId));
}, retry: (_, _) => null);

/// Membros do espaço, para quem pagou e os participantes.
final spaceMembersForSpaceProvider = FutureProvider.autoDispose
    .family<List<SpaceMember>, String>((ref, spaceId) {
      final repository = ref.watch(spaceMembersRepositoryProvider);
      return ref.withDeadline(() => repository.listForSpace(spaceId));
    }, retry: (_, _) => null);

/// Acertos do espaço. Sem retry automático.
final settlementsForSpaceProvider = FutureProvider.autoDispose
    .family<List<Settlement>, String>((ref, spaceId) {
      final limit = ref.watch(
        listLimitProvider((LongList.settlements, spaceId)),
      );
      final repository = ref.watch(expenseStoreProvider);
      return ref.withDeadline(
        () => repository.listSettlements(spaceId, limit: limit + 1),
      );
    }, retry: (_, _) => null);

/// Pessoas elegíveis para acertar contas (`settlement_people`, 0037).
final settlementPeopleForSpaceProvider = FutureProvider.autoDispose
    .family<List<SettlementPerson>, String>((ref, spaceId) {
      final repository = ref.watch(expenseStoreProvider);
      return ref.withDeadline(() => repository.listSettlementPeople(spaceId));
    }, retry: (_, _) => null);

/// Convites por aceitar do espaço. Só os admins os vêem (RLS).
final pendingInvitesForSpaceProvider = FutureProvider.autoDispose
    .family<List<SpaceInvite>, String>((ref, spaceId) {
      final repository = ref.watch(spaceInvitesRepositoryProvider);
      return ref.withDeadline(() => repository.listPending(spaceId));
    }, retry: (_, _) => null);

final floorplanRepositoryProvider = Provider<FloorplanRepository>(
  (ref) => SupabaseFloorplanRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(rpcClientProvider),
  ),
);

/// Planta do espaço, ou null se ainda não existir. Sem retry automático.
final floorplanForSpaceProvider = FutureProvider.autoDispose
    .family<Floorplan?, String>((ref, spaceId) {
      final repository = ref.watch(floorplanRepositoryProvider);
      return ref.withDeadline(() => repository.getForSpace(spaceId));
    }, retry: (_, _) => null);

/// Zonas da planta do espaço. Sem retry automático.
final zonesForSpaceProvider = FutureProvider.autoDispose
    .family<List<Zone>, String>((ref, spaceId) {
      final repository = ref.watch(floorplanRepositoryProvider);
      return ref.withDeadline(() => repository.listZones(spaceId));
    }, retry: (_, _) => null);

final zoneDecorationRepositoryProvider = Provider<ZoneDecorationRepository>(
  (ref) => SupabaseZoneDecorationRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(rpcClientProvider),
  ),
);

/// Decoração das divisões do espaço, por id da divisão. Ligada ao utilizador
/// atual, para a de uma conta não passar para a seguinte. Sem retry automático.
final zoneDecorationsForSpaceProvider = FutureProvider.autoDispose
    .family<Map<String, ZoneDecoration>, String>((ref, spaceId) {
      if (ref.watch(currentUserIdProvider) == null) return const {};
      final repository = ref.watch(zoneDecorationRepositoryProvider);
      return ref.withDeadline(() => repository.listForSpace(spaceId));
    }, retry: (_, _) => null);

final avatarsRepositoryProvider = Provider<AvatarsRepository>(
  (ref) => SupabaseAvatarsRepository(ref.watch(supabaseClientProvider)),
);

/// Os meus avatares e os de quem partilha um espaço comigo. Ligados ao
/// utilizador e ao espaço atuais, para acompanharem quem se vê. Sem retry
/// automático: sem eles, cada pessoa fica com o desenho de sempre.
final avatarsProvider = FutureProvider<List<SavedAvatar>>((ref) {
  if (ref.watch(currentUserIdProvider) == null) return const [];
  ref.watch(currentSpaceProvider);
  final repository = ref.watch(avatarsRepositoryProvider);
  return ref.withDeadline(repository.listVisible);
}, retry: (_, _) => null);

/// O avatar guardado de cada pessoa, pelo id dela.
final memberAvatarsProvider = Provider<Map<String, PersonAvatarRecipe>>(
  (ref) => {
    for (final avatar in ref.watch(avatarsProvider).value ?? const [])
      if (avatar.recipe case final PersonAvatarRecipe recipe)
        avatar.ownerId: recipe,
  },
);

/// Modelos de planta visíveis (globais e do espaço, via RLS).
final floorplanTemplatesProvider =
    FutureProvider.autoDispose<List<FloorplanTemplate>>((ref) {
      final repository = ref.watch(floorplanRepositoryProvider);
      return ref.withDeadline(repository.listTemplates);
    }, retry: (_, _) => null);

/// Propostas da Luma no espaço. Só os admins as vêem (RLS).
final lumaProposalsForSpaceProvider = FutureProvider.autoDispose
    .family<List<LumaProposal>, String>((ref, spaceId) {
      final repository = ref.watch(lumaStoreProvider);
      return ref.withDeadline(() => repository.listProposals(spaceId));
    }, retry: (_, _) => null);

/// Regras de tarefas do espaço. Sem retry automático.
final lumaRulesForSpaceProvider = FutureProvider.autoDispose
    .family<List<TaskRule>, String>((ref, spaceId) {
      final repository = ref.watch(lumaStoreProvider);
      return ref.withDeadline(() => repository.listRules(spaceId));
    }, retry: (_, _) => null);

final maintenanceRepositoryProvider = Provider<MaintenanceRepository>(
  (ref) => SupabaseMaintenanceRepository(ref.watch(supabaseClientProvider)),
);

/// Manutenção do espaço e os avisos à espera. Sem retry automático.
final maintenanceForSpaceProvider = FutureProvider.autoDispose
    .family<MaintenanceBoard, String>((ref, spaceId) {
      ref.watch(currentUserIdProvider);
      final repository = ref.watch(maintenanceRepositoryProvider);
      return ref.withDeadline(() => repository.forSpace(spaceId));
    }, retry: (_, _) => null);

/// Modelos de manutenção, iguais em todos os espaços.
final maintenanceCatalogProvider =
    FutureProvider.autoDispose<List<MaintenanceTemplate>>((ref) {
      final repository = ref.watch(maintenanceRepositoryProvider);
      return ref.withDeadline(repository.catalog);
    }, retry: (_, _) => null);

final fairnessRepositoryProvider = Provider<FairnessRepository>(
  (ref) => SupabaseFairnessRepository(ref.watch(supabaseClientProvider)),
);

/// A minha disponibilidade e a carga que posso ver. Ligadas ao utilizador
/// atual, para nunca passarem de uma conta para a seguinte.
final fairnessForSpaceProvider = FutureProvider.autoDispose
    .family<Fairness, String>((ref, spaceId) {
      if (ref.watch(currentUserIdProvider) == null) return const Fairness();
      final repository = ref.watch(fairnessRepositoryProvider);
      return ref.withDeadline(() => repository.forSpace(spaceId));
    }, retry: (_, _) => null);

final shoppingSuggestionsRepositoryProvider =
    Provider<ShoppingSuggestionsRepository>(
      (ref) => SupabaseShoppingSuggestionsRepository(
        ref.watch(supabaseClientProvider),
      ),
    );

/// Compras sugeridas. Dependem da lista: uma compra ou um artigo novo mudam-nas.
final shoppingSuggestionsForSpaceProvider = FutureProvider.autoDispose
    .family<List<ShoppingSuggestion>, String>((ref, spaceId) async {
      final repository = ref.watch(shoppingSuggestionsRepositoryProvider);
      await ref.watch(shoppingForSpaceProvider(spaceId).future);
      return ref.withDeadline(() => repository.forSpace(spaceId));
    }, retry: (_, _) => null);

final pointsRepositoryProvider = Provider<PointsRepository>(
  (ref) => SupabasePointsRepository(ref.watch(supabaseClientProvider)),
);

/// Histórico de pontos do próprio no espaço atual. Sem retry automático.
final myPointsEventsProvider = FutureProvider.autoDispose
    .family<List<PointsEvent>, String>((ref, spaceId) {
      final limit = ref.watch(listLimitProvider((LongList.points, spaceId)));
      final repository = ref.watch(pointsRepositoryProvider);
      return ref.withDeadline(
        () => repository.listMine(spaceId, limit: limit + 1),
      );
    }, retry: (_, _) => null);

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => SupabaseAccountRepository(ref.watch(supabaseClientProvider)),
);

/// Nome de apresentação do utilizador atual. Sem retry automático.
final myDisplayNameProvider = FutureProvider.autoDispose<String>((ref) {
  final repository = ref.watch(accountRepositoryProvider);
  return ref.withDeadline(repository.getMyDisplayName);
}, retry: (_, _) => null);

/// Se sou admin do espaço. Falso enquanto não se sabe. Só serve para mostrar ou
/// esconder botões: quem manda é a base de dados.
final isSpaceAdminProvider = Provider.autoDispose.family<bool, String>((
  ref,
  spaceId,
) {
  final me = ref.watch(currentUserIdProvider);
  final members = ref.watch(spaceMembersForSpaceProvider(spaceId)).value;
  return members?.any((m) => m.userId == me && m.role == SpaceRole.admin) ??
      false;
});

final goalsRepositoryProvider = Provider<GoalsRepository>(
  (ref) => SupabaseGoalsRepository(ref.watch(supabaseClientProvider)),
);

/// Objetivos do espaço. Sem retry automático.
final goalsForSpaceProvider = FutureProvider.autoDispose
    .family<SpaceGoals, String>((ref, spaceId) {
      final repository = ref.watch(goalsRepositoryProvider);
      return ref.withDeadline(() => repository.forSpace(spaceId));
    }, retry: (_, _) => null);

final spaceAnimalsRepositoryProvider = Provider<SpaceAnimalsRepository>(
  (ref) => SupabaseSpaceAnimalsRepository(ref.watch(supabaseClientProvider)),
);

/// Animais do espaço. Sem retry automático.
final animalsForSpaceProvider = FutureProvider.autoDispose
    .family<List<SpaceAnimal>, String>((ref, spaceId) {
      final repository = ref.watch(spaceAnimalsRepositoryProvider);
      return ref.withDeadline(() => repository.listForSpace(spaceId));
    }, retry: (_, _) => null);

final childrenRepositoryProvider = Provider<ChildrenRepository>(
  (ref) => SupabaseChildrenRepository(ref.watch(supabaseClientProvider)),
);

/// Perfis de crianças do espaço. Só os admins os veem (RLS). Ligados ao
/// utilizador atual, para nunca passarem de uma conta para a seguinte.
final childrenForSpaceProvider = FutureProvider.autoDispose
    .family<List<ChildProfile>, String>((ref, spaceId) {
      if (ref.watch(currentUserIdProvider) == null) return const [];
      final repository = ref.watch(childrenRepositoryProvider);
      return ref.withDeadline(() => repository.listForSpace(spaceId));
    }, retry: (_, _) => null);

final editionsRepositoryProvider = Provider<EditionsRepository>(
  (ref) => SupabaseEditionsRepository(ref.watch(supabaseClientProvider)),
);

/// A Edição Especial do espaço, ou nulo. Sem retry automático: enquanto o
/// servidor não a conhecer, a app funciona como num espaço normal.
final editionForSpaceProvider = FutureProvider.autoDispose
    .family<SpaceEdition?, String>((ref, spaceId) {
      final repository = ref.watch(editionsRepositoryProvider);
      return ref.withDeadline(() => repository.forSpace(spaceId));
    }, retry: (_, _) => null);

final decorAccessRepositoryProvider = Provider<DecorAccessRepository>(
  (ref) => SupabaseDecorAccessRepository(ref.watch(supabaseClientProvider)),
);

/// Artigos premium e recompensas ganhas. Se falhar, decora-se na mesma: só não
/// se veem os símbolos nem as recompensas.
final decorAccessForSpaceProvider = FutureProvider.autoDispose
    .family<DecorAccess, String>((ref, spaceId) {
      final repository = ref.watch(decorAccessRepositoryProvider);
      return ref.withDeadline(() => repository.forSpace(spaceId));
    }, retry: (_, _) => null);
