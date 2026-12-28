import 'package:flutter/material.dart';

import '../../domain/models/enums.dart';
import 'azul_lumina_palette.dart';
import 'verde_agua_palette.dart';

/// Fundo e letra de um tom (sucesso, aviso, erro...), já verificados juntos.
typedef LuminaToneColors = ({Color background, Color foreground});

/// Temas de cor que se podem escolher (ADR-064).
///
/// Para juntar um tema: criar as duas paletas num ficheiro próprio, acrescentar
/// aqui uma linha e dar-lhe um nome em `colorThemeLabel`. O resto da app só
/// conhece [LuminaPalette] e não precisa de mudar.
enum LuminaColorTheme {
  azulLumina('azul_lumina', light: azulLuminaLight, dark: azulLuminaDark),
  verdeAgua('verde_agua', light: verdeAguaLight, dark: verdeAguaDark);

  const LuminaColorTheme(this.key, {required this.light, required this.dark});

  /// Tema de quem ainda não escolheu nenhum.
  static const standard = azulLumina;

  /// Tema de tudo o que é entrada e palavra-passe, seja qual for o escolhido.
  static const auth = azulLumina;

  /// Nome gravado no aparelho. Não muda, mesmo que o tema mude de nome.
  final String key;
  final LuminaPalette light;
  final LuminaPalette dark;

  LuminaPalette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// Todas as cores da interface num tema e num modo.
///
/// As cores dos objetos ilustrados (móveis, plantas, avatares) não estão aqui:
/// são as mesmas em todos os temas.
class LuminaPalette {
  const LuminaPalette({
    required this.scheme,
    required this.background,
    required this.surface,
    required this.card,
    required this.surfaceSoft,
    required this.inset,
    required this.border,
    required this.borderSoft,
    required this.railDivider,
    required this.tint,
    required this.tintBorder,
    required this.button,
    required this.onButton,
    required this.buttonBorder,
    required this.disabled,
    required this.onDisabled,
    required this.focus,
    required this.focusHalo,
    required this.progress,
    required this.track,
    required this.navBackground,
    required this.navIndicator,
    required this.navSelectedIcon,
    required this.navIcon,
    required this.snackBar,
    required this.onSnackBar,
    required this.snackBarAction,
    required this.menuShadow,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
    required this.neutral,
    required this.amber,
    required this.amberShine,
    required this.amberEdge,
    required this.amberShadow,
    required this.onAmber,
    required this.zones,
    required this.darkZones,
    required this.groundHalo,
    required this.planBackground,
    required this.planOuterWall,
    required this.planWall,
    required this.planShadow,
  });

  /// Cores do Material: ação, texto, erro e superfícies.
  final ColorScheme scheme;

  /// Fundo do ecrã.
  final Color background;

  /// Barra de cima e campos de texto.
  final Color surface;
  final Color card;

  /// Fichas e quadrados discretos.
  final Color surfaceSoft;

  /// Zona recuada dentro de um cartão.
  final Color inset;

  /// Contorno dos comandos (3:1).
  final Color border;

  /// Contorno que só enfeita.
  final Color borderSoft;
  final Color railDivider;

  /// Fundo do que está escolhido, com texto normal ou a cor de ação por cima.
  final Color tint;
  final Color tintBorder;

  final Color button;
  final Color onButton;

  /// Nulo quando o botão cheio já se distingue bem do fundo.
  final Color? buttonBorder;
  final Color disabled;
  final Color onDisabled;
  final Color focus;

  /// Risca à volta do foco, para se ver sobre qualquer cor.
  final Color focusHalo;
  final Color progress;
  final Color track;

  final Color navBackground;
  final Color navIndicator;
  final Color navSelectedIcon;
  final Color navIcon;

  final Color snackBar;
  final Color onSnackBar;
  final Color snackBarAction;
  final Color menuShadow;

  final LuminaToneColors success;
  final LuminaToneColors warning;
  final LuminaToneColors error;
  final LuminaToneColors info;
  final LuminaToneColors neutral;

  final Color amber;
  final Color amberShine;
  final Color amberEdge;
  final Color amberShadow;
  final Color onAmber;

  final LuminaZoneColors zones;

  /// As divisões da planta têm fundo escuro? Se não, por cima delas usam-se as
  /// cores do modo claro, mesmo com a app em modo escuro.
  final bool darkZones;

  /// Separa um contorno do chão e dos objetos por baixo.
  final Color groundHalo;
  final Color planBackground;
  final Color planOuterWall;
  final Color planWall;

  /// Nulo sem sombra.
  final Color? planShadow;
}

/// Fundo de cada tipo de divisão na planta.
class LuminaZoneColors {
  const LuminaZoneColors({
    required this.kitchen,
    required this.living,
    required this.bedroom,
    required this.bath,
    required this.laundry,
    required this.balcony,
    required this.hallway,
    required this.garage,
    required this.storage,
    required this.workspace,
    required this.outdoor,
    required this.other,
  });

  final Color kitchen;
  final Color living;
  final Color bedroom;
  final Color bath;
  final Color laundry;
  final Color balcony;
  final Color hallway;
  final Color garage;
  final Color storage;
  final Color workspace;
  final Color outdoor;
  final Color other;

  Color of(ZoneKind kind) => switch (kind) {
    ZoneKind.kitchen => kitchen,
    ZoneKind.livingRoom => living,
    ZoneKind.bedroom => bedroom,
    ZoneKind.bathroom => bath,
    ZoneKind.laundry => laundry,
    ZoneKind.balcony => balcony,
    ZoneKind.hallway => hallway,
    ZoneKind.garageBay => garage,
    ZoneKind.storageArea => storage,
    ZoneKind.workspace => workspace,
    ZoneKind.outdoor => outdoor,
    ZoneKind.other => other,
  };
}

/// Diz a cada ecrã que tema de cor está em uso.
class LuminaThemeTag extends ThemeExtension<LuminaThemeTag> {
  const LuminaThemeTag(this.colorTheme);

  final LuminaColorTheme colorTheme;

  @override
  LuminaThemeTag copyWith() => this;

  @override
  LuminaThemeTag lerp(LuminaThemeTag? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

extension LuminaPaletteContext on BuildContext {
  LuminaColorTheme get _colorTheme =>
      Theme.of(this).extension<LuminaThemeTag>()?.colorTheme ??
      LuminaColorTheme.standard;

  /// As cores do tema em uso neste ponto da app.
  LuminaPalette get palette => _colorTheme.of(Theme.of(this).brightness);

  /// Uma divisão tem o fundo escuro? Um chão escolhido é claro em todos os
  /// temas.
  bool darkGround({required bool chosenFloor}) =>
      palette.darkZones && !chosenFloor;

  /// As cores para desenhar por cima de um chão escuro ou claro.
  LuminaPalette groundPalette({required bool dark}) =>
      dark ? _colorTheme.dark : _colorTheme.light;
}
