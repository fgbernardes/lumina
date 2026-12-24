import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:lumina/core/i18n/formatters.dart';

void main() {
  group('R-39: auditoria i18n completa (pt-PT)', () {
    test('nenhum texto visível hardcoded fora do ARB em lib/', () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      // Nomes próprios de marca permitidos como literais.
      const allowedBrandLiterals = {'Lumina', 'Luma'};

      final singleLinePatterns = [
        RegExp(r'''Text\(\s*['"]([^'"\n]*[A-Za-zÀ-ÿ]{2,}[^'"\n]*)['"]'''),
        RegExp(
          r'''(?:tooltip|hintText|labelText|helperText|errorText|semanticLabel)\s*:\s*['"]([^'"\n]*[A-Za-zÀ-ÿ]{2,}[^'"\n]*)['"]''',
        ),
      ];
      final multilineTextPattern = RegExp(
        r'''Text\(\s*\n\s*['"]([^'"\n]*[A-Za-zÀ-ÿ]{2,}[^'"\n]*)['"]''',
      );

      final violations = <String>[];

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normPath = entity.path.replaceAll('\\', '/');
        if (normPath.contains('lib/core/i18n/gen/')) continue;

        final content = entity.readAsStringSync();
        final lines = content.split('\n');

        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          final trimmed = line.trim();
          if (trimmed.startsWith('//') || trimmed.startsWith('///')) continue;

          for (final pattern in singleLinePatterns) {
            for (final match in pattern.allMatches(line)) {
              final value = match.group(1)!;
              if (allowedBrandLiterals.contains(value)) continue;
              if (value.contains(r'$') ||
                  value.startsWith('http') ||
                  value.startsWith('/')) {
                continue;
              }
              violations.add('$normPath:${i + 1}: ${match.group(0)}');
            }
          }
        }

        for (final match in multilineTextPattern.allMatches(content)) {
          final value = match.group(1)!;
          if (allowedBrandLiterals.contains(value)) continue;
          if (value.contains(r'$')) continue;
          violations.add('$normPath (multiline): ${match.group(0)!.trim()}');
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Encontradas strings visíveis fora do ARB:\n${violations.join('\n')}',
      );
    });

    test('ARB pt-PT não tem travessões nem termos pt-BR', () {
      final arbFile = File('l10n/app_pt_PT.arb');
      expect(arbFile.existsSync(), isTrue);
      final map =
          jsonDecode(arbFile.readAsStringSync()) as Map<String, dynamic>;

      final ptBrPattern = RegExp(
        r'\b(você|salvar|deletar|usuário|celular|conectar-se)\b',
        caseSensitive: false,
      );
      final dashPattern = RegExp('[\u2014\u2013]');

      final issues = <String>[];
      for (final entry in map.entries) {
        if (entry.key.startsWith('@') || entry.value is! String) continue;
        final text = entry.value as String;
        if (dashPattern.hasMatch(text)) {
          issues.add('Travessão em ${entry.key}: $text');
        }
        if (ptBrPattern.hasMatch(text)) {
          issues.add('Termo pt-BR em ${entry.key}: $text');
        }
      }

      expect(issues, isEmpty, reason: issues.join('\n'));
    });

    test('datas e moedas formatam em pt-PT', () async {
      await initializeDateFormatting('pt_PT');
      final formatted = DateFormat.yMMMMd('pt_PT')
          .format(DateTime(2026, 12, 24));
      expect(formatted.toLowerCase(), contains('dezembro'));
      expect(
        formatEuros(1250).replaceAll(RegExp('[\u00A0\u202F]'), ' '),
        '12,50 €',
      );
    });
  });
}
