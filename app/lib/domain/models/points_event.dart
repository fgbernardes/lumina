import 'enums.dart';

/// Evento de pontos no histórico de um membro (tabela points_events, migração 0004).
class PointsEvent {
  const PointsEvent({
    required this.id,
    required this.spaceId,
    required this.userId,
    required this.reason,
    required this.points,
    required this.createdAt,
    this.taskId,
    this.note,
  });

  final String id;
  final String spaceId;
  final String userId;
  final PointsReason reason;
  final int points;
  final DateTime createdAt;
  final String? taskId;
  final String? note;
}
