import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:lumina/core/i18n/formatters.dart';

import 'source_scan.dart';

void main() {
  group('R-39: auditoria i18n completa (pt-PT)', () {
    test('nenhum texto visível hardcoded fora do ARB em lib/', () {
      const brands = {'Lumina', 'Luma'};
      // Textos que não passam pelo ARB de propósito, ficheiro a ficheiro.
      const allowed = <String, Set<String>>{
        // Só aparecem se as traduções não tiverem chegado a carregar.
        'lib/core/errors/error_screen.dart': {
          'Algo correu mal',
          'Ocorreu um erro inesperado. Tenta outra vez.',
          'Tentar outra vez',
        },
        // Valor que a base de dados grava em `reason`, traduzido a seguir.
        'lib/core/i18n/formatters.dart': {'rotação'},
        // Nomes das fontes.
        'lib/core/theme/lumina_tokens.dart': {'Nunito', 'Inter'},
        // Letras com acento que a procura do catálogo troca pelas simples.
        'lib/domain/models/zone_decoration.dart': {'áàâãäéèêëíìîïóòôõöúùûüçñ'},
        // Pedaços de erros do servidor, só para os reconhecer.
        'lib/features/members/members_screen.dart': {
          'pelo menos um admin',
          'último admin',
        },
      };

      final violations = <String>[];
      for (final (:path, :source) in libSources()) {
        // `data/` só tem consultas e exceções internas, e o friendly_error
        // compara mensagens do servidor: nenhum deles escreve no ecrã.
        if (path.startsWith('lib/data/') ||
            path == 'lib/core/errors/friendly_error.dart') {
          continue;
        }
        for (final l in readableLiterals(source)) {
          if (brands.contains(l.text)) continue;
          if (allowed[path]?.contains(l.text) ?? false) continue;
          violations.add('$path:${l.line}: ${l.text}');
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Encontradas strings visíveis fora do ARB:\n${violations.join('\n')}',
      );
    });

    test('a auditoria apanha interpolações, escolhas e várias linhas', () {
      List<String> found(String code) => [
        for (final l in readableLiterals(code)) l.text,
      ];
      expect(found(r"label: '${a['x']} em atraso',"), ['em atraso']);
      expect(found(r"label: ok ? 'Comprado' : 'Falta',"), [
        'Comprado',
        'Falta',
      ]);
      expect(found("message:\n    'Confirma a compra.',"), [
        'Confirma a compra.',
      ]);
      expect(found("// 'Texto num comentário'\nKey('task-create')"), isEmpty);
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

    test('não há travessões nos ARB nem em lib/, comentários incluídos', () {
      final dash = RegExp(r'[\u2013\u2014]|\\u201[34]');
      final files = [
        for (final entity in Directory('l10n').listSync())
          if (entity is File && entity.path.endsWith('.arb'))
            (path: entity.path, source: entity.readAsStringSync()),
        ...libSources(),
      ];
      expect(files.length, greaterThan(100));
      expect([
        for (final (:path, :source) in files)
          for (final match in dash.allMatches(source))
            '$path:${lineAt(source, match.start)}',
      ], isEmpty);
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
