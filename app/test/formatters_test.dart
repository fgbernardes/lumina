import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/data/repositories/member_names_repository.dart';

void main() {
  final t = AppLocalizationsPtPt();

  test('formatEuros em pt-PT', () {
    String norm(String s) => s.replaceAll(RegExp('[\u00A0\u202F]'), ' ');
    expect(norm(formatEuros(0)), '0,00 €');
    expect(norm(formatEuros(-1000)), '-10,00 €');
    expect(norm(formatEuros(123456)), '1 234,56 €');
    expect(norm(formatEuros(5)), '0,05 €');
  });

  test('zoneLabel traduz chaves, numera e mantém nomes livres', () {
    expect(zoneLabel(t, null), 'Sem zona');
    expect(zoneLabel(t, 'zone.kitchen'), 'Cozinha');
    expect(zoneLabel(t, 'zone.bathroom'), 'Casa de banho');
    expect(zoneLabel(t, 'zone.bedroom_2'), 'Quarto 2');
    expect(zoneLabel(t, 'zone.garage_bay_1'), 'Lugar 1');
    expect(zoneLabel(t, 'zone.aisle_a'), 'Corredor A');
    expect(zoneLabel(t, 'zone.desconhecida'), 'zone.desconhecida');
    expect(zoneLabel(t, 'Sótão'), 'Sótão');
  });

  test('namesFromRows', () {
    expect(
      namesFromRows([
        {'id': 'u1', 'display_name': 'Filipe'},
        {'id': 'u2', 'display_name': 'Ana'},
      ]),
      {'u1': 'Filipe', 'u2': 'Ana'},
    );
  });
}
