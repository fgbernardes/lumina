import 'package:flutter/material.dart';

/// Tokens visuais oficiais da Lumina.
/// Alinhados com a Prancha de Identidade Visual do ChatGPT (Proposta 01, Opção B)
/// e verificados para WCAG 2.2 AA (ADR-034, ADR-035).
class LuminaTokens {
  const LuminaTokens._();

  // Paleta oficial (Prancha Proposta 01 + paleta base Lumina)
  static const Color noite = Color(0xFF102858);
  static const Color azul = Color(0xFF092B91);
  static const Color iris = Color(0xFF416EFA);
  static const Color turquesa = Color(0xFF00BFA6);
  static const Color verdeProfundo = Color(0xFF00796B);
  static const Color azulPetroleo = Color(0xFF263D42);
  static const Color marfim = Color(0xFFF7F5EF);
  static const Color coral = Color(0xFFFF806E);
  static const Color mel = Color(0xFFFFD089);
  static const Color ambar = Color(0xFFFFB86B);
  static const Color lavanda = Color(0xFFB9A5E8);

  // Superfícies e neutros (tema claro)
  static const Color fundoLavanda = Color(0xFFF2EEFF);
  static const Color superficie = Color(0xFFFFFFFF);
  static const Color superficieSuave = Color(0xFFF4F6FC);
  static const Color mentaSuave = Color(0xFFE4FAF5);
  static const Color bordaSuave = Color(0xFFDCE2F0);
  static const Color textoPrimario = noite;
  static const Color textoSecundario = Color(0xFF435373);
  static const Color trilhoProgresso = Color(0xFFD9E3F0);

  // Semânticas WCAG 2.2 AA (tema claro: todos os pares >= 4.5:1)
  static const Color sucessoFundo = Color(0xFFE2F8F3);
  static const Color sucessoTexto = Color(0xFF005A4F);

  static const Color avisoFundo = Color(0xFFFFF0DD);
  static const Color avisoTexto = Color(0xFF844200);

  static const Color erroFundo = Color(0xFFFDEBEB);
  static const Color erroTexto = Color(0xFFA31B1B);

  static const Color infoFundo = Color(0xFFE8EEFF);
  static const Color infoTexto = azul;

  static const Color neutroFundo = Color(0xFFEEF1F8);
  static const Color neutroTexto = Color(0xFF2B3A57);

  // Superfícies e semânticas (tema escuro)
  static const Color escuroFundo = Color(0xFF0D172E);
  static const Color escuroSuperficie = Color(0xFF152444);
  static const Color escuroSuperficieSuave = Color(0xFF1D3059);
  static const Color escuroBorda = Color(0xFF2C4273);
  static const Color escuroPrimario = Color(0xFF84A9FF);
  static const Color escuroOnPrimario = Color(0xFF091633);
  static const Color escuroTextoPrimario = Color(0xFFF4F6FB);
  static const Color escuroTextoSecundario = Color(0xFFC2CEE6);
  static const Color escuroMentaSuave = Color(0xFF13333A);

  static const Color escuroSucessoFundo = Color(0xFF103731);
  static const Color escuroSucessoTexto = Color(0xFF7AF0DC);

  static const Color escuroAvisoFundo = Color(0xFF3E290F);
  static const Color escuroAvisoTexto = Color(0xFFFFD089);

  static const Color escuroErroFundo = Color(0xFF42181C);
  static const Color escuroErroTexto = Color(0xFFFFB4AE);

  static const Color escuroInfoFundo = Color(0xFF1A2D5E);
  static const Color escuroInfoTexto = Color(0xFFAFC6FF);
}

class LuminaSpacing {
  const LuminaSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

class LuminaRadius {
  const LuminaRadius._();

  static const double sm = 12;
  static const double md = 18;
  static const double lg = 24;
  static const double pill = 999;
}

class LuminaShadows {
  const LuminaShadows._();

  static List<BoxShadow> card(Brightness brightness) {
    if (brightness == Brightness.dark) return const [];
    return const [
      BoxShadow(
        color: Color(0x12102858),
        blurRadius: 18,
        offset: Offset(0, 6),
      ),
    ];
  }
}
