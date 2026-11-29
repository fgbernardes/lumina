import 'enums.dart';

/// Planta simbólica de um espaço (uma por espaço na Fase 1).
class Floorplan {
  const Floorplan({
    required this.id,
    required this.spaceId,
    this.templateId,
    this.gridCols = 12,
    this.gridRows = 12,
  });

  final String id;
  final String spaceId;
  final String? templateId;
  final int gridCols;
  final int gridRows;
}

/// Zona na grelha da planta.
class Zone {
  const Zone({
    required this.id,
    required this.floorplanId,
    required this.spaceId,
    required this.name,
    required this.kind,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.color,
    this.responsibleUserId,
    this.sortOrder = 0,
  });

  final String id;
  final String floorplanId;
  final String spaceId;
  final String name;
  final ZoneKind kind;
  final int x;
  final int y;
  final int width;
  final int height;
  final String? color;
  final String? responsibleUserId;
  final int sortOrder;
}

/// Modelo de planta (global ou do espaço).
class FloorplanTemplate {
  const FloorplanTemplate({
    required this.id,
    required this.nameKey,
    required this.spaceKind,
    this.spaceId,
  });

  final String id;
  final String nameKey;
  final SpaceKind spaceKind;
  final String? spaceId;
}
