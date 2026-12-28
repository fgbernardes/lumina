/// Repositórios de faz de conta da manutenção, da carga e das sugestões. À
/// partida, não há nada para manter nem para sugerir.
library;

import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/data/repositories/fairness_repository.dart';
import 'package:lumina/data/repositories/maintenance_repository.dart';
import 'package:lumina/data/repositories/shopping_suggestions_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/fairness.dart';
import 'package:lumina/domain/models/maintenance.dart';
import 'package:lumina/domain/models/shopping_suggestion.dart';

import 'space_life_fakes.dart';

/// Os 12 modelos da migração 0050, pela mesma ordem.
final maintenanceTemplates = [
  for (final (key, kind, months) in [
    ('hood_filters', SpaceKind.house, 3),
    ('boiler', SpaceKind.house, 12),
    ('smoke_detector', SpaceKind.house, 6),
    ('sealing', SpaceKind.house, 12),
    ('tyre_pressure', SpaceKind.garage, 1),
    ('car_service', SpaceKind.garage, 12),
    ('garage_door', SpaceKind.garage, 6),
    ('car_battery', SpaceKind.garage, 6),
    ('fire_extinguishers', SpaceKind.warehouse, 12),
    ('shelving', SpaceKind.warehouse, 6),
    ('expiry_dates', SpaceKind.warehouse, 1),
    ('pest_control', SpaceKind.warehouse, 3),
  ])
    MaintenanceTemplate(
      key: key,
      spaceKind: kind,
      everyCount: months,
      everyUnit: MaintenanceUnit.month,
    ),
];

class FakeMaintenance with Fails implements MaintenanceRepository {
  FakeMaintenance({
    List<MaintenanceItem> items = const [],
    List<MaintenanceProposal> proposals = const [],
  }) : items = [...items],
       proposals = [...proposals];

  final List<MaintenanceItem> items;
  final List<MaintenanceProposal> proposals;
  final calls = <String>[];

  @override
  Future<MaintenanceBoard> forSpace(String spaceId) async {
    await reading();
    return MaintenanceBoard(items: [...items], proposals: [...proposals]);
  }

  @override
  Future<List<MaintenanceTemplate>> catalog() async {
    await reading();
    return maintenanceTemplates;
  }

  MaintenanceItem _item(String id, MaintenanceDraft d) => MaintenanceItem(
    id: id,
    title: d.title.trim(),
    points: d.points,
    everyCount: d.everyCount,
    everyUnit: d.everyUnit,
    templateKey: d.templateKey,
    zoneId: d.zoneId,
    lastDoneOn: d.lastDoneOn,
    nextDueOn: d.lastDoneOn ?? DateTime(2026, 12, 27),
    active: d.active,
  );

  @override
  Future<void> create(String spaceId, MaintenanceDraft draft) async {
    calls.add(
      'create:$spaceId:${draft.templateKey}:${draft.title.trim()}:'
      '${draft.everyCount} ${draft.everyUnit.name}',
    );
    writing();
    items.add(_item('m${items.length + 1}', draft));
  }

  @override
  Future<void> update(String itemId, MaintenanceDraft draft) async {
    calls.add('update:$itemId');
    writing();
    items[items.indexWhere((i) => i.id == itemId)] = _item(itemId, draft);
  }

  @override
  Future<void> remove(String itemId) async {
    calls.add('remove:$itemId');
    writing();
    items.removeWhere((i) => i.id == itemId);
  }

  @override
  Future<void> accept(String proposalId, {String? assigneeId}) async {
    calls.add('accept:$proposalId:$assigneeId');
    writing();
    proposals.removeWhere((p) => p.id == proposalId);
  }

  @override
  Future<void> skip(String proposalId, {DateTime? next}) async {
    calls.add('skip:$proposalId:${next == null ? null : formatIsoDate(next)}');
    writing();
    proposals.removeWhere((p) => p.id == proposalId);
  }
}

class FakeFairness with Fails implements FairnessRepository {
  FakeFairness([this.fairness = const Fairness()]);

  Fairness fairness;
  final saved = <Availability>[];

  @override
  Future<Fairness> forSpace(String spaceId) async {
    await reading();
    return fairness;
  }

  @override
  Future<void> saveAvailability(
    String spaceId,
    Availability availability,
  ) async {
    writing();
    saved.add(availability);
    fairness = Fairness(
      availability: availability,
      workloads: fairness.workloads,
    );
  }
}

class FakeSuggestions with Fails implements ShoppingSuggestionsRepository {
  FakeSuggestions([List<ShoppingSuggestion> suggestions = const []])
    : suggestions = [...suggestions];

  final List<ShoppingSuggestion> suggestions;
  final muted = <String>{};
  int reads = 0;

  @override
  Future<List<ShoppingSuggestion>> forSpace(String spaceId) async {
    reads++;
    await reading();
    return [
      for (final s in suggestions)
        if (!muted.contains(s.name)) s,
    ];
  }

  @override
  Future<void> mute(String spaceId, String name) async {
    writing();
    muted.add(name);
  }

  @override
  Future<void> unmute(String spaceId, String name) async {
    writing();
    muted.remove(name);
  }
}
