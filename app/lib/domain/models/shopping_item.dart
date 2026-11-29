import 'enums.dart';

/// Item da lista de compras do espaço (migração 0003). Sem preço nem despesa.
class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.spaceId,
    required this.name,
    required this.quantity,
    required this.status,
    required this.createdAt,
    this.unit,
    this.boughtAt,
  });

  final String id;
  final String spaceId;
  final String name;
  final double quantity;
  final String? unit;
  final ShoppingStatus status;
  final DateTime createdAt;
  final DateTime? boughtAt;
}
