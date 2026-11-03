import 'package:intl/intl.dart';

import 'gen/app_localizations.dart';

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
    _ => raw,
  };
}
