import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/errors/friendly_error.dart';
import 'package:lumina/data/repositories/fairness_repository.dart';
import 'package:lumina/data/repositories/luma_repository.dart';
import 'package:lumina/data/repositories/maintenance_repository.dart';
import 'package:lumina/data/repositories/shopping_repository.dart';
import 'package:lumina/data/repositories/shopping_suggestions_repository.dart';
import 'package:lumina/data/supabase_client.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/fairness.dart';
import 'package:lumina/domain/models/maintenance.dart';
import 'package:lumina/domain/models/shopping_suggestion.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_server.dart';
import 'fakes.dart';
import 'space_life_fakes.dart';

void main() {
  group('um servidor por atualizar', () {
    final client = FakeServer({}).client;
    for (final (name, ask) in <(String, Future<void> Function())>[
      (
        'manutenção',
        () => SupabaseMaintenanceRepository(client).forSpace('s1'),
      ),
      ('modelos', () => SupabaseMaintenanceRepository(client).catalog()),
      ('carga', () => SupabaseFairnessRepository(client).forSpace('s1')),
      (
        'disponibilidade',
        () =>
            SupabaseFairnessRepository(client)
                .saveAvailability('s1', const Availability()),
      ),
      (
        'sugestões',
        () => SupabaseShoppingSuggestionsRepository(client).forSpace('s1'),
      ),
      (
        'não sugerir mais',
        () => SupabaseShoppingSuggestionsRepository(client).mute('s1', 'Leite'),
      ),
    ]) {
      test('$name: reconhece-se', () async {
        await expectLater(ask(), throwsA(predicate(isFeatureMissing)));
      });
    }
  });

  group('manutenção (0050)', () {
    test('pede os avisos antes de ler e junta tudo', () async {
      final server = FakeServer({
        'refresh_maintenance': 1,
        'maintenance_items': [
          {
            'id': 'm1',
            'zone_id': 'z1',
            'template_key': 'boiler',
            'title': 'Caldeira',
            'points': 10,
            'every_count': 12,
            'every_unit': 'month',
            'last_done_on': null,
            'next_due_on': '2026-12-28',
            'active': true,
          },
        ],
        'maintenance_proposals': [
          {
            'id': 'p1',
            'item_id': 'm1',
            'due_on': '2026-12-28',
            'maintenance_items': {'title': 'Caldeira'},
          },
        ],
      });
      final board = await SupabaseMaintenanceRepository(server.client)
          .forSpace('s1');
      expect(server.names.first, 'refresh_maintenance');
      expect(server.bodyOf('refresh_maintenance'), {'p_space': 's1'});
      final item = board.items.single;
      expect(
        (item.everyCount, item.everyUnit, item.nextDueOn, item.lastDoneOn),
        (12, MaintenanceUnit.month, DateTime(2026, 12, 28), null),
      );
      expect(board.proposals.single.title, 'Caldeira');
      final asked = server.urlOf('maintenance_proposals').queryParameters;
      expect(asked['maintenance_items.space_id'], 'eq.s1');
      expect(asked['status'], 'eq.pending');
    });

    test('criar manda só as colunas que o servidor deixa escrever', () async {
      final server = FakeServer({'maintenance_items': null});
      await SupabaseMaintenanceRepository(server.client).create(
        's1',
        MaintenanceDraft(
          title: ' Caldeira ',
          points: 5,
          everyCount: 1,
          everyUnit: MaintenanceUnit.week,
          templateKey: 'boiler',
          lastDoneOn: DateTime(2026, 12, 1),
        ),
      );
      expect(server.body, {
        'space_id': 's1',
        'template_key': 'boiler',
        'title': 'Caldeira',
        'points': 5,
        'every_count': 1,
        'every_unit': 'week',
        'zone_id': null,
        'last_done_on': '2026-12-01',
        'active': true,
      });
    });

    test('mudar não toca no modelo nem no espaço', () async {
      final server = FakeServer({
        'maintenance_items': [
          {'id': 'm1'},
        ],
      });
      await SupabaseMaintenanceRepository(server.client).update(
        'm1',
        const MaintenanceDraft(
          title: 'Caldeira',
          points: 5,
          everyCount: 1,
          everyUnit: MaintenanceUnit.day,
          templateKey: 'boiler',
        ),
      );
      final body = server.body! as Map;
      expect(body, isNot(contains('template_key')));
      expect(body, isNot(contains('space_id')));
    });

    test('mudar ou apagar sem permissão não passa em branco', () async {
      final repository = SupabaseMaintenanceRepository(
        FakeServer({'maintenance_items': <Object>[]}).client,
      );
      await expectLater(
        repository.remove('m1'),
        throwsA(isA<NoRowUpdatedException>()),
      );
    });

    test('aceitar e saltar', () async {
      final server = FakeServer({
        'accept_maintenance': 't1',
        'skip_maintenance': '2027-02-01',
      });
      final repository = SupabaseMaintenanceRepository(server.client);
      await repository.accept('p1');
      expect(server.body, {'p_proposal': 'p1'});
      await repository.accept('p1', assigneeId: 'u2');
      expect(server.body, {'p_proposal': 'p1', 'p_assignee': 'u2'});
      await repository.skip('p1');
      expect(server.body, {'p_proposal': 'p1'});
      await repository.skip('p1', next: DateTime(2027, 2, 1));
      expect(server.body, {'p_proposal': 'p1', 'p_next': '2027-02-01'});
    });

    test('lê os modelos', () async {
      final catalog = await SupabaseMaintenanceRepository(
        FakeServer({
          'maintenance_catalog': [
            {
              'key': 'pest_control',
              'space_kind': 'warehouse',
              'every_count': 3,
              'every_unit': 'month',
            },
          ],
        }).client,
      ).catalog();
      expect(catalog.single.spaceKind, SpaceKind.warehouse);
      expect(catalog.single.everyCount, 3);
    });
  });

  group('distribuição justa (0051)', () {
    test('pede a proposta justa e troca a pessoa', () async {
      final rpc = FakeDashRpc()..responses['luma_propose_fair'] = 'p1';
      final repository = LumaRepository(rpc);
      final day = DateTime(2026, 12, 28);
      expect(await repository.propose('s1', day, day), 'p1');
      expect(rpc.calls, ['luma_propose_fair:s1']);

      final server = FakeServer({'luma_reassign_item': null});
      await LumaRepository(SupabaseRpcClient(server.client))
          .reassign('i1', 'u2');
      expect(server.body, {'p_item': 'i1', 'p_user': 'u2'});
    });

    test('num servidor sem a 0051, volta à proposta de sempre', () async {
      final rpc = FakeDashRpc()
        ..errors['luma_propose_fair'] = missingFunction
        ..responses['luma_propose'] = 'p1';
      final day = DateTime(2026, 12, 28);
      expect(await LumaRepository(rpc).propose('s1', day, day), 'p1');
      expect(rpc.calls, ['luma_propose_fair:s1', 'luma_propose:s1']);
    });

    test('uma recusa não se contorna com a proposta antiga', () async {
      final rpc = FakeDashRpc()
        ..errors['luma_propose_fair'] = const PostgrestException(
          message: 'Só admins',
          code: '42501',
        );
      final day = DateTime(2026, 12, 28);
      await expectLater(
        LumaRepository(rpc).propose('s1', day, day),
        throwsA(isA<PostgrestException>()),
      );
      expect(rpc.calls, ['luma_propose_fair:s1']);
    });

    test('lê a carga que o servidor deixa ver', () async {
      final fairness = await SupabaseFairnessRepository(
        FakeServer({
          'luma_workload': [
            {
              'user_id': 'u1',
              'conceived': 10,
              'planned': 20,
              'executed': 30,
              'total': 24.5,
              'level': 'little',
            },
          ],
        }).client,
      ).forSpace('s1');
      final mine = fairness.workloads.single;
      expect((mine.total, mine.level), (24.5, AvailabilityLevel.little));
      // Sem linha gravada, a pessoa tem todo o tempo.
      expect(fairness.availability.level, AvailabilityLevel.all);
    });

    test('grava a disponibilidade sem dizer de quem é', () async {
      final server = FakeServer({'member_availability': null});
      await SupabaseFairnessRepository(server.client).saveAvailability(
        's1',
        Availability(
          level: AvailabilityLevel.half,
          awayFrom: DateTime(2026, 12, 28),
          awayUntil: DateTime(2027, 1, 3),
        ),
      );
      expect(server.body, {
        'space_id': 's1',
        'level': 'half',
        'away_from': '2026-12-28',
        'away_until': '2027-01-03',
      });
      expect(server.url.queryParameters['on_conflict'], 'space_id,user_id');
    });
  });

  group('compras sugeridas (0052)', () {
    test('lê as sugestões', () async {
      final suggestions = await SupabaseShoppingSuggestionsRepository(
        FakeServer({
          'suggest_shopping': [
            {
              'kind': 'expense',
              'name': 'Café',
              'quantity': 1.5,
              'unit': 'kg',
              'every_days': 20,
              'last_bought_on': '2026-12-26',
              'task_id': null,
              'shopping_item_id': 'i1',
            },
          ],
        }).client,
      ).forSpace('s1');
      final one = suggestions.single;
      expect(
        (one.kind, one.quantity, one.unit, one.shoppingItemId),
        (SuggestionKind.expense, 1.5, 'kg', 'i1'),
      );
    });

    test('«Não sugerir mais» duas vezes dá o mesmo resultado', () async {
      final server = FakeServer({})..refusals['shopping_mutes'] = '23505';
      await SupabaseShoppingSuggestionsRepository(server.client)
          .mute('s1', 'Leite');
      expect(server.body, {'space_id': 's1', 'name': 'Leite'});

      server.refusals['shopping_mutes'] = '42501';
      await expectLater(
        SupabaseShoppingSuggestionsRepository(server.client)
            .mute('s1', 'Leite'),
        throwsA(isA<PostgrestException>()),
      );
    });

    test('o artigo leva a quantidade e a unidade', () {
      expect(
        createShoppingPayload(
          spaceId: 's1',
          name: 'Leite',
          quantity: 6,
          unit: 'l',
        ),
        {'space_id': 's1', 'name': 'Leite', 'quantity': 6, 'unit': 'l'},
      );
    });
  });
}
