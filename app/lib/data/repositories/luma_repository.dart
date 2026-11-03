import '../supabase_client.dart';

class LumaRepository {
  LumaRepository(this._rpc);
  final RpcClient _rpc;

  /// Gera uma proposta de distribuição e devolve o id.
  Future<String> propose(String spaceId, DateTime start, DateTime end) async =>
      await _rpc.rpc(
        'luma_propose',
        params: {
          'p_space': spaceId,
          'p_start': _date(start),
          'p_end': _date(end),
        },
      ) as String;

  /// Aprova e devolve o número de tarefas criadas.
  Future<int> approve(String proposalId) async => ((await _rpc.rpc(
    'luma_approve',
    params: {'p_proposal': proposalId},
  )) as num).toInt();

  Future<void> reject(String proposalId) =>
      _rpc.rpc('luma_reject', params: {'p_proposal': proposalId});

  static String _date(DateTime d) => d.toIso8601String().substring(0, 10);
}
