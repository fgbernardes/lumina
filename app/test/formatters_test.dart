import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/luma.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';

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
    expect(zoneLabel(t, null), 'Sem divisão');
    expect(zoneLabel(t, 'zone.kitchen'), 'Cozinha');
    expect(zoneLabel(t, 'zone.bathroom'), 'Casa de banho');
    expect(zoneLabel(t, 'zone.bedroom_2'), 'Quarto 2');
    expect(zoneLabel(t, 'zone.garage_bay_1'), 'Lugar 1');
    expect(zoneLabel(t, 'zone.aisle_a'), 'Corredor A');
    expect(zoneLabel(t, 'zone.desconhecida'), 'zone.desconhecida');
    expect(zoneLabel(t, 'Sótão'), 'Sótão');
  });

  test('parseEurosToCents aceita pt-PT e rejeita inválidos', () {
    expect(parseEurosToCents('12,50'), 1250);
    expect(parseEurosToCents('12.50'), 1250);
    expect(parseEurosToCents('10'), 1000);
    expect(parseEurosToCents('0,05'), 5);
    expect(parseEurosToCents('1.234,56'), 123456);
    expect(parseEurosToCents('1,234.56'), 123456);
    expect(parseEurosToCents('  8,5 '), 850);
    expect(parseEurosToCents('0'), isNull);
    expect(parseEurosToCents('0,00'), isNull);
    expect(parseEurosToCents(''), isNull);
    expect(parseEurosToCents('abc'), isNull);
    expect(parseEurosToCents('-3,00'), isNull);
    expect(parseEurosToCents('12,501'), isNull);
    // V1: teto de 100000000 cêntimos (1 000 000 EUR)
    expect(parseEurosToCents('1000000'), 100000000);
    expect(parseEurosToCents('1 000 000,00'), 100000000);
    expect(parseEurosToCents('1000000,01'), isNull);
    expect(parseEurosToCents('99999999999999999999'), isNull);
  });

  test('parseShareWeight (S6) e datas ISO locais', () {
    expect(parseShareWeight('1'), 1);
    expect(parseShareWeight('1,5'), 1.5);
    expect(parseShareWeight('1,25'), 1.25);
    expect(parseShareWeight('2.25'), 2.25);
    expect(parseShareWeight('0,01'), 0.01);
    expect(parseShareWeight('999999,99'), 999999.99);
    expect(parseShareWeight('0'), isNull);
    expect(parseShareWeight('0,00'), isNull);
    expect(parseShareWeight('0.001'), isNull);
    expect(parseShareWeight('1,005'), isNull);
    expect(parseShareWeight('1000000'), isNull);
    expect(parseShareWeight('NaN'), isNull);
    expect(parseShareWeight('Infinity'), isNull);
    expect(parseShareWeight('-1'), isNull);
    expect(parseShareWeight(''), isNull);
    final d = parseIsoDate('2026-11-03');
    expect(d, DateTime(2026, 11, 3));
    expect(formatIsoDate(d), '2026-11-03');
    expect(formatDay(d), '3/11/2026');
  });

  test('rótulos da Luma e linha do item', () {
    expect(proposalStatusLabel(t, ProposalStatus.pending), 'Pendente');
    expect(recurrenceLabel(t, Recurrence.monthly), 'Todos os meses (dia 1)');
    expect(assignmentModeLabel(t, AssignmentMode.rotation), 'Rotação');
    expect(lumaReasonLabel(t, 'fixa'), 'Responsável fixo');
    expect(lumaReasonLabel(t, 'rotação'), 'Rotação');
    expect(weekdayLabel(t, 1), 'Segunda');
    expect(
      proposalPeriodLine(t, DateTime(2026, 11, 30), DateTime(2026, 12, 6)),
      '30/11/2026 a 6/12/2026',
    );
    final line = proposalItemLine(
      t,
      item: LumaProposalItem(
        id: 'i1',
        proposalId: 'p1',
        ruleId: 'r1',
        ruleTitle: 'Regar',
        assigneeId: 'u2',
        dueAt: DateTime(2026, 11, 30, 20),
        reason: 'rotação',
      ),
      assigneeName: 'Ana',
    );
    expect(line, 'Regar · Ana · 30/11/2026 · Rotação');
  });
}
