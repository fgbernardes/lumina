import '../../core/i18n/gen/app_localizations_pt.dart';

/// Resultado de `my_dashboard(p_space)`.
class MyDashboard {
  const MyDashboard({
    required this.openTasks,
    required this.dueSoon,
    required this.overdue,
    required this.balanceCents,
    required this.points,
    required this.myShoppingNeeded,
  });

  final int openTasks;
  final int dueSoon;
  final int overdue;
  final int balanceCents;
  final int points;
  final int myShoppingNeeded;

  factory MyDashboard.fromJson(Map<String, dynamic> j) => MyDashboard(
    openTasks: _count(j['open_tasks']),
    dueSoon: _count(j['due_soon']),
    overdue: _count(j['overdue']),
    balanceCents: _int(j['balance_cents']),
    points: _int(j['points']),
    myShoppingNeeded: _count(j['my_shopping_needed']),
  );
}

class ZoneSummary {
  const ZoneSummary(
    this.zoneId,
    this.name,
    this.todo,
    this.inProgress,
    this.done,
    this.cancelled,
  );

  /// null agrupa as tarefas sem zona.
  final String? zoneId;
  final String? name;
  final int todo, inProgress, done, cancelled;

  factory ZoneSummary.fromJson(Map<String, dynamic> j) => ZoneSummary(
    j['zone_id'] as String?,
    j['name'] as String?,
    _count(j['todo']),
    _count(j['in_progress']),
    _count(j['done']),
    _count(j['cancelled']),
  );
}

class UserAmount {
  const UserAmount(this.userId, this.value, [this.displayName]);
  final String userId;
  final int value;

  /// Nome vindo da RPC (0010). null ou vazio: a UI mostra "Membro".
  final String? displayName;
}

String? _name(Object? v) {
  final s = (v as String?)?.trim();
  return (s == null || s.isEmpty) ? null : s;
}

/// Resultado de `space_dashboard(p_space)`. `balances` é null quando
/// o pedido não vem de um admin.
class SpaceDashboard {
  const SpaceDashboard({
    required this.zones,
    required this.shoppingNeeded,
    required this.pointsTotal,
    required this.ranking,
    required this.balances,
  });

  final List<ZoneSummary> zones;
  final int shoppingNeeded;

  /// null com menos de 3 membros (B3, 0021): o total deixaria deduzir os
  /// pontos do outro membro.
  final int? pointsTotal;
  final List<UserAmount> ranking;
  final List<UserAmount>? balances;

  factory SpaceDashboard.fromJson(Map<String, dynamic> j) => SpaceDashboard(
    zones: _list(j['zones']).map(ZoneSummary.fromJson).toList(),
    shoppingNeeded: _count(j['shopping_needed']),
    pointsTotal: j['points_total'] == null ? null : _int(j['points_total']),
    ranking: _list(j['ranking'])
        .map(
          (r) => UserAmount(
            r['user_id'] as String,
            _int(r['total']),
            _name(r['display_name']),
          ),
        )
        .toList(),
    balances: j['balances'] == null
        ? null
        : _list(j['balances'])
              .map(
                (r) => UserAmount(
                  r['user_id'] as String,
                  _int(r['balance_cents']),
                  _name(r['display_name']),
                ),
              )
              .toList(),
  );
}

final _msg = AppLocalizationsPtPt().dashLoadError;

int _int(Object? v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is double && v.isFinite && v == v.truncateToDouble()) {
    // Fora deste intervalo, o Android converteria o valor noutro número.
    if (v < -9223372036854775808.0 || v >= 9223372036854775808.0) {
      throw FormatException(_msg);
    }
    return v.toInt();
  }
  throw FormatException(_msg);
}

int _count(Object? v) {
  final n = _int(v);
  if (n < 0) throw FormatException(_msg);
  return n;
}

List<Map<String, dynamic>> _list(Object? v) {
  if (v == null) return const [];
  if (v is! List) throw FormatException(_msg);
  final out = <Map<String, dynamic>>[];
  for (final e in v) {
    if (e is! Map) throw FormatException(_msg);
    for (final k in e.keys) {
      if (k is! String) throw FormatException(_msg);
    }
    out.add(Map<String, dynamic>.from(e));
  }
  return out;
}

/// Converte a resposta da RPC num mapa com chaves de texto ou lança uma exceção.
Map<String, dynamic> asStringKeyedMap(Object? v) {
  if (v is! Map) throw FormatException(_msg);
  for (final k in v.keys) {
    if (k is! String) throw FormatException(_msg);
  }
  return Map<String, dynamic>.from(v);
}
