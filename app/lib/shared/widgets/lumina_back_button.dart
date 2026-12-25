import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';

/// Voltar dos ecrãs sem barra de navegação. Na Web, F5 ou um endereço direto
/// abrem o ecrã sem nada por baixo: aí vai para o painel.
class LuminaBackButton extends StatelessWidget {
  const LuminaBackButton({super.key});

  @override
  Widget build(BuildContext context) => BackButton(
    onPressed: () {
      final navigator = Navigator.of(context);
      if (navigator.canPop()) {
        navigator.maybePop();
      } else {
        GoRouter.maybeOf(context)?.go(AppRoutes.dashboard);
      }
    },
  );
}
