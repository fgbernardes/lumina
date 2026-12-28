/// Lê todas as linhas em páginas de [pageSize], por ordem de `id`.
/// Avança pelo último `id` e não por posição, para não saltar linhas quando
/// alguma sai da consulta a meio da leitura.
Future<List<Map<String, dynamic>>> fetchAllById(
  int pageSize,
  Future<List<Map<String, dynamic>>> Function(String? afterId) fetchPage,
) async {
  final rows = <Map<String, dynamic>>[];
  String? afterId;
  while (true) {
    final page = await fetchPage(afterId);
    rows.addAll(page);
    if (page.length < pageSize) return rows;
    afterId = page.last['id'] as String;
  }
}

/// Linhas pedidas de cada vez pelas listas mais recentes. O servidor corta
/// sozinho as respostas maiores, sem avisar.
const recentPageSize = 500;

/// Lê as [limit] linhas mais recentes, em blocos de [recentPageSize]. O pedido
/// tem de trazer uma ordem estável, com o `id` no fim, para nada se repetir.
Future<List<Map<String, dynamic>>> fetchRecent(
  int limit,
  Future<List<Map<String, dynamic>>> Function(int from, int to) fetchPage,
) async {
  final pages = <List<Map<String, dynamic>>>[];
  for (var from = 0; from < limit; from += recentPageSize) {
    final to = from + recentPageSize < limit ? from + recentPageSize : limit;
    final page = await fetchPage(from, to - 1);
    pages.add(page);
    if (page.length < to - from) break;
  }
  return mergeRowsById(pages);
}

/// Junta listas de linhas sem repetir o mesmo `id`.
List<Map<String, dynamic>> mergeRowsById(
  Iterable<List<Map<String, dynamic>>> lists,
) => [
  ...{
    for (final rows in lists)
      for (final row in rows) row['id'] as String: row,
  }.values,
];
