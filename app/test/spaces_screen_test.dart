import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/space.dart';
import 'package:lumina/features/spaces/spaces_screen.dart';

import 'fakes.dart';

Widget _screen(FakeSpaces spaces, {FakeAuth? auth}) => scoped(
  localized(child: const SpacesScreen()),
  spaces: spaces,
  auth: auth ?? FakeAuth(signedIn: true),
);

void main() {
  testWidgets('mostra carregamento e depois a lista ordenada', (tester) async {
    final spaces = FakeSpaces([casa, garagem])..gate = Completer<void>();
    await tester.pumpWidget(_screen(spaces));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    spaces.gate!.complete();
    await tester.pumpAndSettle();
    final titles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title as Text).data)
        .toList();
    expect(titles, ['Arrumos', 'Casa da Graça']);
    expect(find.text('Casa · Admin'), findsOneWidget);
    expect(find.text('Garagem · Membro'), findsOneWidget);
  });

  testWidgets('estado vazio', (tester) async {
    await tester.pumpWidget(_screen(FakeSpaces()));
    await tester.pumpAndSettle();
    expect(
      find.text('Ainda não tens espaços. Cria o primeiro.'),
      findsOneWidget,
    );
  });

  testWidgets('erro com botão para tentar outra vez', (tester) async {
    final spaces = FakeSpaces([casa])..listError = Exception('rede');
    await tester.pumpWidget(_screen(spaces));
    await tester.pumpAndSettle();
    expect(find.text('Não deu para carregar os espaços.'), findsOneWidget);
    spaces.listError = null;
    await tester.tap(find.text('Tentar outra vez'));
    await tester.pumpAndSettle();
    expect(find.text('Casa da Graça'), findsOneWidget);
  });

  testWidgets('cria espaço, atualiza a lista e fica selecionado', (
    tester,
  ) async {
    final spaces = FakeSpaces();
    await tester.pumpWidget(_screen(spaces));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('space-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('space-create-submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('O nome tem de ter entre 1 e 80 caracteres.'),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const Key('space-name')), 'Escritório');
    await tester.tap(find.byKey(const Key('space-create-submit')));
    await tester.pumpAndSettle();
    expect(spaces.spaces.single.kind, SpaceKind.house);
    expect(find.text('Escritório'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('erro ao criar fica no diálogo', (tester) async {
    final spaces = FakeSpaces()..createError = Exception('rls');
    await tester.pumpWidget(_screen(spaces));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('space-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('space-name')), 'X');
    await tester.tap(find.byKey(const Key('space-create-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Não deu para criar o espaço.'), findsOneWidget);
  });

  testWidgets('selecionar espaço marca-o', (tester) async {
    await tester.pumpWidget(_screen(FakeSpaces([casa])));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Casa da Graça'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('sair chama signOut', (tester) async {
    final auth = FakeAuth(signedIn: true);
    await tester.pumpWidget(_screen(FakeSpaces(), auth: auth));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sair'));
    expect(auth.calls, ['signOut']);
  });

  testWidgets('aceita um convite e escolhe o espaço', (tester) async {
    final invites = FakeSpaceInvites(acceptResult: 's-inv');
    await tester.pumpWidget(
      scoped(
        localized(child: const SpacesScreen()),
        spaces: FakeSpaces(),
        auth: FakeAuth(signedIn: true),
        invites: invites,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('space-accept-invite')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('space-accept-token')),
      'tok-xyz',
    );
    await tester.tap(find.byKey(const Key('space-accept-submit')));
    await tester.pumpAndSettle();
    expect(invites.calls, contains('accept:tok-xyz'));
    final c = ProviderScope.containerOf(
      tester.element(find.byType(SpacesScreen)),
    );
    expect(c.read(currentSpaceProvider), 's-inv');
  });

  testWidgets('convite inválido fica no diálogo', (tester) async {
    final invites = FakeSpaceInvites()..acceptError = StateError('bad');
    await tester.pumpWidget(
      scoped(
        localized(child: const SpacesScreen()),
        spaces: FakeSpaces(),
        auth: FakeAuth(signedIn: true),
        invites: invites,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('space-accept-invite')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('space-accept-token')), 'nao');
    await tester.tap(find.byKey(const Key('space-accept-submit')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Não deu para aceitar o convite. Confirma o código e se ainda é válido.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('colar ligação completa do convite envia só o código', (
    tester,
  ) async {
    final invites = FakeSpaceInvites(acceptResult: 's-inv');
    await tester.pumpWidget(
      scoped(
        localized(child: const SpacesScreen()),
        spaces: FakeSpaces(),
        auth: FakeAuth(signedIn: true),
        invites: invites,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('space-accept-invite')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('space-accept-token')),
      '  com.culturagratis.lumina://invite/tok-link  ',
    );
    await tester.tap(find.byKey(const Key('space-accept-submit')));
    await tester.pumpAndSettle();
    expect(invites.calls, contains('accept:tok-link'));
  });

  testWidgets('esquema inválido no convite não chama o repositório', (
    tester,
  ) async {
    final invites = FakeSpaceInvites(acceptResult: 's-inv');
    await tester.pumpWidget(
      scoped(
        localized(child: const SpacesScreen()),
        spaces: FakeSpaces(),
        auth: FakeAuth(signedIn: true),
        invites: invites,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('space-accept-invite')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('space-accept-token')),
      'javascript://invite/tok-bad',
    );
    await tester.tap(find.byKey(const Key('space-accept-submit')));
    await tester.pumpAndSettle();
    expect(invites.calls, isEmpty);
  });

  testWidgets(
    'R-24: só owner renomeia (1..80) e apaga espaço confirmando nome exato e limpando espaço atual',
    (tester) async {
      final spaces = FakeSpaces([
        const SpaceSummary(
          id: 's-own',
          name: 'Casa Graça',
          kind: SpaceKind.house,
          role: SpaceRole.admin,
          relationship: 'owner',
        ),
        const SpaceSummary(
          id: 's-adm',
          name: 'Garagem',
          kind: SpaceKind.garage,
          role: SpaceRole.admin,
          relationship: 'resident',
        ),
      ]);
      await tester.pumpWidget(
        scoped(
          localized(child: const SpacesScreen()),
          auth: FakeAuth(signedIn: true),
          spaces: spaces,
        ),
      );
      final ctx = tester.element(find.byType(SpacesScreen));
      await ProviderScope.containerOf(ctx)
          .read(currentSpaceProvider.notifier)
          .select('s-own');
      await tester.pumpAndSettle();

      // Admin não owner não tem ações de gestão S3
      expect(find.byKey(const Key('space-actions-s-adm')), findsNothing);
      expect(find.byKey(const Key('space-actions-s-own')), findsOneWidget);

      // Renomear com validação 1..80
      await tester.tap(find.byKey(const Key('space-actions-s-own')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('space-rename-s-own')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('space-rename-field')),
        '   ',
      );
      await tester.tap(find.byKey(const Key('space-rename-save')));
      await tester.pump();
      expect(
        find.text('O nome tem de ter entre 1 e 80 caracteres.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const Key('space-rename-field')),
        'Casa Nova',
      );
      await tester.tap(find.byKey(const Key('space-rename-save')));
      await tester.pumpAndSettle();
      expect(spaces.renameCalls.single.name, 'Casa Nova');
      expect(find.text('Casa Nova'), findsOneWidget);

      // Apagar exige nome exato e limpa espaço atual
      await tester.tap(find.byKey(const Key('space-actions-s-own')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('space-delete-s-own')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('space-delete-confirm-field')),
        'Errado',
      );
      await tester.tap(find.byKey(const Key('space-delete-confirm')));
      await tester.pump();
      expect(
        find.text('Escreve o nome exato do espaço para confirmar.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const Key('space-delete-confirm-field')),
        'Casa Nova',
      );
      await tester.tap(find.byKey(const Key('space-delete-confirm')));
      await tester.pumpAndSettle();
      expect(spaces.deleteCalls, ['s-own']);
      expect(ProviderScope.containerOf(ctx).read(currentSpaceProvider), isNull);
    },
  );
}
