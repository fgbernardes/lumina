import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';

/// Primeiro ecrã com sessão: repõe o espaço gravado (se ainda fores membro)
/// e segue para o painel; senão, para a escolha de espaço.
class StartupScreen extends ConsumerStatefulWidget {
  const StartupScreen({super.key});

  @override
  ConsumerState<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends ConsumerState<StartupScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(_route);
  }

  Future<void> _route() async {
    String? id;
    try {
      id = await ref.read(currentSpaceProvider.notifier).restore();
    } catch (_) {
      id = null; // sem rede: escolhe-se o espaço à mão, o gravado fica
    }
    if (!mounted) return;
    GoRouter.of(context)
        .go(id != null ? AppRoutes.dashboard : AppRoutes.spaces);
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: LuminaLoading());
}
