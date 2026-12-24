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
    this.addedBy,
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
  final String? addedBy;
}

/// Gerir artigo (editar quantidade, cancelar, apagar): admin ou quem adicionou (R-10).
bool canManageShoppingItem({
  required ShoppingItem item,
  required String? userId,
  required bool isAdmin,
}) {
  if (isAdmin) return true;
  if (userId == null) return false;
  return userId == item.addedBy;
}
