import 'package:intl/intl.dart';

import '../../domain/models/enums.dart';
import '../../domain/models/luma.dart';
import '../../domain/models/task.dart';
import 'gen/app_localizations.dart';
import 'gen/app_localizations_pt.dart';

final _euros = NumberFormat.currency(
  locale: 'pt_PT',
  symbol: '€',
  decimalDigits: 2,
);

/// Cêntimos para euros em pt-PT (ex. -1000 → "-10,00 €").
String formatEuros(int cents) => _euros.format(cents / 100);

final _numbered = RegExp(r'^(bedroom|garage_bay|aisle)_(\w+)$');

/// Nome da zona: as chaves `zone.*` dos modelos traduzem-se; null é "Sem zona";
/// nomes escritos pelo utilizador ficam como estão.
String zoneLabel(AppLocalizations t, String? raw) {
  if (raw == null) return t.dashNoZone;
  if (!raw.startsWith('zone.')) return raw;
  final key = raw.substring(5);
  final m = _numbered.firstMatch(key);
  if (m != null) {
    final n = m.group(2)!;
    return switch (m.group(1)) {
      'bedroom' => t.zoneBedroom(n),
      'garage_bay' => t.zoneGarageBay(n),
      _ => t.zoneAisle(n.toUpperCase()),
    };
  }
  return switch (key) {
    'bathroom' => t.zoneBathroom,
    'hallway' => t.zoneHallway,
    'kitchen' => t.zoneKitchen,
    'laundry' => t.zoneLaundry,
    'living_room' => t.zoneLivingRoom,
    'office' => t.zoneOffice,
    'receiving' => t.zoneReceiving,
    'restroom' => t.zoneRestroom,
    'shelving' => t.zoneShelving,
    'workbench' => t.zoneWorkbench,
    'balcony' => t.zoneBalcony,
    'outdoor' => t.zoneOutdoor,
    'storage_area' => t.zoneStorageArea,
    'workspace' => t.zoneWorkspace,
    'other' => t.zoneOther,
    _ => raw,
  };
}

/// Nome de um modelo de planta (`template.*`).
String templateLabel(AppLocalizations t, String nameKey) => switch (nameKey) {
  'template.t2_apartment' => t.templateT2Apartment,
  'template.garage' => t.templateGarage,
  'template.warehouse' => t.templateWarehouse,
  _ => nameKey,
};

/// Tipo de zona, para o seletor de edição.
String zoneKindLabel(AppLocalizations t, ZoneKind kind) => switch (kind) {
  ZoneKind.kitchen => t.zoneKindKitchen,
  ZoneKind.livingRoom => t.zoneKindLivingRoom,
  ZoneKind.bedroom => t.zoneKindBedroom,
  ZoneKind.bathroom => t.zoneKindBathroom,
  ZoneKind.laundry => t.zoneKindLaundry,
  ZoneKind.balcony => t.zoneKindBalcony,
  ZoneKind.hallway => t.zoneKindHallway,
  ZoneKind.garageBay => t.zoneKindGarageBay,
  ZoneKind.storageArea => t.zoneKindStorageArea,
  ZoneKind.workspace => t.zoneKindWorkspace,
  ZoneKind.outdoor => t.zoneKindOutdoor,
  ZoneKind.other => t.zoneKindOther,
};

/// Data curta em pt-PT (ex. 3/11/2026). Sem DateFormat, para não
/// depender de initializeDateFormatting nos testes de unidade.
String formatDay(DateTime d) =>
    '${d.day}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Só o dia civil, no calendário local, para `date` do Postgres.
String formatIsoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Interpreta `YYYY-MM-DD` como data local (evita atrasar um dia em UTC+).
/// Uma data inválida lança `FormatException`, sem incluir o valor recebido.
DateTime parseIsoDate(String raw) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(raw);
  if (match == null) {
    throw FormatException(AppLocalizationsPtPt().errorInvalidData);
  }
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  if (year < 1 ||
      year > 9999 ||
      month < 1 ||
      month > 12 ||
      day < 1 ||
      day > 31) {
    throw FormatException(AppLocalizationsPtPt().errorInvalidData);
  }
  final dt = DateTime(year, month, day);
  if (dt.year != year || dt.month != month || dt.day != day) {
    throw FormatException(AppLocalizationsPtPt().errorInvalidData);
  }
  return dt;
}

/// Teto de despesas e acertos em cêntimos (1 000 000 EUR, decisão 17 / V1).
const int maxExpenseAmountCents = 100000000;

final _shareWeightRe = RegExp(r'^\d{1,6}([.,]\d{1,2})?$');

/// Euros escritos pelo utilizador (12,50 ou 12.50) para cêntimos.
/// Devolve null se estiver vazio, não for um número, tiver mais de duas
/// casas decimais, não for maior que zero ou ultrapassar 1 000 000 EUR (V1).
int? parseEurosToCents(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  final euroCount = '€'.allMatches(s).length;
  if (euroCount > 1) return null;
  if (euroCount == 1) {
    if (!s.endsWith('€')) return null;
    s = s.substring(0, s.length - 1).trimRight();
  }
  s = s.replaceAll(RegExp(r'[\s\u00A0\u202F]'), '');
  if (s.isEmpty) return null;
  if (s.contains(',') && s.contains('.')) {
    final lastComma = s.lastIndexOf(',');
    final lastDot = s.lastIndexOf('.');
    final decimalSep = lastComma > lastDot ? ',' : '.';
    final thousandSep = decimalSep == ',' ? '.' : ',';
    final decimalIndex = s.lastIndexOf(decimalSep);
    final integerPart = s.substring(0, decimalIndex);
    final fracPart = s.substring(decimalIndex + 1);
    if (!RegExp(r'^\d{0,2}$').hasMatch(fracPart)) return null;
    if (integerPart.isEmpty ||
        integerPart.startsWith(thousandSep) ||
        integerPart.endsWith(thousandSep) ||
        integerPart.contains('$thousandSep$thousandSep')) {
      return null;
    }
    final groups = integerPart.split(thousandSep);
    if (groups.isEmpty || !RegExp(r'^\d{1,3}$').hasMatch(groups.first)) {
      return null;
    }
    for (var i = 1; i < groups.length; i++) {
      if (!RegExp(r'^\d{3}$').hasMatch(groups[i])) return null;
    }
    if (decimalSep == ',') {
      s = '${integerPart.replaceAll('.', '')}.$fracPart';
    } else {
      s = '${integerPart.replaceAll(',', '')}.$fracPart';
    }
  } else if (s.contains(',')) {
    s = s.replaceAll(',', '.');
  }
  final parts = s.split('.');
  if (parts.length > 2) return null;
  final whole = parts[0];
  final frac = parts.length == 2 ? parts[1] : '';
  if (frac.length > 2) return null;
  if (whole.isEmpty || !RegExp(r'^\d+$').hasMatch(whole)) return null;
  if (frac.isNotEmpty && !RegExp(r'^\d+$').hasMatch(frac)) return null;
  final wholeVal = int.tryParse(whole);
  if (wholeVal == null || wholeVal > maxExpenseAmountCents ~/ 100) {
    return null;
  }
  final cents = wholeVal * 100 + int.parse(frac.padRight(2, '0'));
  if (cents <= 0 || cents > maxExpenseAmountCents) return null;
  return cents;
}

/// Peso de um participante no rateio por quotas (S6).
/// Aceita vírgula ou ponto, entre 0,01 e 999999,99 com até 2 casas decimais.
num? parseShareWeight(String raw) {
  final s = raw.trim();
  if (!_shareWeightRe.hasMatch(s)) return null;
  final n = num.tryParse(s.replaceAll(',', '.'));
  if (n == null || !n.isFinite || n < 0.01 || n > 999999.99) return null;
  return n;
}

/// Linha da lista: zona, prazo e, se estiver feita, se já foi confirmada.
String taskDetailsLine(
  AppLocalizations t,
  Task task, {
  String? zoneName,
  String? assigneeName,
  DateTime? now,
}) {
  final parts = <String>[];
  if (zoneName != null && zoneName.isNotEmpty) {
    parts.add(zoneLabel(t, zoneName));
  }
  if (assigneeName != null && assigneeName.isNotEmpty) {
    parts.add(assigneeName);
  }
  if (task.dueAt != null) {
    final day = formatDay(task.dueAt!);
    parts.add(
      isTaskOverdue(task, now ?? DateTime.now())
          ? t.tasksDueOverdue(day)
          : t.tasksDueUntil(day),
    );
  }
  if (task.status == TaskStatus.done) {
    parts.add(task.isVerified ? t.tasksVerified : t.tasksPendingVerify);
  }
  return parts.join(' · ');
}

String proposalStatusLabel(AppLocalizations t, ProposalStatus status) =>
    switch (status) {
      ProposalStatus.pending => t.lumaStatusPending,
      ProposalStatus.approved => t.lumaStatusApproved,
      ProposalStatus.rejected => t.lumaStatusRejected,
    };

String recurrenceLabel(AppLocalizations t, Recurrence recurrence) =>
    switch (recurrence) {
      Recurrence.daily => t.lumaRecurrenceDaily,
      Recurrence.weekly => t.lumaRecurrenceWeekly,
      Recurrence.monthly => t.lumaRecurrenceMonthly,
    };

String assignmentModeLabel(AppLocalizations t, AssignmentMode mode) =>
    switch (mode) {
      AssignmentMode.fixed => t.lumaModeFixed,
      AssignmentMode.rotation => t.lumaModeRotation,
    };

String lumaReasonLabel(AppLocalizations t, String? reason) => switch (reason) {
  'fixa' => t.lumaReasonFixed,
  'rotação' => t.lumaReasonRotation,
  null || '' => '',
  _ => reason,
};

String weekdayLabel(AppLocalizations t, int day) => switch (day) {
  1 => t.lumaWeekday1,
  2 => t.lumaWeekday2,
  3 => t.lumaWeekday3,
  4 => t.lumaWeekday4,
  5 => t.lumaWeekday5,
  6 => t.lumaWeekday6,
  7 => t.lumaWeekday7,
  _ => '$day',
};

String proposalPeriodLine(AppLocalizations t, DateTime start, DateTime end) =>
    t.lumaPeriodRange(formatDay(start), formatDay(end));

/// Linha de um item da proposta: título, pessoa, prazo e motivo.
String proposalItemLine(
  AppLocalizations t, {
  required LumaProposalItem item,
  String? assigneeName,
}) {
  final parts = <String>[
    if (item.ruleTitle != null && item.ruleTitle!.isNotEmpty) item.ruleTitle!,
    if (assigneeName != null && assigneeName.isNotEmpty) assigneeName,
    formatDay(item.dueAt),
    if (lumaReasonLabel(t, item.reason).isNotEmpty)
      lumaReasonLabel(t, item.reason),
  ];
  return parts.join(' · ');
}
