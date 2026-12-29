class AvatarAccess {
  const AvatarAccess({
    this.prices = const {},
    this.unlocked = const {},
    this.edition = false,
    this.incomplete = false,
  });

  final Map<String, int?> prices;
  final Set<String> unlocked;
  final bool edition;
  final bool incomplete;

  bool isLocked(String key) =>
      prices.containsKey(key) && !edition && !unlocked.contains(key);

  // A 0053 compara todos os textos, incluindo os de listas e mapas internos.
  static Iterable<String> values(Object? value) sync* {
    if (value is String) {
      yield value;
    } else if (value is Map) {
      yield* values(value.values);
    } else if (value is Iterable) {
      for (final item in value) {
        yield* values(item);
      }
    }
  }
}
