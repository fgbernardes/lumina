import '../../domain/models/dashboard.dart';
import '../supabase_client.dart';

class DashboardRepository {
  DashboardRepository(this._rpc);
  final RpcClient _rpc;

  Future<MyDashboard> my(String spaceId) async => MyDashboard.fromJson(
    ((await _rpc.rpc('my_dashboard', params: {'p_space': spaceId})) as Map)
        .cast<String, dynamic>(),
  );

  Future<SpaceDashboard> space(String spaceId) async => SpaceDashboard.fromJson(
    ((await _rpc.rpc('space_dashboard', params: {'p_space': spaceId})) as Map)
        .cast<String, dynamic>(),
  );
}
