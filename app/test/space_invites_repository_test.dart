import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/config/auth_redirect.dart';
import 'package:lumina/data/repositories/space_invites_repository.dart';
import 'package:lumina/domain/models/enums.dart';

void main() {
  test('createInvitePayload e inviteFromRow', () {
    expect(createInvitePayload(spaceId: 's1', invitedBy: 'u1'), {
      'space_id': 's1',
      'invited_by': 'u1',
      'role': 'member',
    });
    expect(
      createInvitePayload(
        spaceId: 's1',
        invitedBy: 'u1',
        role: SpaceRole.admin,
      ),
      {'space_id': 's1', 'invited_by': 'u1', 'role': 'admin'},
    );
    final i = inviteFromRow({
      'id': 'inv1',
      'space_id': 's1',
      'email': null,
      'token': 'abc123',
      'role': 'member',
      'invited_by': 'u1',
      'expires_at': '2026-12-06T12:00:00.000',
      'accepted_at': null,
    });
    expect(i.token, 'abc123');
    expect(i.role, SpaceRole.member);
    expect(i.isPending, isTrue);
    expect(i.expiresAt, DateTime(2026, 12, 6, 12));
  });

  test('inviteShareLink e token vazio', () {
    expect(inviteShareLink('abc123'), '$kAppId://invite/abc123');
    expect(isInviteTokenValid('  tok  '), isTrue);
    expect(isInviteTokenValid('   '), isFalse);
  });

  test('inviteRouteFromUri mapeia o esquema da app e o path interno', () {
    expect(
      inviteRouteFromUri(Uri.parse('com.culturagratis.lumina://invite/abc123')),
      '/invite/abc123',
    );
    expect(inviteRouteFromUri(Uri.parse('/invite/abc123')), '/invite/abc123');
    expect(
      inviteRouteFromUri(
        Uri.parse('com.culturagratis.lumina://login-callback'),
      ),
      isNull,
    );
    expect(inviteRouteFromUri(Uri.parse('/tasks')), isNull);
    expect(isInviteLocation('/invite/abc123'), isTrue);
    expect(isInviteLocation('/members'), isFalse);
  });

  test(
    'normalizeInviteToken extrai o código de ligações e valida esquemas',
    () {
      expect(
        normalizeInviteToken('com.culturagratis.lumina://invite/abc123'),
        'abc123',
      );
      expect(
        normalizeInviteToken('  com.culturagratis.lumina://invite/abc123  '),
        'abc123',
      );
      expect(
        normalizeInviteToken('https://culturagratis.com/invite/xyz789'),
        'xyz789',
      );
      expect(normalizeInviteToken('/invite/xyz789'), 'xyz789');
      expect(normalizeInviteToken('  codigosimples  '), 'codigosimples');
      expect(normalizeInviteToken('   '), '');
      expect(normalizeInviteToken('javascript://invite/abc123'), '');
      expect(normalizeInviteToken('ftp://invite/abc123'), '');
      expect(normalizeInviteToken('https://culturagratis.com/tasks'), '');
      expect(
        isInviteTokenValid('com.culturagratis.lumina://invite/abc123'),
        isTrue,
      );
      expect(isInviteTokenValid('javascript://invite/abc123'), isFalse);
    },
  );
}
