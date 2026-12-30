import 'zone_decoration.dart';

class DynamicPiece implements DecorPiece {
  DynamicPiece._(
    this.key,
    this.category,
    this.width,
    this.height,
    this.premium,
    this.isReward,
    this.name,
  );

  @override
  final String key;
  @override
  final DecorCategory category;
  @override
  final int width;
  @override
  final int height;
  @override
  final bool isReward;
  @override
  bool get isRug => false;
  final bool premium;
  final String? name;

  static DynamicPiece? parse(Map<String, dynamic> row) {
    if (row case {
      'key': String key,
      'category': String group,
      'width': int w,
      'height': int h,
      'is_premium': bool premium,
      'is_reward': bool reward,
    }) {
      final category = DecorCategory.values
          .where((c) => c.name == group)
          .firstOrNull;
      if (category == null ||
          !RegExp(r'^[a-z0-9_]{1,60}$').hasMatch(key) ||
          DecorItem.fromKey(key) != null ||
          w < 1 ||
          h < 1 ||
          w > 32767 ||
          h > 32767) {
        return null;
      }
      final raw = row['name_pt'];
      final name = raw is String ? raw.trim() : '';
      return DynamicPiece._(
        key,
        category,
        w,
        h,
        premium,
        reward,
        name.isEmpty ||
                name.runes.length > 60 ||
                RegExp(r'[\u2013\u2014]').hasMatch(name)
            ? null
            : name,
      );
    }
    return null;
  }
}
