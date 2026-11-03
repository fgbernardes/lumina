import '../supabase_client.dart';

class TasksRepository {
  TasksRepository(this._rpc);
  final RpcClient _rpc;

  Future<void> verifyTask(String taskId) =>
      _rpc.rpc('verify_task', params: {'p_task': taskId});

  Future<void> setMyRanking(String spaceId, {required bool show}) =>
      _rpc.rpc('set_my_ranking', params: {'p_space': spaceId, 'p_show': show});
}
