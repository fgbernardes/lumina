import 'enums.dart';

/// Item da lista de compras do espaço (migração 0003).
class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.spaceId,
    required this.name,
    required this.status,
    required this.createdAt,
    this.quantity = 1,
    this.unit,
    this.sourceTaskId,
    this.sourceTaskTitle,
    this.boughtAt,
  });

  final String id;
  final String spaceId;
  final String name;
  final ShoppingStatus status;
  final DateTime createdAt;
  final num quantity;
  final String? unit;
  final String? sourceTaskId;
  final String? sourceTaskTitle;
  final DateTime? boughtAt;
}
