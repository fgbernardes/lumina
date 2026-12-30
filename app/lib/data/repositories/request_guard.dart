import 'dart:convert';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

final _random = Random.secure();

String _uuid() {
  final bytes = List.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final result = StringBuffer();
  for (var i = 0; i < bytes.length; i++) {
    if (const {4, 6, 8, 10}.contains(i)) result.write('-');
    result.write(bytes[i].toRadixString(16).padLeft(2, '0'));
  }
  return result.toString();
}

/// Uma resposta intermédia ou ilegível não confirma se o servidor gravou.
bool _uncertain(PostgrestException error) {
  final code = error.code;
  if (code == null || code.isEmpty) return true;
  final http = int.tryParse(code);
  if (code.length == 3 && http != null) {
    return http < 400 || http == 408 || http == 429 || http >= 500;
  }
  // Ligação perdida ou servidor interrompido durante o pedido.
  return code.startsWith('08') || code == '57P01' || code == '57P02';
}

/// Uma instância por operação. A chave inclui a conta e todo o pedido já copiado.
class RequestGuard<T> {
  final _running = <String, Future<T>>{};
  final _pending = <String, String>{};

  Future<T> run(
    String? Function() account,
    Map<String, dynamic> params,
    Future<String> Function(String) write,
    Future<T> Function(String) read,
    Future<T> Function() legacy,
  ) {
    final user = account();
    void checkAccount() {
      if (account() != user) throw StateError('Sessão inválida');
    }

    final key = jsonEncode([user, params]);
    return _running.putIfAbsent(key, () async {
      final previous = _pending[key];
      final id = previous ?? _uuid();
      try {
        final String result;
        try {
          checkAccount();
          result = await write(id);
        } on PostgrestException catch (e) {
          if (_uncertain(e)) {
            _pending[key] = id;
            rethrow;
          }
          if (e.code != 'PGRST202' || previous != null) rethrow;
          checkAccount();
          final value = await legacy();
          checkAccount();
          return value;
        } catch (_) {
          _pending[key] = id;
          rethrow;
        }
        // Uma falha de leitura nunca autoriza uma segunda escrita antiga.
        _pending[key] = id;
        checkAccount();
        final value = await read(result);
        checkAccount();
        _pending.remove(key);
        return value;
      } finally {
        _running.remove(key);
      }
    });
  }
}
