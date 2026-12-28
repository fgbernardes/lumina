import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

/// Quanto se espera pela rede antes de desistir e dar uma saída à pessoa (C4).
const networkDeadline = Duration(seconds: 15);

/// Limite para a leitura inteira de um ecrã. O cliente do Supabase repete
/// sozinho as leituras que falham e as listas longas vêm em várias páginas:
/// com o limite só em cada pedido, a espera podia passar de um minuto.
extension DeadlineRef on Ref {
  Future<T> withDeadline<T>(Future<T> Function() read) {
    final result = Completer<T>();
    final timer = Timer(networkDeadline, () {
      if (!result.isCompleted) {
        result.completeError(
          TimeoutException(null, networkDeadline),
          StackTrace.current,
        );
      }
    });
    // Sem ninguém a ver, não fica um relógio a contar.
    onDispose(timer.cancel);
    read().then(
      (value) {
        timer.cancel();
        if (!result.isCompleted) result.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        timer.cancel();
        if (!result.isCompleted) result.completeError(error, stack);
      },
    );
    return result.future;
  }
}

/// Cliente HTTP com limite de tempo por pedido, do envio ao último byte.
/// Cobre o que não passa por um provider de leitura: guardar, apagar, entrar.
class DeadlineHttpClient extends http.BaseClient {
  DeadlineHttpClient({http.Client? inner, this.deadline = networkDeadline})
    : _inner = inner ?? http.Client();

  final http.Client _inner;
  final Duration deadline;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final abort = Completer<void>();
    Future<http.StreamedResponse> exchange() async {
      final response = await _inner.send(_abortable(request, abort.future));
      final body = await response.stream.toBytes();
      return http.StreamedResponse(
        http.ByteStream.fromBytes(body),
        response.statusCode,
        contentLength: body.length,
        request: request,
        headers: response.headers,
        isRedirect: response.isRedirect,
        persistentConnection: response.persistentConnection,
        reasonPhrase: response.reasonPhrase,
      );
    }

    return exchange().timeout(
      deadline,
      onTimeout: () {
        // Larga o pedido, para não chegar ao servidor já depois do aviso.
        abort.complete();
        throw TimeoutException(null, deadline);
      },
    );
  }

  /// O mesmo pedido, mas que se pode largar a meio.
  static http.BaseRequest _abortable(
    http.BaseRequest request,
    Future<void> trigger,
  ) {
    if (request is! http.Request) return request;
    final own = request is http.Abortable
        ? (request as http.Abortable).abortTrigger
        : null;
    final copy =
        http.AbortableRequest(
            request.method,
            request.url,
            abortTrigger: own == null ? trigger : Future.any([own, trigger]),
          )
          ..followRedirects = request.followRedirects
          ..maxRedirects = request.maxRedirects
          ..persistentConnection = request.persistentConnection
          ..headers.addAll(request.headers)
          ..bodyBytes = request.bodyBytes;
    request.finalize();
    return copy;
  }

  @override
  void close() => _inner.close();
}
