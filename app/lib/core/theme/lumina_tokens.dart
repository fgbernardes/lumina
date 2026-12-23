import 'package:flutter/material.dart';

/// Tokens visuais oficiais da Lumina 1.0 (Kit Visual 1.0 / tokens.json).
/// Verificados para contraste WCAG 2.2 AA (ADR-034, ADR-035).
class LuminaTokens {
  const LuminaTokens._();

  // Familias tipograficas embutidas localmente (OFL)
  static const String fontDisplay = 'Nunito';
  static const String fontBody = 'Inter';

  // Paleta principal e marca (tokens.json)
  static const Color verdeProfundo = Color(0xFF00796B);
  static const Color turquesa = Color(0xFF00BFA6);
  static const Color azulPetroleo = Color(0xFF263D42);
  static const Color marfim = Color(0xFFF7F5EF);
  static const Color ambar = Color(0xFFFFB86B);
  static const Color lavanda = Color(0xFFB9A5E8);
  static const Color onAccent = Color(0xFF102E30);

  // Compatibilidade semantica (aliases)
  static const Color noite = azulPetroleo;
  static const Color azul = verdeProfundo;
  static const Color mel = ambar;

  // Tema claro (tokens.json -> themes.claro)
  static const Color fundoClaro = marfim;
  static const Color superficie = Color(0xFFFFFFFF);
  static const Color superficieSuave = Color(0xFFF1F5F4);
  static const Color mentaSuave = Color(0xFFE2F6F1);
  static const Color borda = Color(0xFF647A7B);
  static const Color bordaSuave = Color(0xFFCBDAD7);
  static const Color textoPrimario = azulPetroleo;
  static const Color textoSecundario = Color(0xFF455D61);
  static const Color progressoPreenchimentoClaro = verdeProfundo;
  static const Color trilhoProgresso = Color(0xFFCBDAD7);
  static const Color desativado = Color(0xFFDCE5E3);
  static const Color sobreDesativado = Color(0xFF44595B);
  static const Color focoClaro = Color(0xFF253C8B);

  // Semanticas WCAG 2.2 AA (claro)
  static const Color sucessoFundo = Color(0xFFE2F6F1);
  static const Color sucessoTexto = Color(0xFF116745);

  static const Color avisoFundo = Color(0xFFFFF0DB);
  static const Color avisoTexto = Color(0xFF794300);

  static const Color erroFundo = Color(0xFFFCE9ED);
  static const Color erroTexto = Color(0xFFA02038);

  static const Color infoFundo = Color(0xFFE6EEFA);
  static const Color infoTexto = Color(0xFF244E91);

  static const Color neutroFundo = Color(0xFFEBF0EF);
  static const Color neutroTexto = azulPetroleo;

  // Divisoes (tokens.json)
  static const Color divisaoQuarto = Color(0xFFE6DDF8);
  static const Color divisaoBanho = Color(0xFFBEECE6);
  static const Color divisaoSala = Color(0xFFFFE3B5);
  static const Color divisaoCozinha = Color(0xFFC7F8F1);

  // Tema escuro (tokens.json -> themes.escuro)
  static const Color escuroFundo = Color(0xFF101D20);
  static const Color escuroSuperficie = Color(0xFF172A2D);
  static const Color escuroCartao = Color(0xFF1E3337);
  static const Color escuroSuperficieSuave = Color(0xFF223E40);
  static const Color escuroBorda = Color(0xFF91ACAA);
  static const Color escuroBordaSuave = Color(0xFF334B4D);
  static const Color escuroPrimario = Color(0xFF64E5D2);
  static const Color escuroOnPrimario = Color(0xFF102E30);
  static const Color escuroTextoPrimario = marfim;
  static const Color escuroTextoSecundario = Color(0xFFC3D6D4);
  static const Color escuroMentaSuave = Color(0xFF223E40);
  static const Color progressoPreenchimentoEscuro = escuroPrimario;
  static const Color escuroTrilho = Color(0xFF41595B);
  static const Color escuroDesativado = Color(0xFF334B4D);
  static const Color escuroSobreDesativado = Color(0xFFD1DEDB);
  static const Color focoEscuro = Color(0xFFD6C1FF);

  static const Color escuroSucessoFundo = Color(0xFF143528);
  static const Color escuroSucessoTexto = Color(0xFF82E7AE);

  static const Color escuroAvisoFundo = Color(0xFF3B2810);
  static const Color escuroAvisoTexto = Color(0xFFFFB86B);

  static const Color escuroErroFundo = Color(0xFF421A22);
  static const Color escuroErroTexto = Color(0xFFFF9B9F);

  static const Color escuroInfoFundo = Color(0xFF182F52);
  static const Color escuroInfoTexto = Color(0xFFA8CBFF);

  // Acessibilidade e layout (tokens.json)
  static const double touchMin = 48;
  static const double focusWidth = 3;
  static const double railBreakpoint = 1024;
  static const double railWidth = 224;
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

  static const double field = 12;
  static const double sm = 12;
  static const double button = 16;
  static const double md = 16;
  static const double lg = 24;
  static const double hero = 32;
  static const double pill = 999;
}

class LuminaShadows {
  const LuminaShadows._();

  static List<BoxShadow> card(Brightness brightness) {
    if (brightness == Brightness.dark) return const [];
    return const [
      BoxShadow(color: Color(0x14263D42), blurRadius: 16, offset: Offset(0, 4)),
    ];
  }
}
