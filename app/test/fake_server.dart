import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Um servidor que responde [replies] por tabela ou função e anota os pedidos.
class FakeServer {
  FakeServer(this.replies);

  /// Sem o nome, o servidor não conhece essa tabela ou função.
  final Map<String, Object?> replies;

  /// Código de erro com que recusa os pedidos a um nome.
  final refusals = <String, String>{};
  final asked = <http.Request>[];

  static String _name(http.Request request) => request.url.pathSegments.last;

  late final client = SupabaseClient(
    'http://localhost',
    'chave',
    httpClient: MockClient((request) async {
      asked.add(request);
      if (replies[_name(request)] case final Exception error) throw error;
      final name = _name(request);
      http.Response reply(int status, Object? body) => http.Response(
        jsonEncode(body),
        status,
        headers: const {'content-type': 'application/json; charset=utf-8'},
        request: request,
      );
      if (refusals[name] case final code?) {
        return reply(400, {'code': code, 'message': 'recusado'});
      }
      if (!replies.containsKey(name)) {
        return reply(404, {
          'code': request.url.path.contains('/rpc/') ? 'PGRST202' : 'PGRST205',
          'message': 'schema cache',
        });
      }
      return reply(200, replies[name]);
    }),
  );

  Object? get body => jsonDecode(asked.last.body);
  Uri get url => asked.last.url;

  List<String> get names => [for (final request in asked) _name(request)];
  Object? bodyOf(String name) =>
      jsonDecode(asked.lastWhere((r) => _name(r) == name).body);
  Uri urlOf(String name) => asked.lastWhere((r) => _name(r) == name).url;
}
