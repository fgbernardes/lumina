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

/// Junta listas de linhas sem repetir o mesmo `id`.
List<Map<String, dynamic>> mergeRowsById(
  Iterable<List<Map<String, dynamic>>> lists,
) => [
  ...{
    for (final rows in lists)
      for (final row in rows) row['id'] as String: row,
  }.values,
];
