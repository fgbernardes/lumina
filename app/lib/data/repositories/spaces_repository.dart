import '../supabase_client.dart';

class SpacesRepository {
  SpacesRepository(this._rpc);
  final RpcClient _rpc;

  /// Aceita um convite e devolve o id do espaço.
  Future<String> acceptInvite(String token) async =>
      await _rpc.rpc('accept_invite', params: {'p_token': token}) as String;

  /// Nome do espaço de um convite que ainda serve, ou null (0038).
  Future<String?> inviteSpaceName(String token) async =>
      await _rpc.rpc('invite_space_name', params: {'p_token': token})
          as String?;

  /// Aplica um template de planta e devolve o id da planta criada.
  Future<String> applyFloorplanTemplate(
    String spaceId,
    String templateId,
  ) async => await _rpc.rpc(
    'apply_floorplan_template',
    params: {'p_space': spaceId, 'p_template': templateId},
  ) as String;
}
