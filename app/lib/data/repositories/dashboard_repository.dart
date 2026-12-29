import '../../domain/models/dashboard.dart';
import '../supabase_client.dart';

class DashboardRepository {
  DashboardRepository(this._rpc);
  final RpcClient _rpc;

  Future<MyDashboard> my(String spaceId) async {
    final raw = await _rpc.rpc('my_dashboard', params: {'p_space': spaceId});
    return MyDashboard.fromJson(asStringKeyedMap(raw));
  }

  Future<SpaceDashboard> space(String spaceId) async {
    final raw = await _rpc.rpc('space_dashboard', params: {'p_space': spaceId});
    return SpaceDashboard.fromJson(asStringKeyedMap(raw));
  }
}
