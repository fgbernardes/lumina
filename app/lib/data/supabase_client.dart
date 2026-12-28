import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/env.dart';
import '../core/network/deadline.dart';

/// Abstração mínima sobre `rpc` para os repositórios serem testáveis.
abstract class RpcClient {
  Future<dynamic> rpc(String fn, {Map<String, dynamic>? params});
}

class SupabaseRpcClient implements RpcClient {
  SupabaseRpcClient(this._client);
  final SupabaseClient _client;

  @override
  Future<dynamic> rpc(String fn, {Map<String, dynamic>? params}) =>
      _client.rpc(fn, params: params);
}

Future<void> initSupabase() async {
  if (!Env.isConfigured) return;
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
    httpClient: DeadlineHttpClient(),
  );
}

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);

final rpcClientProvider = Provider<RpcClient>(
  (ref) => SupabaseRpcClient(ref.watch(supabaseClientProvider)),
);
