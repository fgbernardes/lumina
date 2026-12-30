import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/data/repositories/dashboard_repository.dart';
import 'package:lumina/data/supabase_client.dart';
import 'package:lumina/domain/models/dashboard.dart';

class _FakeRpc implements RpcClient {
  _FakeRpc(this.result);
  final dynamic result;

  @override
  Future<dynamic> rpc(String fn, {Map<String, dynamic>? params}) async =>
      result;
}

void main() {
  group('MyDashboard.fromJson', () {
    test('aceita inteiros, negativos de saldo e pontos, e null como zero', () {
      final d = MyDashboard.fromJson({
        'open_tasks': 3,
        'due_soon': 0,
        'overdue': 1,
        'balance_cents': -250,
        'points': -5,
        'my_shopping_needed': 2,
      });
      expect(d.openTasks, 3);
      expect(d.dueSoon, 0);
      expect(d.overdue, 1);
      expect(d.balanceCents, -250);
      expect(d.points, -5);
      expect(d.myShoppingNeeded, 2);
    });

    test('aceita double inteiro finito', () {
      final d = MyDashboard.fromJson({
        'open_tasks': 3.0,
        'due_soon': 0.0,
        'overdue': 1.0,
        'balance_cents': 10.0,
        'points': 4.0,
        'my_shopping_needed': 0.0,
      });
      expect(d.openTasks, 3);
      expect(d.balanceCents, 10);
    });

    test('null em contagens vira zero', () {
      final d = MyDashboard.fromJson({
        'open_tasks': null,
        'due_soon': null,
        'overdue': null,
        'balance_cents': null,
        'points': null,
        'my_shopping_needed': null,
      });
      expect(d.openTasks, 0);
      expect(d.balanceCents, 0);
      expect(d.points, 0);
    });

    test('fração lança FormatException', () {
      expect(
        () => MyDashboard.fromJson({
          'open_tasks': 12.9,
          'due_soon': 0,
          'overdue': 0,
          'balance_cents': 0,
          'points': 0,
          'my_shopping_needed': 0,
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            AppLocalizationsPtPt().dashLoadError,
          ),
        ),
      );
    });

    test('contagem negativa lança FormatException', () {
      expect(
        () => MyDashboard.fromJson({
          'open_tasks': -1,
          'due_soon': 0,
          'overdue': 0,
          'balance_cents': 0,
          'points': 0,
          'my_shopping_needed': 0,
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('NaN, infinito, texto e lista lançam', () {
      for (final bad in [double.nan, double.infinity, 'x', true, [], {}]) {
        expect(
          () => MyDashboard.fromJson({
            'open_tasks': bad,
            'due_soon': 0,
            'overdue': 0,
            'balance_cents': 0,
            'points': 0,
            'my_shopping_needed': 0,
          }),
          throwsA(isA<FormatException>()),
        );
      }
    });
  });

  group('ZoneSummary.fromJson', () {
    test('aceita valores válidos e nome null', () {
      final z = ZoneSummary.fromJson({
        'zone_id': 'z1',
        'name': 'Cozinha',
        'todo': 2,
        'in_progress': 1,
        'done': 5,
        'cancelled': 0,
      });
      expect(z.zoneId, 'z1');
      expect(z.name, 'Cozinha');
      expect(z.todo, 2);
      expect(z.inProgress, 1);
      expect(z.done, 5);
      expect(z.cancelled, 0);
    });

    test('contagens negativas lançam', () {
      expect(
        () => ZoneSummary.fromJson({
          'zone_id': null,
          'name': null,
          'todo': -1,
          'in_progress': 0,
          'done': 0,
          'cancelled': 0,
        }),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('SpaceDashboard.fromJson', () {
    test(
      'aceita listas, pointsTotal null, balances null e totais negativos',
      () {
        final raw = <dynamic, dynamic>{
          'zones': <dynamic>[
            <dynamic, dynamic>{
              'zone_id': 'z1',
              'name': 'Sala',
              'todo': 1,
              'in_progress': 0,
              'done': 2,
              'cancelled': 0,
            },
          ],
          'shopping_needed': 3,
          'points_total': null,
          'ranking': <dynamic>[
            <dynamic, dynamic>{
              'user_id': 'u1',
              'total': -10,
              'display_name': ' Ana ',
            },
          ],
          'balances': null,
        };
        final d = SpaceDashboard.fromJson(Map<String, dynamic>.from(raw));
        expect(d.zones.length, 1);
        expect(d.zones.first.todo, 1);
        expect(d.shoppingNeeded, 3);
        expect(d.pointsTotal, isNull);
        expect(d.ranking.length, 1);
        expect(d.ranking.first.value, -10);
        expect(d.ranking.first.displayName, 'Ana');
        expect(d.balances, isNull);
      },
    );

    test('lista vazia continua vazia e balances vazia continua vazia', () {
      final d = SpaceDashboard.fromJson({
        'zones': <dynamic>[],
        'shopping_needed': 0,
        'points_total': 100,
        'ranking': <dynamic>[],
        'balances': <dynamic>[],
      });
      expect(d.zones, isEmpty);
      expect(d.ranking, isEmpty);
      expect(d.balances, isEmpty);
      expect(d.pointsTotal, 100);
    });

    test('elemento da lista que não é Map lança', () {
      expect(
        () => SpaceDashboard.fromJson({
          'zones': ['não é mapa'],
          'shopping_needed': 0,
          'points_total': null,
          'ranking': [],
          'balances': null,
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('chave não String num mapa da lista lança', () {
      expect(
        () => SpaceDashboard.fromJson({
          'zones': [
            {
              1: 'chave má',
              'todo': 0,
              'in_progress': 0,
              'done': 0,
              'cancelled': 0,
            },
          ],
          'shopping_needed': 0,
          'points_total': null,
          'ranking': [],
          'balances': null,
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('shopping_needed negativo lança, points_total negativo é aceite', () {
      expect(
        () => SpaceDashboard.fromJson({
          'zones': [],
          'shopping_needed': -1,
          'points_total': null,
          'ranking': [],
          'balances': null,
        }),
        throwsA(isA<FormatException>()),
      );
      final d = SpaceDashboard.fromJson({
        'zones': [],
        'shopping_needed': 0,
        'points_total': -50,
        'ranking': [],
        'balances': null,
      });
      expect(d.pointsTotal, -50);
    });

    test('Map<dynamic, dynamic> com chaves String é aceite', () {
      final zones = <dynamic>[
        <dynamic, dynamic>{
          'zone_id': null,
          'name': null,
          'todo': 0,
          'in_progress': 0,
          'done': 0,
          'cancelled': 0,
        },
      ];
      final d = SpaceDashboard.fromJson({
        'zones': zones,
        'shopping_needed': 0,
        'points_total': null,
        'ranking': <dynamic>[],
        'balances': null,
      });
      expect(d.zones.length, 1);
    });
  });

  group('DashboardRepository', () {
    test('my aceita Map com chaves String e devolve modelo', () async {
      final rpc = _FakeRpc({
        'open_tasks': 1,
        'due_soon': 0,
        'overdue': 0,
        'balance_cents': -10,
        'points': 5,
        'my_shopping_needed': 0,
      });
      final repo = DashboardRepository(rpc);
      final d = await repo.my('space-1');
      expect(d.openTasks, 1);
      expect(d.balanceCents, -10);
    });

    test(
      'my lança se a resposta for null, lista ou chave não String',
      () async {
        for (final bad in [
          null,
          [],
          'texto',
          {1: 'x'},
        ]) {
          final rpc = _FakeRpc(bad);
          final repo = DashboardRepository(rpc);
          expect(() => repo.my('s'), throwsA(isA<FormatException>()));
        }
      },
    );

    test('space aceita Map<dynamic, dynamic> com chaves String', () async {
      final raw = <dynamic, dynamic>{
        'zones': <dynamic>[],
        'shopping_needed': 2,
        'points_total': null,
        'ranking': <dynamic>[],
        'balances': null,
      };
      final rpc = _FakeRpc(raw);
      final repo = DashboardRepository(rpc);
      final d = await repo.space('space-1');
      expect(d.shoppingNeeded, 2);
      expect(d.pointsTotal, isNull);
      expect(d.balances, isNull);
    });

    test('space lança se a resposta não for mapa de chaves String', () async {
      final rpc = _FakeRpc({1: 'chave má'});
      final repo = DashboardRepository(rpc);
      expect(() => repo.space('s'), throwsA(isA<FormatException>()));
    });
  });

  group('cobertura de todos os campos', () {
    final invalid = isA<FormatException>()
        .having(
          (e) => e.message,
          'mensagem',
          AppLocalizationsPtPt().dashLoadError,
        )
        .having((e) => e.source, 'dados recebidos', isNull);

    test('recusa cada contagem negativa do painel pessoal e das zonas', () {
      for (final field in [
        'open_tasks',
        'due_soon',
        'overdue',
        'my_shopping_needed',
      ]) {
        expect(
          () => MyDashboard.fromJson({field: -1}),
          throwsA(invalid),
          reason: field,
        );
      }
      for (final field in ['todo', 'in_progress', 'done', 'cancelled']) {
        expect(
          () => ZoneSummary.fromJson({field: -1.0}),
          throwsA(invalid),
          reason: field,
        );
      }
    });

    test('recusa valores inválidos nos saldos, pontos e classificações', () {
      for (final bad in <Object>[
        12.9,
        -0.5,
        double.nan,
        double.negativeInfinity,
        double.infinity,
        '123',
        false,
        <Object>[],
        <String, Object>{},
        1e20,
        -1e20,
        9223372036854775808.0,
      ]) {
        for (final field in ['balance_cents', 'points']) {
          expect(
            () => MyDashboard.fromJson({field: bad}),
            throwsA(invalid),
            reason: '$field: $bad',
          );
        }
        expect(
          () => SpaceDashboard.fromJson({'points_total': bad}),
          throwsA(invalid),
        );
        expect(
          () => SpaceDashboard.fromJson({
            'ranking': [
              {'user_id': 'u1', 'total': bad},
            ],
          }),
          throwsA(invalid),
        );
        expect(
          () => SpaceDashboard.fromJson({
            'balances': [
              {'user_id': 'u1', 'balance_cents': bad},
            ],
          }),
          throwsA(invalid),
        );
      }
    });

    test('recusa listas inválidas em qualquer campo do espaço', () {
      for (final field in ['zones', 'ranking', 'balances']) {
        for (final bad in <Object>[
          'texto',
          <String, Object>{},
          [null],
          [1],
          [
            <dynamic, dynamic>{1: 'valor'},
          ],
        ]) {
          expect(
            () => SpaceDashboard.fromJson({field: bad}),
            throwsA(invalid),
            reason: '$field: $bad',
          );
        }
      }
    });

    test('o repositório preserva saldos privados, listas vazias e privacidade dos pontos', () async {
      final hidden = await DashboardRepository(
        _FakeRpc(<dynamic, dynamic>{
          'balances': null,
          'points_total': null,
          'zones': null,
          'ranking': null,
        }),
      ).space('s');
      expect(hidden.balances, isNull);
      expect(hidden.pointsTotal, isNull);
      expect(hidden.zones, isEmpty);
      expect(hidden.ranking, isEmpty);

      final empty = await DashboardRepository(
        _FakeRpc(<String, dynamic>{'balances': <Object>[], 'points_total': 0}),
      ).space('s');
      expect(empty.balances, isNotNull);
      expect(empty.balances, isEmpty);
      expect(empty.pointsTotal, 0);

      final visible = await DashboardRepository(
        _FakeRpc(<dynamic, dynamic>{
          'balances': [
            <dynamic, dynamic>{
              'user_id': 'u1',
              'balance_cents': -125.0,
              'display_name': '   ',
            },
          ],
        }),
      ).space('s');
      expect(visible.balances!.single.value, -125);
      expect(visible.balances!.single.displayName, isNull);
    });

    test('my aceita mapas dinâmicos e ambos os métodos recusam respostas inválidas', () async {
      final mine = await DashboardRepository(
        _FakeRpc(<dynamic, dynamic>{'balance_cents': -3, 'points': 2.0}),
      ).my('s');
      expect(mine.balanceCents, -3);
      expect(mine.points, 2);
      expect(mine.openTasks, 0);

      for (final bad in <Object?>[
        null,
        <Object>[],
        'texto',
        1,
        <dynamic, dynamic>{1: 'x'},
        <dynamic, dynamic>{'points': 1, 2: 'x'},
      ]) {
        final repo = DashboardRepository(_FakeRpc(bad));
        await expectLater(repo.my('s'), throwsA(invalid));
        await expectLater(repo.space('s'), throwsA(invalid));
      }
    });
  });
}
