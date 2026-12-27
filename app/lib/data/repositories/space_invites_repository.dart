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

  /// Nome do espaço de um convite que ainda serve, ou null.
  Future<String?> spaceName(String token);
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
        .gt('expires_at', DateTime.now().toUtc().toIso8601String())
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

  @override
  Future<String?> spaceName(String token) =>
      SpacesRepository(SupabaseRpcClient(_client))
          .inviteSpaceName(normalizeInviteToken(token));
}

Map<String, dynamic> createInvitePayload({
  required String spaceId,
  required String invitedBy,
  SpaceRole role = SpaceRole.member,
}) => {'space_id': spaceId, 'invited_by': invitedBy, 'role': toDbEnum(role)};

/// URL base Web opcional passada por `--dart-define=WEB_BASE_URL=...` (R-48).
const String kWebBaseUrl = String.fromEnvironment('WEB_BASE_URL');

/// Valida e normaliza a URL base Web para convites http(s) (R-48).
/// Aceita apenas `https://` ou `http://localhost` / `http://127.0.0.1`,
/// removendo barras finais redundantes.
String? normalizeWebBaseUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
  final scheme = uri.scheme.toLowerCase();
  final host = uri.host.toLowerCase();
  final isLocal = host == 'localhost' || host == '127.0.0.1';
  if (scheme != 'https' && !(scheme == 'http' && isLocal)) return null;
  final cleaned = trimmed.replaceFirst(RegExp(r'/+$'), '');
  return cleaned;
}

/// Constrói a ligação Web `https://<host>/invite/<código>` quando [baseUrl]
/// está configurado e é válido; caso contrário devolve null (R-48).
String? inviteHttpLink(String token, {String baseUrl = kWebBaseUrl}) {
  final base = normalizeWebBaseUrl(baseUrl);
  final cleanToken = normalizeInviteToken(token);
  if (base == null || cleanToken.isEmpty) return null;
  return '$base/invite/${Uri.encodeComponent(cleanToken)}';
}

/// Ligação para partilhar o código: usa `WEB_BASE_URL` quando definido (R-48),
/// ou o esquema da app por omissão.
String inviteShareLink(String token, {String baseUrl = kWebBaseUrl}) =>
    inviteHttpLink(token, baseUrl: baseUrl) ??
    '$kAppId://invite/${Uri.encodeComponent(token)}';

/// Converte `pt.indole.lumina://invite/codigo` (ou o path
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

/// Rota do convite em [location] (o `?from=` da entrada), ou null se não for
/// um convite com código.
String? inviteRouteFromLocation(String? location) {
  final uri = location == null ? null : Uri.tryParse(location);
  return uri == null ? null : inviteRouteFromUri(uri);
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
  invitedBy: row['invited_by'] as String?,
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
