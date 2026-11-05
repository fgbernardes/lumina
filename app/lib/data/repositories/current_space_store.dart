import 'package:shared_preferences/shared_preferences.dart';

/// Guarda o espaço escolhido por utilizador, para sobreviver a reinícios.
abstract class CurrentSpaceStore {
  Future<String?> read(String userId);
  Future<void> write(String userId, String spaceId);
  Future<void> clear(String userId);
}

/// Chave por utilizador: cada conta no mesmo aparelho tem o seu espaço.
String currentSpaceKey(String userId) => 'current_space.$userId';

class PrefsCurrentSpaceStore implements CurrentSpaceStore {
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<String?> read(String userId) async =>
      (await _prefs).getString(currentSpaceKey(userId));

  @override
  Future<void> write(String userId, String spaceId) async {
    await (await _prefs).setString(currentSpaceKey(userId), spaceId);
  }

  @override
  Future<void> clear(String userId) async {
    await (await _prefs).remove(currentSpaceKey(userId));
  }
}

/// Versão em memória (testes).
class MemoryCurrentSpaceStore implements CurrentSpaceStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String userId) async => values[userId];

  @override
  Future<void> write(String userId, String spaceId) async =>
      values[userId] = spaceId;

  @override
  Future<void> clear(String userId) async => values.remove(userId);
}
