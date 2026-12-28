import 'package:flutter/material.dart';

/// Tokens visuais da Lumina fechados a 26/12/2026: as cores do tema Verde-água
/// e dos objetos ilustrados, e as medidas comuns a todos os temas.
/// Verificados para contraste WCAG 2.2 AA (ADR-034, ADR-035).
///
/// Os ecrãs não usam estas cores diretamente: pedem-nas a `context.palette`,
/// que segue o tema de cor escolhido (ADR-064).
class LuminaTokens {
  const LuminaTokens._();

  // Familias tipograficas embutidas localmente (OFL)
  static const String fontDisplay = 'Nunito';
  static const String fontBody = 'Inter';

  // Paleta principal e marca (6 cores oficiais)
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

  // Tema claro
  static const Color fundoClaro = marfim;
  static const Color superficie = Color(0xFFFFFFFF);
  static const Color superficieSuave = Color(0xFFF1EFE8);
  static const Color mentaSuave = Color(0xFFE2F6F1);
  static const Color borda = Color(0xFF647A7B);
  static const Color bordaSuave = Color(0xFFCBDAD7);
  static const Color textoPrimario = azulPetroleo;
  static const Color textoSecundario = Color(0xFF4A5D62);
  static const Color progressoPreenchimentoClaro = verdeProfundo;
  static const Color trilhoProgresso = Color(0xFFCBDAD7);
  static const Color desativado = Color(0xFFDCE5E3);
  static const Color sobreDesativado = Color(0xFF44595B);
  static const Color focoClaro = verdeProfundo;

  // Semanticas WCAG 2.2 AA (claro, dentro da paleta oficial)
  static const Color sucessoFundo = mentaSuave;
  static const Color sucessoTexto = verdeProfundo;

  static const Color avisoFundo = ambar;
  static const Color avisoTexto = azulPetroleo;

  static const Color erroFundo = Color(0xFFFCE9ED);
  static const Color erroTexto = Color(0xFFA02038);

  static const Color infoFundo = lavanda;
  static const Color infoTexto = azulPetroleo;

  static const Color neutroFundo = Color(0xFFEBE8DF);
  static const Color neutroTexto = azulPetroleo;

  // Divisoes (derivacoes suaves da paleta oficial)
  static const Color divisaoQuarto = Color(0xFFE6DDF8);
  static const Color divisaoBanho = Color(0xFFBEECE6);
  static const Color divisaoSala = Color(0xFFFFE3B5);
  static const Color divisaoCozinha = Color(0xFFC7F8F1);
  static const Color divisaoVaranda = Color(0xFFFFEBD0);
  static const Color divisaoGaragem = Color(0xFFE6ECEA);
  static const Color divisaoArrumos = Color(0xFFEFECE2);
  static const Color divisaoEscritorio = Color(0xFFEDE7FA);
  static const Color divisaoExterior = Color(0xFFD9F3EC);
  static const Color sombraPlanta = Color(0x1C263D42);

  // Realces que só enfeitam: o texto e o contraste não dependem deles
  static const Color ambarBrilho = Color(0xFFFFCA8A);
  static const Color ambarMargem = Color(0xFFFFD8A8);
  static const Color ambarSombra = Color(0x26FFB86B);
  static const Color mentaMargem = Color(0xFFB7EDE2);

  // Tema escuro (base Azul petroleo #263D42, texto Marfim #F7F5EF, destaque Verde Lumina #00BFA6)
  static const Color escuroFundo = azulPetroleo;
  static const Color escuroSuperficie = Color(0xFF1E3237);
  static const Color escuroCartao = Color(0xFF1B2E33);
  static const Color escuroSuperficieSuave = Color(0xFF2F4A50);
  static const Color escuroBorda = Color(0xFF9FB5B3);
  static const Color escuroBordaSuave = Color(0xFF3A545A);
  static const Color escuroPrimario = turquesa;
  static const Color escuroOnPrimario = Color(0xFF102E30);
  static const Color escuroTextoPrimario = marfim;
  static const Color escuroTextoSecundario = Color(0xFFD8E3DF);
  static const Color escuroMentaSuave = Color(0xFF1D4441);
  static const Color progressoPreenchimentoEscuro = escuroPrimario;
  static const Color escuroTrilho = Color(0xFF16272B);
  static const Color escuroDesativado = Color(0xFF344F55);
  static const Color escuroSobreDesativado = Color(0xFFD8E3DF);
  static const Color focoEscuro = lavanda;

  static const Color escuroSucessoFundo = Color(0xFF163331);
  static const Color escuroSucessoTexto = turquesa;

  static const Color escuroAvisoFundo = ambar;
  static const Color escuroAvisoTexto = azulPetroleo;

  static const Color escuroErroFundo = Color(0xFF421A22);
  static const Color escuroErroTexto = Color(0xFFFF9B9F);

  static const Color escuroInfoFundo = lavanda;
  static const Color escuroInfoTexto = azulPetroleo;

  static const Color escuroDivisaoQuarto = Color(0xFF2D2B42);
  static const Color escuroDivisaoBanho = Color(0xFF1D3A3E);
  static const Color escuroDivisaoSala = Color(0xFF33392E);
  static const Color escuroDivisaoCozinha = Color(0xFF1F3C3B);
  static const Color escuroDivisaoLavandaria = Color(0xFF203B38);
  static const Color escuroDivisaoVaranda = Color(0xFF34382C);
  static const Color escuroDivisaoCorredor = Color(0xFF2D393B);
  static const Color escuroDivisaoGaragem = Color(0xFF23353A);
  static const Color escuroDivisaoArrumos = Color(0xFF2C3738);
  static const Color escuroDivisaoEscritorio = Color(0xFF2B2D40);
  static const Color escuroDivisaoExterior = Color(0xFF1F3A34);
  static const Color escuroDivisaoOutra = Color(0xFF253A3F);

  // Acessibilidade e layout
  static const double touchMin = 48;
  static const double focusWidth = 3;
  static const double railBreakpoint = 1024;
  static const double railWidth = 224;

  /// Abaixo disto há barra de navegação em baixo; acima, menu lateral.
  static const double compactBreakpoint = 760;

  /// Largura máxima do conteúdo em computador, repartida por duas colunas.
  static const double contentMaxWidth = 1120;

  /// Largura máxima do texto corrido, para as linhas não ficarem compridas.
  static const double readingMaxWidth = 720;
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

  static List<BoxShadow> card(ColorScheme scheme) {
    if (scheme.brightness == Brightness.dark) return const [];
    return [
      BoxShadow(
        color: scheme.shadow,
        blurRadius: 16,
        offset: const Offset(0, 4),
      ),
    ];
  }
}
