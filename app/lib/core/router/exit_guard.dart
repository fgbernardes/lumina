import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Quem decide se se pode sair de um editor com alterações por guardar. O
/// router pergunta-lhe antes de mudar de ecrã, venha a saída da seta, do menu
/// lateral ou do navegador.
class ExitGuard {
  Future<bool> Function()? ask;
}

final exitGuardProvider = Provider((_) => ExitGuard());

/// Para o `onExit` de uma rota.
Future<bool> askExitGuard(BuildContext context) async =>
    await ProviderScope.containerOf(
      context,
      listen: false,
    ).read(exitGuardProvider).ask?.call() ??
    true;
