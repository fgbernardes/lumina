import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/auth_redirect.dart';
import '../../core/errors/friendly_error.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/space_invite.dart';
import '../supabase_client.dart';
import 'spaces_repository.dart';

/// Convites do espaço: criar e listar (admin, RLS) e aceitar (`accept_invite`).
abstract class SpaceInvitesRepository {
  Future<List<SpaceInvite>> listPending(String spaceId);
  Future<SpaceInvite> create({
    required String spaceId,
    SpaceRole role = SpaceRole.member,
  });
  Future<void> revoke({required String spaceId, required String inviteId});
  Future<String> accept(String token);
}

class SupabaseSpaceInvitesRepository implements SpaceInvitesRepository {
  SupabaseSpaceInvitesRepository(this._client);
  final SupabaseClient _client;

  static const _columns =
      'id, space_id, email, token, role, invited_by, expires_at, accepted_at';

  @override
  Future<List<SpaceInvite>> listPending(String spaceId) async {
    final rows = await _client
        .from('space_invites')
        .select(_columns)
        .eq('space_id', spaceId)
        .isFilter('accepted_at', null)
        .order('expires_at', ascending: false);
    return sortInvites([for (final row in rows) inviteFromRow(row)]);
  }

  @override
  Future<SpaceInvite> create({
    required String spaceId,
    SpaceRole role = SpaceRole.member,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) {
      throw StateError('Sessão inválida');
    }
    final row = await _client
        .from('space_invites')
        .insert(
          createInvitePayload(spaceId: spaceId, invitedBy: uid, role: role),
        )
        .select(_columns)
        .single();
    return inviteFromRow(row);
  }

  @override
  Future<void> revoke({
    required String spaceId,
    required String inviteId,
  }) async {
    final rows = await _client
        .from('space_invites')
        .delete()
        .eq('space_id', spaceId)
        .eq('id', inviteId)
        .select('id');
    ensureRowUpdated(rows);
  }

  @override
  Future<String> accept(String token) =>
      SpacesRepository(SupabaseRpcClient(_client))
          .acceptInvite(normalizeInviteToken(token));
}

Map<String, dynamic> createInvitePayload({
  required String spaceId,
  required String invitedBy,
  SpaceRole role = SpaceRole.member,
}) => {'space_id': spaceId, 'invited_by': invitedBy, 'role': toDbEnum(role)};

/// Ligação para partilhar o código (a app ainda pede para o colar em Espaços).
String inviteShareLink(String token) =>
    '$kAppId://invite/${Uri.encodeComponent(token)}';

/// Converte `com.culturagratis.lumina://invite/codigo` (ou o path
/// interno `/invite/<código>`) na rota da app. Devolve null se não for convite.
String? inviteRouteFromUri(Uri uri) {
  if (uri.host == 'invite') {
    final token = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '';
    if (token.isEmpty) return null;
    return '/invite/${Uri.encodeComponent(token)}';
  }
  if (uri.pathSegments.length >= 2 && uri.pathSegments.first == 'invite') {
    final token = uri.pathSegments[1];
    if (token.isEmpty) return null;
    return '/invite/${Uri.encodeComponent(token)}';
  }
  return null;
}

bool isInviteLocation(String location) {
  final path = Uri.tryParse(location)?.path ?? location;
  return path == '/invite' || path.startsWith('/invite/');
}

/// Extrai só o código de convite quando a pessoa cola a ligação inteira
/// (esquema da app, https/http ou path interno /invite/codigo), mantendo
/// um código simples como está. Devolve string vazia se o texto estiver vazio
/// ou usar um esquema inválido.
String normalizeInviteToken(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return '';
  if (uri.hasScheme) {
    final scheme = uri.scheme.toLowerCase();
    const allowed = {'http', 'https', kAppId};
    if (!allowed.contains(scheme)) return '';
    final route = inviteRouteFromUri(uri);
    if (route == null) return '';
    final segments = Uri.parse(route).pathSegments;
    return segments.isEmpty ? '' : segments.last.trim();
  }
  final route = inviteRouteFromUri(uri);
  if (route != null) {
    final segments = Uri.parse(route).pathSegments;
    return segments.isEmpty ? '' : segments.last.trim();
  }
  if (RegExp(r'\s').hasMatch(trimmed) || trimmed.contains('/')) return '';
  return trimmed;
}

bool isInviteTokenValid(String raw) => normalizeInviteToken(raw).isNotEmpty;

SpaceInvite inviteFromRow(Map<String, dynamic> row) => SpaceInvite(
  id: row['id'] as String,
  spaceId: row['space_id'] as String,
  token: row['token'] as String,
  role: fromDbEnum(SpaceRole.values, row['role'] as String),
  invitedBy: row['invited_by'] as String,
  expiresAt: DateTime.parse(row['expires_at'] as String).toLocal(),
  email: row['email'] as String?,
  acceptedAt: row['accepted_at'] == null
      ? null
      : DateTime.parse(row['accepted_at'] as String).toLocal(),
);

List<SpaceInvite> sortInvites(List<SpaceInvite> items) {
  items.sort((a, b) => b.expiresAt.compareTo(a.expiresAt));
  return items;
}
