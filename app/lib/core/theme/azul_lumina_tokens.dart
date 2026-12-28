import 'package:flutter/painting.dart';

/// Tokens do tema Azul Lumina (Tokens 1.0, ADR-064), modo claro.
///
/// É o único sítio com estes valores: mudar aqui muda a app toda. As cores
/// marcadas como proposta esperam pela aprovação do Filipe.
abstract final class AzulLumina {
  // Marca
  static const marfim = Color(0xFFF7F5EF);
  static const noite = Color(0xFF102858);
  static const azul = Color(0xFF092B91);

  /// Íris: só destaque gráfico e foco. Nunca com texto por cima, porque branco
  /// sobre ela fica em 4,34:1.
  static const iris = Color(0xFF416EFA);
  static const mel = Color(0xFFFFD089);
  static const lavanda = Color(0xFFB9A5E8);
  static const coral = Color(0xFFFF806E);

  // Interface
  static const background = marfim;
  static const surface = Color(0xFFFFFFFF);
  static const card = Color(0xFFFFFFFF);
  static const text = noite;
  static const primary = azul;
  static const onPrimary = Color(0xFFFFFFFF);
  static const success = Color(0xFF116745);
  static const warning = Color(0xFF794300);
  static const error = Color(0xFFA02038);
  static const onError = Color(0xFFFFFFFF);
  static const info = azul;
  static const disabled = Color(0xFFD2D4D7);
  static const onDisabled = Color(0xFF435579);
  static const focus = iris;
  static const tint = Color(0xFFDEE2F1);
  static const onAccent = noite;
  static const brand = iris;
  static const track = Color(0xFFCFD7F1);

  // Divisões, iguais nos dois modos
  static const bedroom = Color(0xFFE6DDF8);
  static const bath = Color(0xFFBEECE6);
  static const living = Color(0xFFFFE3B5);
  static const kitchen = Color(0xFFC7F8F1);

  // Propostas dos Tokens 1.0, por aprovar
  static const border = Color(0xFF717E97);
  static const secondary = Color(0xFF516182);

  // Propostas que não vêm nos Tokens 1.0, por aprovar: a app precisa delas e
  // foram tiradas das cores de cima
  static const surfaceSoft = Color(0xFFEDEFF6);
  static const borderSoft = Color(0xFFD0D6E6);
  static const tintBorder = Color(0xFFBCC6E6);
  static const successSoft = Color(0xFFE1F2EA);
  static const errorSoft = Color(0xFFFCE9ED);
  static const neutralSoft = Color(0xFFE9ECF3);
  static const melShine = Color(0xFFFFDDA8);
  static const melEdge = Color(0xFFFFE5BA);
  static const laundry = tint;
  static const balcony = Color(0xFFFFEBD0);
  static const hallway = marfim;
  static const garage = Color(0xFFE3E7EE);
  static const storage = Color(0xFFEFECE2);
  static const workspace = Color(0xFFEDE7FA);
  static const outdoor = Color(0xFFD9F3EC);
  static const otherZone = surfaceSoft;
}

/// Tokens do tema Azul Lumina (Tokens 1.0, ADR-064), modo escuro.
abstract final class AzulLuminaEscuro {
  static const background = AzulLumina.noite;
  static const text = AzulLumina.marfim;
  static const primary = Color(0xFF95ACF5);
  static const onPrimary = AzulLumina.noite;
  static const success = Color(0xFF82E7AE);
  static const warning = Color(0xFFFFB86B);
  static const error = Color(0xFFFF9B9F);
  static const onError = AzulLumina.noite;
  static const info = primary;
  static const disabled = Color(0xFF3A4D73);
  static const onDisabled = Color(0xFFC4C8CE);
  static const focus = AzulLumina.lavanda;
  static const tint = Color(0xFF1E3C85);
  static const onAccent = AzulLumina.noite;
  static const brand = primary;
  static const onBrand = AzulLumina.noite;
  static const track = Color(0xFF0E2966);

  // Propostas dos Tokens 1.0, por aprovar
  static const surface = Color(0xFF1E3461);
  static const card = Color(0xFF273C67);
  static const border = Color(0xFF848EA4);
  static const secondary = Color(0xFFADB3BF);

  // Propostas que não vêm nos Tokens 1.0, por aprovar
  static const surfaceSoft = Color(0xFF2C416C);
  static const borderSoft = Color(0xFF455880);
  static const successSoft = Color(0xFF204364);
  static const warningSoft = Color(0xFF3B425B);
  static const errorSoft = Color(0xFF3B3D65);
}
