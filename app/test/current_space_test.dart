import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/current_space_store.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/features/spaces/spaces_screen.dart';

import 'fakes.dart';

ProviderContainer _container(
  FakeAuth auth,
  FakeSpaces spaces,
  CurrentSpaceStore store,
) => ProviderContainer(
  overrides: [
    authRepositoryProvider.overrideWithValue(auth),
    mySpacesRepositoryProvider.overrideWithValue(spaces),
    currentSpaceStoreProvider.overrideWithValue(store),
  ],
);

void main() {
  test('select grava o espaço para o utilizador', () async {
    final store = MemoryCurrentSpaceStore();
    final c = _container(FakeAuth(signedIn: true), FakeSpaces(), store);
    addTearDown(c.dispose);
    await c.read(currentSpaceProvider.notifier).select('s1');
    expect(c.read(currentSpaceProvider), 's1');
    expect(store.values, {'u1': 's1'});
    await c.read(currentSpaceProvider.notifier).select(null);
    expect(store.values, isEmpty);
  });

  test('restore repõe o espaço se ainda és membro', () async {
    final store = MemoryCurrentSpaceStore()..values['u1'] = 's1';
    final c = _container(FakeAuth(signedIn: true), FakeSpaces([casa]), store);
    addTearDown(c.dispose);
    expect(await c.read(currentSpaceProvider.notifier).restore(), 's1');
    expect(c.read(currentSpaceProvider), 's1');
  });

  test('restore apaga o espaço se já não és membro', () async {
    final store = MemoryCurrentSpaceStore()..values['u1'] = 's9';
    final c = _container(FakeAuth(signedIn: true), FakeSpaces([casa]), store);
    addTearDown(c.dispose);
    expect(await c.read(currentSpaceProvider.notifier).restore(), isNull);
    expect(c.read(currentSpaceProvider), isNull);
    expect(store.values, isEmpty);
  });

  test('restore sem nada gravado não consulta os espaços', () async {
    final spaces = FakeSpaces([casa]);
    final c = _container(
      FakeAuth(signedIn: true),
      spaces,
      MemoryCurrentSpaceStore(),
    );
    addTearDown(c.dispose);
    expect(await c.read(currentSpaceProvider.notifier).restore(), isNull);
    expect(spaces.listCalls, 0);
  });

  test('restore sem sessão devolve null', () async {
    final store = MemoryCurrentSpaceStore()..values['u1'] = 's1';
    final c = _container(FakeAuth(), FakeSpaces([casa]), store);
    addTearDown(c.dispose);
    expect(await c.read(currentSpaceProvider.notifier).restore(), isNull);
    expect(store.values, {'u1': 's1'});
  });

  test('erro a listar mantém o espaço gravado', () async {
    final store = MemoryCurrentSpaceStore()..values['u1'] = 's1';
    final spaces = FakeSpaces([casa])..listError = Exception('rede');
    final c = _container(FakeAuth(signedIn: true), spaces, store);
    addTearDown(c.dispose);
    await expectLater(
      c.read(currentSpaceProvider.notifier).restore(),
      throwsException,
    );
    expect(store.values, {'u1': 's1'});
  });

  testWidgets('sair limpa o espaço gravado', (tester) async {
    final store = MemoryCurrentSpaceStore()..values['u1'] = 's1';
    final auth = FakeAuth(signedIn: true);
    await tester.pumpWidget(
      scoped(
        localized(child: const SpacesScreen()),
        auth: auth,
        spaces: FakeSpaces([casa]),
        store: store,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.logout));
    await tester.pumpAndSettle();
    expect(store.values, isEmpty);
    expect(auth.calls, ['signOut']);
  });

  test(
    'S15: restore limpa state anterior quando não há espaço gravado',
    () async {
      final store = MemoryCurrentSpaceStore();
      final c = _container(FakeAuth(signedIn: true), FakeSpaces([casa]), store);
      addTearDown(c.dispose);
      await c.read(currentSpaceProvider.notifier).select('s1');
      await store.clear('u1');
      expect(await c.read(currentSpaceProvider.notifier).restore(), isNull);
      expect(c.read(currentSpaceProvider), isNull);
    },
  );
}
