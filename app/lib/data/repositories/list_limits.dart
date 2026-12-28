import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Listas que crescem sem fim: mostram-se as linhas mais recentes, com
/// «Ver mais» para as anteriores.
enum LongList {
  /// Tarefas confirmadas e canceladas. As que faltam fazer vêm sempre todas.
  tasks(200),

  /// Artigos comprados e cancelados. Os que faltam vêm sempre todos.
  shopping(200),
  expenses(200),
  settlements(200),
  points(50);

  const LongList(this.pageSize);

  /// Quantas linhas mais traz cada «Ver mais».
  final int pageSize;
}

/// Quantas linhas se mostram de uma lista, em cada espaço. Volta ao início
/// quando se sai do ecrã.
class ListLimitNotifier extends Notifier<int> {
  ListLimitNotifier(this.list);
  final (LongList, String) list;

  @override
  int build() => list.$1.pageSize;

  void showMore() => state += list.$1.pageSize;
}

final listLimitProvider = NotifierProvider.autoDispose
    .family<ListLimitNotifier, int, (LongList, String)>(ListLimitNotifier.new);

/// As primeiras [limit] linhas. Pede-se sempre uma a mais ao servidor, só para
/// saber se ainda há outras.
({List<T> shown, bool hasMore}) cutToLimit<T>(List<T> rows, int limit) =>
    rows.length > limit
    ? (shown: rows.sublist(0, limit), hasMore: true)
    : (shown: rows, hasMore: false);
