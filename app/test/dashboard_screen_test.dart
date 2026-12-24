import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/dashboard_repository.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/core/theme/lumina_widgets.dart';
import 'package:lumina/features/dashboard/dashboard_screen.dart';

import 'fakes.dart';

const myJson = {
  'open_tasks': 3,
  'due_soon': 1,
  'overdue': 1,
  'balance_cents': -1000,
  'points': 10,
  'my_shopping_needed': 2,
};

const spaceJson = {
  'zones': [
    {
      'zone_id': 'z1',
      'name': 'zone.kitchen',
      'todo': 2,
      'in_progress': 1,
      'done': 3,
      'cancelled': 0,
    },
    {
      'zone_id': null,
      'name': null,
      'todo': 1,
      'in_progress': 0,
      'done': 0,
      'cancelled': 1,
    },
  ],
  'shopping_needed': 3,
  'points_total': 18,
  'ranking': [
    {'user_id': 'u2', 'display_name': 'Ana', 'total': 12},
    {'user_id': 'u1', 'display_name': 'Filipe', 'total': 6},
  ],
  'balances': [
    {'user_id': 'u1', 'display_name': 'Filipe', 'balance_cents': 1500},
    {'user_id': 'u2', 'display_name': 'Ana', 'balance_cents': -1500},
  ],
};

String _norm(String s) => s.replaceAll(RegExp('[\u00A0\u202F]'), ' ');

Finder _trailing(String key, String text) => find.descendant(
  of: find.byKey(Key(key)),
  matching: find.byWidgetPredicate(
    (w) => w is Text && w.data != null && _norm(w.data!) == text,
  ),
);

Future<void> _pump(
  WidgetTester tester,
  FakeDashRpc rpc, {
  String? space = 's1',
}) async {
  await tester.pumpWidget(
    scoped(
      localized(child: const DashboardScreen()),
      auth: FakeAuth(signedIn: true),
      rpc: rpc,
    ),
  );
  if (space != null) {
    final c = ProviderScope.containerOf(
      tester.element(find.byType(DashboardScreen)),
    );
    await c.read(currentSpaceProvider.notifier).select(space);
  }
  await tester.pump();
}

FakeDashRpc _rpc() => FakeDashRpc()
  ..responses['my_dashboard'] = myJson
  ..responses['space_dashboard'] = spaceJson;

void main() {
  testWidgets('sem espaço pede para escolher um', (tester) async {
    await _pump(tester, _rpc(), space: null);
    expect(find.text('Ainda não escolheste um espaço.'), findsOneWidget);
    expect(find.text('Escolher espaço'), findsOneWidget);
  });

  testWidgets('pessoal: carregamento e depois os números', (tester) async {
    final rpc = _rpc()..gate = Completer<void>();
    await _pump(tester, rpc);
    expect(find.byType(LuminaSkeletonList), findsOneWidget);
    rpc.gate!.complete();
    await tester.pumpAndSettle();
    expect(rpc.calls, contains('my_dashboard:s1'));
    expect(_trailing('my-open', '3'), findsOneWidget);
    expect(_trailing('my-due-soon', '1'), findsOneWidget);
    expect(_trailing('my-overdue', '1'), findsOneWidget);
    expect(_trailing('my-balance', '-10,00 €'), findsOneWidget);
    expect(_trailing('my-points', '10'), findsOneWidget);
    expect(_trailing('my-shopping', '2'), findsOneWidget);
    expect(find.byKey(const Key('my-all-clear')), findsNothing);
  });

  testWidgets('pessoal vazio diz que está tudo em dia', (tester) async {
    final rpc = _rpc()
      ..responses['my_dashboard'] = {for (final k in myJson.keys) k: 0};
    await _pump(tester, rpc);
    await tester.pumpAndSettle();
    expect(find.text('Está tudo em dia.'), findsOneWidget);
  });

  testWidgets('pessoal: erro com Tentar outra vez', (tester) async {
    final rpc = _rpc()..errors['my_dashboard'] = Exception('rede');
    await _pump(tester, rpc);
    await tester.pumpAndSettle();
    expect(find.text('Não deu para carregar o painel.'), findsOneWidget);
    rpc.errors.clear();
    // RPC sem display_name (ou vazio): fallback "Membro"
    rpc.responses['space_dashboard'] = {
      ...spaceJson,
      'ranking': [
        {'user_id': 'u2', 'total': 12},
        {'user_id': 'u1', 'display_name': '  ', 'total': 6},
      ],
    };
    await tester.tap(find.text('Tentar outra vez'));
    await tester.pumpAndSettle();
    expect(_trailing('my-open', '3'), findsOneWidget);
  });

  testWidgets('pessoal: puxar para atualizar volta a chamar a RPC', (
    tester,
  ) async {
    final rpc = _rpc();
    await _pump(tester, rpc);
    await tester.pumpAndSettle();
    rpc.responses['my_dashboard'] = {...myJson, 'open_tasks': 7};
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(rpc.calls.where((c) => c.startsWith('my_dashboard')).length, 2);
    expect(_trailing('my-open', '7'), findsOneWidget);
  });

  testWidgets('espaço: zonas, Sem zona, compras, pontos, ranking e saldos', (
    tester,
  ) async {
    await _pump(tester, _rpc());
    await tester.pumpAndSettle();
    await tester.tap(find.text('O nosso espaço'));
    await tester.pumpAndSettle();
    expect(find.text('Cozinha'), findsOneWidget);
    expect(
      find.text('Por fazer 2 · Em curso 1 · Feitas 3 · Canceladas 0'),
      findsOneWidget,
    );
    expect(find.text('Sem divisão'), findsOneWidget);
    expect(_trailing('space-shopping', '3'), findsOneWidget);
    expect(_trailing('space-points', '18'), findsOneWidget);
    expect(find.text('1.'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('rank-u2')),
        matching: find.text('Ana'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('rank-u1')),
        matching: find.text('Filipe (tu)'),
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('balance-u2')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(_trailing('balance-u1', '15,00 €'), findsOneWidget);
    expect(_trailing('balance-u2', '-15,00 €'), findsOneWidget);
  });

  testWidgets('espaço: saldos null ficam escondidos e vazios explicados', (
    tester,
  ) async {
    final rpc = _rpc()
      ..responses['space_dashboard'] = {
        'zones': [
          {
            'zone_id': null,
            'name': null,
            'todo': 0,
            'in_progress': 0,
            'done': 0,
            'cancelled': 0,
          },
        ],
        'shopping_needed': 0,
        'points_total': 0,
        'ranking': <Object>[],
        'balances': null,
      };
    await _pump(tester, rpc);
    await tester.pumpAndSettle();
    await tester.tap(find.text('O nosso espaço'));
    await tester.pumpAndSettle();
    expect(find.text('Ainda não há divisões nem tarefas.'), findsOneWidget);
    expect(find.text('Sem divisão'), findsNothing);
    expect(find.text('Ninguém aderiu à classificação.'), findsOneWidget);
    expect(find.byKey(const Key('balances')), findsNothing);
    expect(find.text('Saldos'), findsNothing);
  });

  testWidgets('B3: sem total de pontos com menos de 3 membros', (tester) async {
    final rpc = _rpc()
      ..responses['space_dashboard'] = {
        'zones': <Object>[],
        'shopping_needed': 0,
        'points_total': null,
        'ranking': <Object>[],
        'balances': null,
      };
    await _pump(tester, rpc);
    await tester.pumpAndSettle();
    await tester.tap(find.text('O nosso espaço'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('space-points')), findsNothing);
    expect(find.text('Pontos do espaço'), findsNothing);
    expect(find.byKey(const Key('space-shopping')), findsOneWidget);
  });

  testWidgets('espaço: sem nomes mostra Membro; erro com Tentar outra vez', (
    tester,
  ) async {
    final rpc = _rpc()..errors['space_dashboard'] = Exception('rede');
    await _pump(tester, rpc);
    await tester.pumpAndSettle();
    await tester.tap(find.text('O nosso espaço'));
    await tester.pumpAndSettle();
    expect(find.text('Não deu para carregar o painel.'), findsOneWidget);
    rpc.errors.clear();
    // RPC sem display_name (ou vazio): fallback "Membro"
    rpc.responses['space_dashboard'] = {
      ...spaceJson,
      'ranking': [
        {'user_id': 'u2', 'total': 12},
        {'user_id': 'u1', 'display_name': '  ', 'total': 6},
      ],
    };
    await tester.tap(find.text('Tentar outra vez'));
    await tester.pumpAndSettle();
    expect(find.text('Membro'), findsWidgets);
    expect(find.text('Membro (tu)'), findsWidgets);
  });

  test('DashboardRepository passa p_space', () async {
    final rpc = _rpc();
    final repo = DashboardRepository(rpc);
    expect((await repo.my('s1')).balanceCents, -1000);
    expect((await repo.space('s1')).zones.length, 2);
    expect(rpc.calls, ['my_dashboard:s1', 'space_dashboard:s1']);
  });

  testWidgets('atalho do painel para despesas', (tester) async {
    await _pump(tester, _rpc());
    await tester.pumpAndSettle();
    // ADR-050: em desktop (>= 760 px), Tarefas, Compras, Despesas e Luma ficam no NavigationRail,
    // sem atalhos redundantes na AppBar; mantem-se Atualizar, Membros, Planta e Privacidade.
    expect(find.byKey(const Key('dash-refresh')), findsOneWidget);
    expect(find.byTooltip('Atualizar'), findsOneWidget);
    expect(find.byKey(const Key('dash-expenses')), findsNothing);
    expect(find.byKey(const Key('dash-luma')), findsNothing);
    expect(find.byKey(const Key('dash-members')), findsOneWidget);
    expect(find.byTooltip('Membros'), findsOneWidget);
    expect(find.byKey(const Key('dash-floorplan')), findsOneWidget);
    expect(find.byTooltip('Planta'), findsOneWidget);
    expect(find.byKey(const Key('dash-privacy')), findsOneWidget);
    expect(find.byTooltip('Os teus dados'), findsOneWidget);
  });

  testWidgets(
    'R-12: navegação principal a 360 dp sem overflow, <= 3 ações na barra e todas as rotas acessíveis',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final rpc = FakeDashRpc()
        ..responses['my_dashboard'] = myJson
        ..responses['space_dashboard'] = spaceJson;
      await _pump(tester, rpc);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('lumina-nav-bar')), findsOneWidget);
      expect(find.byKey(const Key('dash-refresh')), findsOneWidget);
      expect(find.byKey(const Key('dash-more-menu')), findsOneWidget);
      expect(find.byKey(const Key('dash-members')), findsNothing);
      expect(find.byKey(const Key('dash-floorplan')), findsNothing);
      expect(find.byKey(const Key('dash-privacy')), findsNothing);

      await tester.tap(find.byKey(const Key('dash-more-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Planta'), findsOneWidget);
      expect(find.text('Membros'), findsOneWidget);
      expect(find.text('Os teus dados'), findsOneWidget);
      expect(find.text('Escolher espaço'), findsOneWidget);
    },
  );
}
