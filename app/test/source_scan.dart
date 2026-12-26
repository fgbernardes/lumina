/// Leitura simples de código Dart, para os testes que auditam `lib/`.
library;

import 'dart:io';

/// Ficheiros Dart de `lib/`, sem os gerados pelo `gen-l10n`.
Iterable<({String path, String source})> libSources() sync* {
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final path = entity.path.replaceAll('\\', '/');
    if (path.contains('lib/core/i18n/gen/')) continue;
    yield (path: path, source: entity.readAsStringSync());
  }
}

int lineAt(String source, int offset) =>
    '\n'.allMatches(source.substring(0, offset)).length + 1;

/// Texto literal, sem as interpolações, e a posição da aspa que o abre.
typedef Literal = ({int start, String text});

/// Devolve [source] só com código (comentários e textos trocados por espaços,
/// com as mesmas posições) e a lista dos textos literais.
({String code, List<Literal> literals}) scanDart(String source) {
  final code = source.split('');
  final literals = <Literal>[];
  void blank(int from, int to) {
    for (var k = from; k < to; k++) {
      if (code[k] != '\n') code[k] = ' ';
    }
  }

  late int Function(int i, {required bool nested}) scanCode;

  int scanString(int i, {required bool raw}) {
    final start = i;
    final q = source[i];
    final quote = source.startsWith(q * 3, i) ? q * 3 : q;
    i += quote.length;
    final text = StringBuffer();
    var from = start;
    while (i < source.length && !source.startsWith(quote, i)) {
      if (!raw && source[i] == r'\') {
        text.write(' ');
        i += 2;
      } else if (!raw && source.startsWith(r'${', i)) {
        blank(from, i + 2);
        text.write(' ');
        i = scanCode(i + 2, nested: true);
        from = i;
      } else if (!raw && source[i] == r'$') {
        i++;
        while (i < source.length && RegExp(r'\w').hasMatch(source[i])) {
          i++;
        }
        text.write(' ');
      } else {
        text.write(source[i]);
        i++;
      }
    }
    i += quote.length;
    blank(from, i);
    literals.add((start: start, text: text.toString()));
    return i;
  }

  scanCode = (i, {required nested}) {
    var depth = 0;
    while (i < source.length) {
      final c = source[i];
      if (source.startsWith('//', i)) {
        final end = source.indexOf('\n', i);
        final to = end == -1 ? source.length : end;
        blank(i, to);
        i = to;
      } else if (source.startsWith('/*', i)) {
        final end = source.indexOf('*/', i);
        final to = end == -1 ? source.length : end + 2;
        blank(i, to);
        i = to;
      } else if (c == "'" || c == '"') {
        final raw =
            i > 0 &&
            source[i - 1] == 'r' &&
            (i < 2 || !RegExp(r'\w').hasMatch(source[i - 2]));
        i = scanString(i, raw: raw);
      } else {
        if (nested && c == '{') depth++;
        if (nested && c == '}') {
          if (depth == 0) {
            code[i] = ' ';
            return i + 1;
          }
          depth--;
        }
        i++;
      }
    }
    return i;
  };
  scanCode(0, nested: false);
  return (code: code.join(), literals: literals);
}

/// `IconButton` sem `tooltip:` nos seus próprios argumentos. Um tooltip de um
/// widget lá dentro, ou do botão seguinte, não conta.
List<int> iconButtonsWithoutTooltip(String source) {
  final code = scanDart(source).code;
  final missing = <int>[];
  for (final m in RegExp(
    r'\bIconButton(\.(?!styleFrom)\w+)?\(',
  ).allMatches(code)) {
    var depth = 1;
    var i = m.end;
    final own = StringBuffer();
    while (i < code.length && depth > 0) {
      final c = code[i];
      if ('([{'.contains(c)) depth++;
      if (')]}'.contains(c)) depth--;
      if (depth == 1) own.write(c);
      i++;
    }
    if (!RegExp(r'\btooltip\s*:').hasMatch(own.toString())) {
      missing.add(lineAt(source, m.start));
    }
  }
  return missing;
}

final _import = RegExp(r'^\s*(import|export|part)\b');
final _phrase = RegExp(r'[A-Za-zÀ-ÿ]{2,}[,.:;!?]?\s+[A-Za-zÀ-ÿ]');
final _accent = RegExp('[À-ÿ]');
final _capitalised = RegExp(r'^\s*[A-ZÀ-Þ][a-zà-ÿ]+[.!?…]?\s*$');
final _wordBesideValue = RegExp(r'^\s+[a-zà-ÿ]{2,}|[a-zà-ÿ]{2,}\s+$');

/// Textos que parecem escritos para uma pessoa ler: frases, palavras com
/// acento, uma palavra com maiúscula ou uma palavra ao lado de um valor.
List<({int line, String text})> readableLiterals(String source) {
  final lines = source.split('\n');
  return [
    for (final l in scanDart(source).literals)
      if (!_import.hasMatch(lines[lineAt(source, l.start) - 1]) &&
          (_phrase.hasMatch(l.text) ||
              _accent.hasMatch(l.text) ||
              _capitalised.hasMatch(l.text) ||
              _wordBesideValue.hasMatch(l.text)))
        (line: lineAt(source, l.start), text: l.text.trim()),
  ];
}
