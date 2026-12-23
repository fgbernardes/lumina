import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/theme/lumina_theme.dart';
import 'package:lumina/core/theme/lumina_tokens.dart';

double _channel(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double relativeLuminance(Color color) {
  final r = _channel(color.r);
  final g = _channel(color.g);
  final b = _channel(color.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double contrastRatio(Color fg, Color bg) {
  final l1 = relativeLuminance(fg);
  final l2 = relativeLuminance(bg);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('WCAG 2.2 AA contrast audit (ADR-034)', () {
    test('tema claro cumpre >= 4.5:1 em todos os pares de texto', () {
      final scheme = LuminaTheme.light().colorScheme;
      final pairs = <String, (Color, Color)>{
        'onPrimary / primary (branco sobre #092B91)': (
          scheme.onPrimary,
          scheme.primary,
        ),
        'onSecondary / secondary (#263D42 sobre #00BFA6)': (
          scheme.onSecondary,
          scheme.secondary,
        ),
        'noite sobre turquesa (#102858 sobre #00BFA6)': (
          LuminaTokens.noite,
          LuminaTokens.turquesa,
        ),
        'onSurface / surface (Noite sobre branco)': (
          scheme.onSurface,
          scheme.surface,
        ),
        'onSurface / marfim (Noite sobre Marfim)': (
          scheme.onSurface,
          LuminaTokens.marfim,
        ),
        'onSurface / fundoLavanda': (
          scheme.onSurface,
          LuminaTokens.fundoLavanda,
        ),
        'onSurfaceVariant / surface': (
          scheme.onSurfaceVariant,
          scheme.surface,
        ),
        'onSurfaceVariant / marfim': (
          scheme.onSurfaceVariant,
          LuminaTokens.marfim,
        ),
        'verdeProfundo sobre branco': (
          LuminaTokens.verdeProfundo,
          LuminaTokens.superficie,
        ),
        'sucessoTexto / sucessoFundo': (
          LuminaTokens.sucessoTexto,
          LuminaTokens.sucessoFundo,
        ),
        'avisoTexto / avisoFundo': (
          LuminaTokens.avisoTexto,
          LuminaTokens.avisoFundo,
        ),
        'erroTexto / erroFundo': (
          LuminaTokens.erroTexto,
          LuminaTokens.erroFundo,
        ),
        'infoTexto / infoFundo': (
          LuminaTokens.infoTexto,
          LuminaTokens.infoFundo,
        ),
        'neutroTexto / neutroFundo': (
          LuminaTokens.neutroTexto,
          LuminaTokens.neutroFundo,
        ),
        'onSurface / mentaSuave (banner Luma)': (
          scheme.onSurface,
          LuminaTokens.mentaSuave,
        ),
        'onError / error': (scheme.onError, scheme.error),
      };

      for (final entry in pairs.entries) {
        final ratio = contrastRatio(entry.value.$1, entry.value.$2);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key} teve contraste ${ratio.toStringAsFixed(2)}:1',
        );
      }

      // Garante explicitamente que branco sobre #00BFA6 nunca é usado como onSecondary
      expect(scheme.onSecondary, isNot(Colors.white));
      expect(contrastRatio(Colors.white, LuminaTokens.turquesa), lessThan(4.5));
    });

    test('tema escuro cumpre >= 4.5:1 em todos os pares de texto', () {
      final scheme = LuminaTheme.dark().colorScheme;
      final pairs = <String, (Color, Color)>{
        'onPrimary / primary': (scheme.onPrimary, scheme.primary),
        'onSecondary / secondary': (scheme.onSecondary, scheme.secondary),
        'onSurface / surface': (scheme.onSurface, scheme.surface),
        'onSurface / escuroFundo': (scheme.onSurface, LuminaTokens.escuroFundo),
        'onSurfaceVariant / surface': (
          scheme.onSurfaceVariant,
          scheme.surface,
        ),
        'sucesso escuro': (
          LuminaTokens.escuroSucessoTexto,
          LuminaTokens.escuroSucessoFundo,
        ),
        'aviso escuro': (
          LuminaTokens.escuroAvisoTexto,
          LuminaTokens.escuroAvisoFundo,
        ),
        'erro escuro': (
          LuminaTokens.escuroErroTexto,
          LuminaTokens.escuroErroFundo,
        ),
        'info escuro': (
          LuminaTokens.escuroInfoTexto,
          LuminaTokens.escuroInfoFundo,
        ),
        'onSurface / escuroMentaSuave': (
          scheme.onSurface,
          LuminaTokens.escuroMentaSuave,
        ),
      };

      for (final entry in pairs.entries) {
        final ratio = contrastRatio(entry.value.$1, entry.value.$2);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key} teve contraste ${ratio.toStringAsFixed(2)}:1',
        );
      }
    });
  });
}
