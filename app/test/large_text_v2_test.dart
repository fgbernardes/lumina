/// Os ecrãs, diálogos e menus da 2.0 no pior caso de espaço: telemóvel de
/// 320 px com a letra do sistema a 200% (WCAG 1.4.4 e 1.4.10).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/router/app_router.dart';

import 'hardening_scenes.dart';
import 'hardening_support.dart';

/// Fora destas rotas, só alguns cenários mostram coisas da 2.0.
const _otherScenes = {
  'Compras com sugestões',
  'Compras num servidor por atualizar',
  'Compras: não sugerir mais',
  'Personalizar com artigos premium',
};

bool _isV2(AuditScene scene) =>
    scene.route.startsWith(AppRoutes.spaceHome) ||
    scene.route == AppRoutes.redeemCode ||
    scene.route == AppRoutes.luma ||
    _otherScenes.contains(scene.name);

/// Cortes aceites: nomes no limite do que a base de dados aceita, em sítios de
/// uma ou duas linhas, e o cabeçalho do calendário, que é do Flutter. Os textos
/// da app nunca entram aqui.
final _accepted = {
  for (final text in [
    longPersonName,
    longSpaceName,
    'Maximiliano Figueiredo de Mascarenhas Barreto e Castro',
    'Constança Figueiredo',
    'Varanda das plantas aromáticas da avó e do estendal da roupa',
    'domingo, 27/12',
    // O modelo mais comprido num campo de escolha, que só tem uma linha. Ao
    // escolhê-lo, o nome é copiado para o campo de texto logo abaixo.
    'Vedantes de janelas e casa de banho',
    // Etiqueta dentro do desenho da planta, que tem o tamanho da divisão.
    'Lavandaria',
  ])
    '«$text» não cabe',
};

void main() {
  setUpAll(loadLuminaFonts);

  final scenes = [
    ...auditScreens,
    ...auditErrorScreens,
    ...auditOverlays,
  ].where(_isV2).toList();

  test('os cenários de fora das rotas da 2.0 continuam a existir', () {
    expect({for (final s in scenes) s.name}, containsAll(_otherScenes));
  });

  for (final scene in scenes) {
    testWidgets('${scene.name}: cabe a 320 px com letra a 200%', (
      tester,
    ) async {
      final issues = <String>[];
      final layout = await collectFlutterErrors(() async {
        await openLumina(
          tester,
          scene.home(),
          size: narrowPhone,
          textScale: 2,
          route: scene.route,
        );
        await scene.open?.call(tester);
        issues.addAll(
          await alongTheScroll(tester, () => cutTextIssues(tester)),
        );
      });
      issues.removeWhere(_accepted.contains);
      expect([...layout, ...issues], isEmpty);
    });
  }
}
