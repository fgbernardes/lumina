import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/formatters.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';

void main() {
  group('parseIsoDate', () {
    test('aceita datas válidas e devolve meia-noite local', () {
      final d = parseIsoDate('2026-12-29');
      expect(d.year, 2026);
      expect(d.month, 12);
      expect(d.day, 29);
      expect(d.hour, 0);
      expect(d.minute, 0);
      expect(d.second, 0);
      expect(parseIsoDate('2028-02-29').day, 29);
      expect(parseIsoDate('2000-02-29').day, 29);
      expect(parseIsoDate('0001-01-01').year, 1);
      expect(parseIsoDate('9999-12-31').year, 9999);
    });

    test('rejeita datas inexistentes no calendário', () {
      expect(() => parseIsoDate('2027-02-31'), throwsFormatException);
      expect(() => parseIsoDate('2026-02-30'), throwsFormatException);
      expect(() => parseIsoDate('1900-02-29'), throwsFormatException);
      expect(() => parseIsoDate('2100-02-29'), throwsFormatException);
      expect(() => parseIsoDate('2026-13-01'), throwsFormatException);
      expect(() => parseIsoDate('2026-00-01'), throwsFormatException);
      expect(() => parseIsoDate('2026-01-00'), throwsFormatException);
      expect(() => parseIsoDate('2026-01-32'), throwsFormatException);
    });

    test('rejeita formatos que não são exatamente YYYY-MM-DD', () {
      expect(() => parseIsoDate('2026-1-01'), throwsFormatException);
      expect(() => parseIsoDate('2026-01-1'), throwsFormatException);
      expect(() => parseIsoDate('26-01-01'), throwsFormatException);
      expect(() => parseIsoDate('2026-01-01 '), throwsFormatException);
      expect(() => parseIsoDate(' 2026-01-01'), throwsFormatException);
      expect(() => parseIsoDate('2026/01/01'), throwsFormatException);
      expect(() => parseIsoDate('2026-01-01T00'), throwsFormatException);
      expect(() => parseIsoDate('2026-01-01-01'), throwsFormatException);
      expect(() => parseIsoDate('-2026-01-01'), throwsFormatException);
      expect(() => parseIsoDate('+2026-01-01'), throwsFormatException);
      expect(() => parseIsoDate('0x7ea-01-01'), throwsFormatException);
      expect(() => parseIsoDate('2026-0A-01'), throwsFormatException);
      expect(() => parseIsoDate(''), throwsFormatException);
    });
  });

  group('parseEurosToCents', () {
    test('valores válidos continuam a funcionar', () {
      expect(parseEurosToCents('12,50'), 1250);
      expect(parseEurosToCents('12.50'), 1250);
      expect(parseEurosToCents('1.234,56'), 123456);
      expect(parseEurosToCents('1,234.56'), 123456);
      expect(parseEurosToCents('1234'), 123400);
      expect(parseEurosToCents('0,01'), 1);
      expect(parseEurosToCents('1000000'), 100000000);
      expect(parseEurosToCents('1000000,00'), 100000000);
    });

    test('aceita um único € no fim, com ou sem espaços', () {
      expect(parseEurosToCents('12,50 €'), 1250);
      expect(parseEurosToCents('12,50€'), 1250);
      expect(parseEurosToCents('12.50 €'), 1250);
      expect(parseEurosToCents('1.234,56 €'), 123456);
      expect(parseEurosToCents('1,234.56€'), 123456);
      expect(parseEurosToCents('  12,50  €  '), 1250);
    });

    test('rejeita € sozinho, repetido ou no meio', () {
      expect(parseEurosToCents('€'), isNull);
      expect(parseEurosToCents(' € '), isNull);
      expect(parseEurosToCents('12,50 €€'), isNull);
      expect(parseEurosToCents('12€,50'), isNull);
      expect(parseEurosToCents('€12,50'), isNull);
      expect(parseEurosToCents('12,50 € extra'), isNull);
      expect(parseEurosToCents('12 € 50'), isNull);
    });

    test(
      'rejeita grupos de milhares mal formados quando há dois separadores',
      () {
        expect(parseEurosToCents('1.2,50'), isNull);
        expect(parseEurosToCents('1..234,50'), isNull);
        expect(parseEurosToCents('.234,50'), isNull);
        expect(parseEurosToCents('1.234.56,78'), isNull);
        expect(parseEurosToCents('12.3,45'), isNull);
        expect(parseEurosToCents('1,23.456'), isNull);
        expect(parseEurosToCents('1.234.567.8,90'), isNull);
      },
    );

    test('aceita grupos de milhares corretos', () {
      expect(parseEurosToCents('1.234,56'), 123456);
      expect(parseEurosToCents('12.345,67'), 1234567);
      expect(parseEurosToCents('123.456,78'), 12345678);
      expect(parseEurosToCents('1.234.567,89'), isNull);
      expect(parseEurosToCents('1.000.000,00'), 100000000);
      expect(parseEurosToCents('1,000,000.00'), 100000000);
      expect(parseEurosToCents('1,234.56'), 123456);
      expect(parseEurosToCents('12,345.67'), 1234567);
    });

    test('rejeita os casos inválidos de sempre', () {
      expect(parseEurosToCents(''), isNull);
      expect(parseEurosToCents('0'), isNull);
      expect(parseEurosToCents('0,00'), isNull);
      expect(parseEurosToCents('-12,50'), isNull);
      expect(parseEurosToCents('12,501'), isNull);
      expect(parseEurosToCents('12.50.1'), isNull);
      expect(parseEurosToCents('1000001'), isNull);
      expect(parseEurosToCents('abc'), isNull);
    });
  });

  group('regressões', () {
    test('percorre todos os dias de 2000, 2028, 1900 e 2100', () {
      for (final year in [1900, 2000, 2027, 2028, 2100]) {
        for (var month = 1; month <= 12; month++) {
          final last = DateTime.utc(year, month + 1, 0).day;
          for (var day = 1; day <= 31; day++) {
            final text =
                formatIsoDate(DateTime.utc(year, month, 1)).substring(0, 8) +
                day.toString().padLeft(2, '0');
            if (day <= last) {
              final d = parseIsoDate(text);
              expect(d, DateTime(year, month, day), reason: text);
              expect(d.isUtc, isFalse, reason: text);
            } else {
              expect(
                () => parseIsoDate(text),
                throwsFormatException,
                reason: text,
              );
            }
          }
        }
      }
    });

    test('datas inválidas dão sempre o mesmo erro sem repetir o valor', () {
      const invalid = [
        '',
        '2026',
        '2026-01',
        '2026--01',
        '0000-01-01',
        '0000-02-29',
        '102026-01-01',
        '2026-001-01',
        '2026-01-001',
        '2026-01-01-',
        '2026-01-01\n',
        '2026-01-01\r\n',
        '2026-01-01\t',
        '\u00A02026-01-01',
        '2026-+1-01',
        '2026-01-+1',
        '2026-0x1-01',
        '2026-01-0x1',
        '２０２６-01-01',
        '2026-01-01T00:00:00',
        '2027-02-29',
        '2028-04-31',
        '2028-13-01',
      ];
      for (final value in invalid) {
        expect(
          () => parseIsoDate(value),
          throwsA(
            isA<FormatException>()
                .having(
                  (e) => e.message,
                  'mensagem',
                  AppLocalizationsPtPt().errorInvalidData,
                )
                .having((e) => e.source, 'origem', isNull),
          ),
          reason: value,
        );
      }
    });

    test('lê os valores em euros tal como a app os escreve', () {
      for (final cents in [1, 5, 99, 100, 1250, 123456, 100000000]) {
        expect(parseEurosToCents(formatEuros(cents)), cents);
      }
      expect(parseEurosToCents('12,50\u00A0€'), 1250);
      expect(parseEurosToCents('12,50\u202F€'), 1250);
      expect(parseEurosToCents('\u00A012,50\u00A0€\u202F'), 1250);
      expect(parseEurosToCents('1 000,50 €'), 100050);
      expect(parseEurosToCents('0,01€'), 1);
      expect(parseEurosToCents('1.000.000,00 €'), 100000000);
    });

    test('continua a recusar valores inválidos terminados em €', () {
      for (final value in [
        '',
        '\u00A0€\u202F',
        '12 € €',
        '€ 12 €',
        '€12,50€',
        '0 €',
        '-3,00 €',
        '+3,00 €',
        '12,501 €',
        '1.000.000,01 €',
        '99999999999999999999 €',
        'abc €',
        '12 EUR',
      ]) {
        expect(parseEurosToCents(value), isNull, reason: value);
      }
    });

    test('recusa separadores de milhares mal escritos nos dois formatos', () {
      for (final value in [
        '1.2,50',
        '1..234,50',
        '.234,50',
        '1234.567,89',
        '1.2345,00',
        '1.234.,50',
        '1.234,5,6',
        '1,234.5.6',
        '1,23.45',
        '1,,234.50',
        ',234.50',
        '1234,567.89',
        '1.234.5,00',
        '-1.234,56',
        '+1.234,56',
        'a.234,56',
        '1.2,50 €',
      ]) {
        expect(parseEurosToCents(value), isNull, reason: value);
      }
    });

    test('mantém as restantes regras dos valores em euros', () {
      expect(parseEurosToCents('1.234,'), 123400);
      expect(parseEurosToCents('1,234.'), 123400);
      expect(parseEurosToCents('12,'), 1200);
      expect(parseEurosToCents('1.234,5'), 123450);
      expect(parseEurosToCents('1,234.5'), 123450);
      expect(parseEurosToCents('0.000,01'), 1);
      expect(parseEurosToCents('1.234'), isNull);
      expect(parseEurosToCents('1,234'), isNull);
      expect(parseEurosToCents('1.234,567'), isNull);
      expect(parseEurosToCents('0.000,00'), isNull);
      expect(parseEurosToCents('1 000 000,00'), 100000000);
    });
  });
}
