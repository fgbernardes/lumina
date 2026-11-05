import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/current_space_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('chave por utilizador', () {
    expect(currentSpaceKey('u1'), 'current_space.u1');
    expect(currentSpaceKey('u1'), isNot(currentSpaceKey('u2')));
  });

  test('PrefsCurrentSpaceStore grava, lê e limpa por utilizador', () async {
    final store = PrefsCurrentSpaceStore();
    expect(await store.read('u1'), isNull);
    await store.write('u1', 's1');
    await store.write('u2', 's2');
    expect(await store.read('u1'), 's1');
    expect(await store.read('u2'), 's2');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('current_space.u1'), 's1');
    await store.clear('u1');
    expect(await store.read('u1'), isNull);
    expect(await store.read('u2'), 's2');
  });

  test('MemoryCurrentSpaceStore', () async {
    final store = MemoryCurrentSpaceStore();
    await store.write('u1', 's1');
    expect(await store.read('u1'), 's1');
    await store.clear('u1');
    expect(await store.read('u1'), isNull);
  });
}
