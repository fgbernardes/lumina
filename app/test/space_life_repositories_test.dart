import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lumina/core/errors/friendly_error.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/data/repositories/children_repository.dart';
import 'package:lumina/data/repositories/decor_access_repository.dart';
import 'package:lumina/data/repositories/editions_repository.dart';
import 'package:lumina/data/repositories/goals_repository.dart';
import 'package:lumina/data/repositories/space_animals_repository.dart';
import 'package:lumina/domain/models/avatar_defaults.dart';
import 'package:lumina/domain/models/avatar_recipe.dart';
import 'package:lumina/domain/models/child_profile.dart';
import 'package:lumina/domain/models/decor_access.dart';
import 'package:lumina/domain/models/space_animal.dart';
import 'package:lumina/domain/models/space_edition.dart';
import 'package:lumina/domain/models/zone_decoration.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'space_life_fakes.dart';

/// Um servidor que responde [replies] por tabela ou função e anota os pedidos.
class _Server {
  _Server(this.replies);

  /// Nulo: o servidor não conhece esse nome.
  final Map<String, Object?> replies;
  final asked = <http.Request>[];

  late final client = SupabaseClient(
    'http://localhost',
    'chave',
    httpClient: MockClient((request) async {
      asked.add(request);
      final name = request.url.pathSegments.last;
      const json = {'content-type': 'application/json; charset=utf-8'};
      if (!replies.containsKey(name)) {
        return http.Response(
          jsonEncode({
            'code': request.url.path.contains('/rpc/')
                ? 'PGRST202'
                : 'PGRST205',
            'message': 'schema cache',
          }),
          404,
          headers: json,
          request: request,
        );
      }
      return http.Response(
        jsonEncode(replies[name]),
        200,
        headers: json,
        request: request,
      );
    }),
  );

  Object? get body => jsonDecode(asked.last.body);
  Uri get url => asked.last.url;
}

void main() {
  final t = AppLocalizationsPtPt();

  group('um servidor por atualizar', () {
    final server = _Server({}).client;
    for (final (name, ask) in <(String, Future<void> Function())>[
      ('objetivos', () => SupabaseGoalsRepository(server).forSpace('s1')),
      (
        'escolher um objetivo',
        () => SupabaseGoalsRepository(server).choose('s1', 'light_week'),
      ),
      (
        'animais',
        () => SupabaseSpaceAnimalsRepository(server).listForSpace('s1'),
      ),
      ('crianças', () => SupabaseChildrenRepository(server).listForSpace('s1')),
      ('edição', () => SupabaseEditionsRepository(server).forSpace('s1')),
      (
        'convite da edição',
        () =>
            SupabaseEditionsRepository(server)
                .invite('s1', name: 'Ana', email: 'ana@exemplo.pt'),
      ),
      ('resgate', () => SupabaseEditionsRepository(server).redeem('AVAANA1')),
      ('catálogo', () => SupabaseDecorAccessRepository(server).forSpace('s1')),
    ]) {
      test('$name: reconhece-se e explica-se', () async {
        Object? error;
        try {
          await ask();
        } catch (e) {
          error = e;
        }
        expect(isFeatureMissing(error), isTrue, reason: '$error');
        expect(
          friendlyErrorMessage(t, error!, fallback: 'outra'),
          t.featureMissingTitle,
        );
      });
    }

    test('uma recusa ou uma falha de rede não são falta de atualização', () {
      for (final error in [
        const PostgrestException(message: 'x', code: '42501'),
        const PostgrestException(message: 'x', code: '23514'),
        const PostgrestException(message: 'x'),
        Exception('SocketException'),
        null,
      ]) {
        expect(isFeatureMissing(error), isFalse, reason: '$error');
      }
      // O interruptor desligado, sim.
      expect(
        isFeatureMissing(const PostgrestException(message: 'x', code: '0A000')),
        isTrue,
      );
    });
  });

  group('objetivos', () {
    test('junta o catálogo ao que o espaço escolheu', () async {
      final server = _Server({
        'goal_catalog': [
          for (final (key, reward) in [
            ('light_week', 'plant_daisy'),
            ('happy_garden', 'watering_can'),
            ('tidy_garage', 'tool_board'),
            ('full_pantry', 'fruit_basket'),
          ])
            {'key': key, 'target': 10, 'reward_key': reward},
        ],
        'space_goals': [
          {
            'goal_key': 'light_week',
            'target': 8,
            'progress': 3,
            'paused_at': null,
            'completed_at': null,
          },
          {
            'goal_key': 'happy_garden',
            'target': 10,
            'progress': 1,
            'paused_at': '2026-12-01T10:00:00Z',
            'completed_at': null,
          },
          {
            'goal_key': 'tidy_garage',
            'target': 10,
            'progress': 10,
            'paused_at': null,
            'completed_at': '2026-12-01T10:00:00Z',
          },
        ],
        'feature_flags': [
          {'enabled': true},
        ],
      });
      final goals = await SupabaseGoalsRepository(server.client).forSpace('s1');
      expect(goals.enabled, isTrue);
      expect(goals.chosen.map((g) => (g.key, g.paused)), [
        ('light_week', false),
        ('happy_garden', true),
      ]);
      expect((goals.goals.first.progress, goals.goals.first.target), (3, 8));
      expect(goals.done.single.rewardKey, 'tool_board');
      expect(goals.available.single.key, 'full_pantry');
    });

    test('sem interruptor, ou com ele desligado, não se escolhem', () {
      for (final flags in [
        <Map<String, dynamic>>[],
        [
          {'enabled': false},
        ],
      ]) {
        expect(
          goalsFromRows(
            catalog: const [],
            chosen: const [],
            flags: flags,
          ).enabled,
          isFalse,
        );
      }
    });

    test('escolher e pôr em pausa usam as funções do servidor', () async {
      final server = _Server({
        'choose_space_goal': 'id',
        'pause_space_goal': null,
      });
      final repository = SupabaseGoalsRepository(server.client);
      await repository.choose('s1', 'light_week');
      expect(server.body, {'p_space': 's1', 'p_goal': 'light_week'});
      await repository.pause('s1', 'light_week');
      expect(server.url.path, endsWith('/rpc/pause_space_goal'));
    });
  });

  group('animais', () {
    final row = {
      'id': 'a1',
      'species': 'gato',
      'name': 'Tareco',
      'zone_id': 'z1',
      'recipe': null,
      'petted_at': '2026-12-27T08:00:00+00:00',
      'played_at': '2026-12-27T09:00:00+00:00',
      'fed_at': null,
    };

    test('lê a última atenção, e sem ela dorme', () {
      final animal = animalFromRow(row);
      expect(animal.moodAt(DateTime.utc(2026, 12, 27, 10)), AnimalAction.play);
      expect(animal.moodAt(DateTime.utc(2026, 12, 27, 15)), isNull);
      expect(animal.look.species, 'gato');
    });

    test('uma receita guardada fica, e uma estragada não rebenta', () {
      final recipe = defaultAnimalAvatar('outro', species: 'gato');
      expect(animalFromRow({...row, 'recipe': recipe.toJson()}).look, recipe);
      expect(
        animalFromRow({...row, 'recipe': defaultPersonAvatar('u1').toJson()})
            .recipe,
        isNull,
      );
    });

    test('dar atenção e mudar de divisão são funções para todos', () async {
      final server = _Server({
        'interact_with_animal': null,
        'move_animal': null,
      });
      final repository = SupabaseSpaceAnimalsRepository(server.client);
      for (final action in AnimalAction.values) {
        await repository.interact('a1', action);
        expect(server.body, {'p_animal': 'a1', 'p_action': action.name});
      }
      expect(AnimalAction.values.map((a) => a.name), ['pet', 'play', 'feed']);
      await repository.move('a1', null);
      expect(server.body, {'p_animal': 'a1', 'p_zone': null});
    });

    test('mudar um animal que já lá não está é um erro', () {
      expect(
        SupabaseSpaceAnimalsRepository(
          _Server({'space_animals': <Object>[]}).client,
        ).rename('a1', 'Bolota'),
        throwsA(isA<NoRowUpdatedException>()),
      );
    });
  });

  group('crianças', () {
    test('só se envia o nome: nem email, nem idade', () async {
      final server = _Server({'child_profiles': null});
      await SupabaseChildrenRepository(server.client).add('s1', ' Zé ');
      expect(server.body, {'space_id': 's1', 'name': 'Zé'});
    });

    test('lê as tarefas e desenha uma criança de origem', () {
      final child = childFromRow({
        'id': 'c1',
        'name': 'Zé',
        'recipe': null,
        'child_tasks': [
          {'id': 't1', 'title': 'Pôr a mesa', 'status': 'done'},
          {'id': 't2', 'title': 'Regar', 'status': 'do_futuro'},
        ],
      });
      expect(child.tasks.map((t) => t.status), [
        ChildTaskStatus.done,
        ChildTaskStatus.todo,
      ]);
      expect(child.look.ageBand, AvatarAgeBand.crianca);
      final hair = {
        for (var i = 0; i < 200; i++)
          ChildProfile(id: 'c$i', name: 'Zé').look.colors.hair,
      };
      expect(hair, isNot(contains('cabelo-grisalho')));
      expect(hair, isNot(contains('cabelo-branco')));
    });
  });

  group('edições', () {
    test('a pré-visualização é AVA, o nome e um número', () {
      const edition = SpaceEdition();
      expect(previewEditionCode(edition, 'Maria'), 'AVAMARIA1');
      expect(previewEditionCode(edition, ' João  Conceição '), isNot(isNull));
      expect(
        previewEditionCode(edition, 'João Conceição'),
        'AVAJOAOCONCEICAO1',
      );
      expect(previewEditionCode(edition, "D'Ávila-Sá"), 'AVADAVILASA1');
      expect(previewEditionCode(edition, ' - '), isNull);
    });

    test('um código aceita-se escrito de qualquer maneira', () {
      expect(normalizeEditionCode(' ava maria1 '), 'AVAMARIA1');
      expect(isEditionCodeValid('avamaria1'), isTrue);
      for (final wrong in ['', 'AVA', 'AVA!MARIA', 'https://x.pt']) {
        expect(isEditionCodeValid(wrong), isFalse, reason: wrong);
      }
    });

    test('lê uma linha, uma lista ou nada', () {
      expect(editionFromReply(null), isNull);
      expect(editionFromReply(<Object>[]), isNull);
      expect(editionFromReply({'name': null, 'code_prefix': null}), isNull);
      final edition = editionFromReply([
        {'name': 'Lumina AVA', 'code_prefix': 'AVA'},
      ])!;
      expect((edition.name, edition.codePrefix), ('Lumina AVA', 'AVA'));
      expect(textFromReply('AVAANA1', 'code'), 'AVAANA1');
      expect(textFromReply({'code': 'AVAANA1'}, 'code'), 'AVAANA1');
      expect(textFromReply('', 'code'), isNull);
    });

    test('convida com o nome e o email limpos', () async {
      final server = _Server({EditionRpc.invite: 'AVAANA2'});
      expect(
        await SupabaseEditionsRepository(server.client)
            .invite('s1', name: ' Ana ', email: ' Ana@Exemplo.pt '),
        'AVAANA2',
      );
      expect(server.body, {
        'p_space': 's1',
        'p_name': 'Ana',
        'p_email': 'ana@exemplo.pt',
      });
    });
  });

  test('o catálogo diz o que é premium e o que se ganhou', () async {
    final server = _Server({
      'decor_catalog': [
        {'key': 'sofa_2'},
      ],
      'space_unlocks': [
        {'item_key': 'tool_board'},
      ],
    });
    final access = await SupabaseDecorAccessRepository(server.client)
        .forSpace('s1');
    expect(access.premium, {'sofa_2'});
    expect(access.offers(DecorItem.toolBoard), isTrue);
    expect(access.offers(DecorItem.daisy), isFalse);
    expect(DecorAccess.none.offers(DecorItem.sofa), isTrue);
  });

  test('os objetivos de teste são os da migração', () {
    expect(freshGoals.map((g) => (g.key, g.target, g.rewardKey)), [
      ('light_week', 10, 'plant_daisy'),
      ('happy_garden', 2, 'watering_can'),
      ('tidy_garage', 5, 'tool_board'),
      ('full_pantry', 15, 'fruit_basket'),
    ]);
  });
}
