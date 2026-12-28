import 'package:flutter/material.dart';

import 'lumina_palette.dart';
import 'lumina_theme.dart';

/// Põe a entrada e a palavra-passe nova no tema [LuminaColorTheme.auth], seja
/// qual for o tema escolhido (ADR-064). O modo claro ou escuro mantém-se.
///
/// Fica à volta do ecrã todo, para os diálogos abertos nele também o seguirem.
class LuminaAuthTheme extends StatelessWidget {
  const LuminaAuthTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: LuminaTheme.of(LuminaColorTheme.auth, Theme.of(context).brightness),
    child: child,
  );
}
