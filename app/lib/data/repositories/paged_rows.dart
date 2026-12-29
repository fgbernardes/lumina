/// Lê todas as linhas em páginas de [pageSize], por ordem de `id`.
/// Avança pelo último `id` e não por posição, para não saltar linhas quando
/// alguma sai da consulta a meio da leitura.
///
/// Lança [ArgumentError] se [pageSize] for menor ou igual a 0.
/// Lança [FormatException] se algum `id` for inválido ou repetido.
Future<List<Map<String, dynamic>>> fetchAllById(
  int pageSize,
  Future<List<Map<String, dynamic>>> Function(String? afterId) fetchPage,
) async {
  if (pageSize <= 0) {
    throw ArgumentError('O tamanho da página tem de ser maior que 0.');
  }
  final rows = <Map<String, dynamic>>[];
  final seenIds = <String>{};
  String? afterId;
  while (true) {
    final page = await fetchPage(afterId);
    for (final row in page) {
      final id = row['id'];
      if (id is! String || id.isEmpty || seenIds.contains(id)) {
        throw FormatException(
          'A resposta da lista tem identificadores inválidos ou repetidos.',
        );
      }
      seenIds.add(id);
      rows.add(row);
    }
    if (page.length < pageSize) return rows;
    afterId = page.last['id'] as String;
  }
}

/// Linhas pedidas de cada vez pelas listas mais recentes. O servidor corta
/// sozinho as respostas maiores, sem avisar.
const recentPageSize = 500;

/// Lê as [limit] linhas mais recentes, em blocos de [recentPageSize]. O pedido
/// tem de trazer uma ordem estável, com o `id` no fim, para nada se repetir.
///
/// Devolve lista vazia se [limit] for menor ou igual a 0, sem fazer pedidos.
Future<List<Map<String, dynamic>>> fetchRecent(
  int limit,
  Future<List<Map<String, dynamic>>> Function(int from, int to) fetchPage,
) async {
  if (limit <= 0) return [];
  final pages = <List<Map<String, dynamic>>>[];
  for (var from = 0; from < limit; from += recentPageSize) {
    final to = from + recentPageSize < limit ? from + recentPageSize : limit;
    final expected = to - from;
    final page = await fetchPage(from, to - 1);
    pages.add(page.take(expected).toList());
    if (page.length < expected || page.length > expected) break;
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
