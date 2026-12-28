import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/theme/lumina_palette.dart';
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
  group('WCAG 2.2 AA contrast audit (ADR-034 + Kit Visual 1.0)', () {
    test(
      'Verde-água claro cumpre >= 4.5:1 em texto e >= 3.0:1 em bordas/foco',
      () {
        final scheme = LuminaTheme.light(LuminaColorTheme.verdeAgua)
            .colorScheme;
        final textPairs = <String, (Color, Color)>{
          'onPrimary / primary (#FFFFFF sobre #00796B)': (
            scheme.onPrimary,
            scheme.primary,
          ),
          'onSecondary / secondary (#102E30 sobre #00BFA6)': (
            scheme.onSecondary,
            scheme.secondary,
          ),
          'azulPetroleo sobre turquesa (#263D42 sobre #00BFA6)': (
            LuminaTokens.azulPetroleo,
            LuminaTokens.turquesa,
          ),
          'onSurface / surface (#263D42 sobre #FFFFFF)': (
            scheme.onSurface,
            scheme.surface,
          ),
          'onSurface / marfim (#263D42 sobre #F7F5EF)': (
            scheme.onSurface,
            LuminaTokens.marfim,
          ),
          'onSurfaceVariant / surface (#455D61 sobre #FFFFFF)': (
            scheme.onSurfaceVariant,
            scheme.surface,
          ),
          'onSurfaceVariant / marfim (#455D61 sobre #F7F5EF)': (
            scheme.onSurfaceVariant,
            LuminaTokens.marfim,
          ),
          'sobreDesativado / desativado': (
            LuminaTokens.sobreDesativado,
            LuminaTokens.desativado,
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

        for (final entry in textPairs.entries) {
          final ratio = contrastRatio(entry.value.$1, entry.value.$2);
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason: '${entry.key} teve contraste ${ratio.toStringAsFixed(2)}:1',
          );
        }

        // Bordas de campos e foco >= 3.0:1 (WCAG 2.2 AA não textual)
        expect(
          contrastRatio(LuminaTokens.borda, LuminaTokens.superficie),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          contrastRatio(LuminaTokens.focoClaro, LuminaTokens.superficie),
          greaterThanOrEqualTo(3.0),
        );

        // Botao principal usa #00796B e nunca branco sobre #00BFA6
        expect(scheme.primary, LuminaTokens.verdeProfundo);
        expect(scheme.onSecondary, isNot(Colors.white));
        expect(
          contrastRatio(Colors.white, LuminaTokens.turquesa),
          lessThan(4.5),
        );
      },
    );

    test(
      'Verde-água escuro cumpre >= 4.5:1 em texto e >= 3.0:1 em bordas/foco',
      () {
        final scheme = LuminaTheme.dark(LuminaColorTheme.verdeAgua).colorScheme;
        final textPairs = <String, (Color, Color)>{
          'onPrimary / primary (#102E30 sobre #64E5D2)': (
            scheme.onPrimary,
            scheme.primary,
          ),
          'onSecondary / secondary': (scheme.onSecondary, scheme.secondary),
          'onSurface / surface': (scheme.onSurface, scheme.surface),
          'onSurface / escuroFundo': (
            scheme.onSurface,
            LuminaTokens.escuroFundo,
          ),
          'onSurfaceVariant / surface': (
            scheme.onSurfaceVariant,
            scheme.surface,
          ),
          'escuroSobreDesativado / escuroDesativado': (
            LuminaTokens.escuroSobreDesativado,
            LuminaTokens.escuroDesativado,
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

        for (final entry in textPairs.entries) {
          final ratio = contrastRatio(entry.value.$1, entry.value.$2);
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason: '${entry.key} teve contraste ${ratio.toStringAsFixed(2)}:1',
          );
        }

        expect(
          contrastRatio(
            LuminaTokens.escuroBorda,
            LuminaTokens.escuroSuperficie,
          ),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          contrastRatio(LuminaTokens.focoEscuro, LuminaTokens.escuroSuperficie),
          greaterThanOrEqualTo(3.0),
        );
      },
    );

    test('tipografia usa Nunito 700 em titulos e Inter 400/700 no corpo', () {
      final t = LuminaTheme.light().textTheme;
      expect(t.headlineMedium?.fontFamily, 'Nunito');
      expect(t.headlineMedium?.fontWeight, FontWeight.w700);
      expect(t.titleLarge?.fontFamily, 'Nunito');
      expect(t.titleLarge?.fontWeight, FontWeight.w700);
      expect(t.bodyMedium?.fontFamily, 'Inter');
      expect(t.bodyMedium?.fontWeight, FontWeight.w400);
      expect(t.labelLarge?.fontFamily, 'Inter');
      expect(t.labelLarge?.fontWeight, FontWeight.w700);
    });
  });
}
