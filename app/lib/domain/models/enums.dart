enum TaskStatus { todo, inProgress, done, cancelled }

enum ShoppingStatus { needed, bought, cancelled }

enum SpaceKind { house, garage, warehouse, storage, sharedOffice, other }

enum SpaceRole { admin, member }

enum ZoneKind {
  kitchen,
  livingRoom,
  bedroom,
  bathroom,
  laundry,
  balcony,
  hallway,
  garageBay,
  storageArea,
  workspace,
  outdoor,
  other,
}

enum SplitMethod { equal, shares, exact }

enum AssignmentMode { fixed, rotation }

enum ProposalStatus { pending, approved, rejected }

enum Recurrence { daily, weekly, monthly }

enum PointsReason { taskDone, onTimeBonus, taskReopened, manualAdjust }

/// Converte o nome Dart (camelCase) no valor do enum Postgres (snake_case).
String toDbEnum(Enum e) =>
    e.name.replaceAllMapped(RegExp(r'[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

T fromDbEnum<T extends Enum>(List<T> values, String db) =>
    values.firstWhere((v) => toDbEnum(v) == db);
