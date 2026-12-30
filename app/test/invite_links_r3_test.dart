import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/config/auth_redirect.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/data/repositories/space_invites_repository.dart';

void main() {
  group('normalizeWebBaseUrl', () {
    test('aceita https com subpasta e porta', () {
      expect(
        normalizeWebBaseUrl('  https://example.github.io/lumina/  '),
        'https://example.github.io/lumina',
      );
      expect(
        normalizeWebBaseUrl('http://localhost:8080'),
        'http://localhost:8080',
      );
      expect(
        normalizeWebBaseUrl('http://127.0.0.1:3000/lumina/'),
        'http://127.0.0.1:3000/lumina',
      );
      expect(
        normalizeWebBaseUrl('https://example.com:8443/a/b'),
        'https://example.com:8443/a/b',
      );
    });

    test('rejeita parâmetros, fragmentos, credenciais e espaços no meio', () {
      for (final base in [
        'https://ex.com?x=1',
        'https://ex.com?',
        'https://ex.com#frag',
        'https://ex.com/lumina#',
        'https://user:pass@ex.com',
        'https://user@ex.com/lumina',
        'https://ex .com',
        'https://ex.com/lu mina',
        'https://ex.com/lu\tmina',
      ]) {
        expect(normalizeWebBaseUrl(base), isNull, reason: base);
        expect(
          inviteShareLink('abc123', baseUrl: base),
          '$kAppId://invite/abc123',
          reason: base,
        );
      }
    });
  });

  group('inviteRouteFromUri e normalizeInviteToken', () {
    test('lê código em subpastas http e https', () {
      for (final link in [
        'https://example.github.io/lumina/invite/abc123',
        'https://example.github.io/a/b/invite/abc123/',
        'http://localhost:8080/lumina/invite/abc123',
        'https://example.com/invite/invite/abc123',
      ]) {
        expect(normalizeInviteToken(link), 'abc123', reason: link);
        expect(inviteRouteFromUri(Uri.parse(link)), '/invite/abc123');
      }
      final generated = inviteHttpLink(
        'abc123',
        baseUrl: 'https://example.github.io/lumina',
      )!;
      expect(normalizeInviteToken(generated), 'abc123');
      expect(inviteRouteFromUri(Uri.parse('/lumina/invite/abc123')), isNull);
      expect(
        inviteRouteFromUri(Uri.parse('$kAppId://invite/lumina/invite/abc123')),
        isNull,
      );
    });

    test('rejeita esquemas que não são da app nem web', () {
      for (final link in [
        'javascript://invite/abc',
        'ftp://invite/abc',
        'outra://invite/abc',
        'file:///invite/abc',
      ]) {
        expect(inviteRouteFromUri(Uri.parse(link)), isNull, reason: link);
        expect(normalizeInviteToken(link), '', reason: link);
      }
    });

    test(
      'nunca trata uma ligação com esquema inválido como código simples',
      () {
        for (final link in [
          'javascript:abc',
          'mailto:abc',
          'ftp:abc',
          'https:abc',
          'http:abc',
          '$kAppId:login-callback',
        ]) {
          expect(normalizeInviteToken(link), '', reason: link);
          expect(inviteShareLink(link, baseUrl: ''), '', reason: link);
        }
      },
    );

    test('rejeita segmentos extra', () {
      for (final link in [
        '/invite/abc/extra',
        '$kAppId://invite/abc/extra',
        'https://example.com/lumina/invite/abc/extra',
        '/invite/abc//',
        '/invite//abc',
        '$kAppId://outro/abc',
      ]) {
        expect(inviteRouteFromUri(Uri.parse(link)), isNull, reason: link);
      }
    });

    test('rejeita ligações sem esquema com host e caminhos relativos', () {
      for (final link in [
        '//host/invite/abc',
        '///invite/abc',
        '//:80/invite/abc',
        'invite/abc',
        'https:///invite/abc',
      ]) {
        expect(inviteRouteFromUri(Uri.parse(link)), isNull, reason: link);
      }
    });

    test('aceita barra final e remove', () {
      for (final link in [
        '/invite/abc/',
        '$kAppId://invite/abc/',
        'https://example.com/invite/abc/',
      ]) {
        expect(inviteRouteFromUri(Uri.parse(link)), '/invite/abc');
      }
    });

    test('tira espaços nas pontas do código decodificado', () {
      for (final link in [
        '/invite/%20abc%20',
        '$kAppId://invite/%20abc%20/',
        'https://example.com/invite/%20abc%20',
      ]) {
        expect(inviteRouteFromUri(Uri.parse(link)), '/invite/abc');
        expect(normalizeInviteToken(link), 'abc');
      }
    });

    test('recusa código vazio ou com espaços interiores', () {
      for (final link in [
        '/invite/',
        '/invite/%20%20',
        '/invite/ab c',
        '/invite/ab%20c',
        '/invite/ab%09c',
        '$kAppId://invite/ab%20c',
        'https://example.com/lumina/invite/ab%C2%A0c',
      ]) {
        expect(inviteRouteFromUri(Uri.parse(link)), isNull, reason: link);
      }
      expect(normalizeInviteToken('ab c'), '');
    });

    test('devolve null para percentagem inválida', () {
      for (final link in [
        '/invite/%FF',
        '$kAppId://invite/%FF',
        'https://example.com/lumina/invite/%FF',
        'https://example.com/%FF/invite/abc',
      ]) {
        expect(inviteRouteFromUri(Uri.parse(link)), isNull, reason: link);
        expect(inviteRouteFromLocation(link), isNull, reason: link);
        expect(normalizeInviteToken(link), '', reason: link);
      }
    });

    test('ignora query e fragmentos das ligações de convite', () {
      for (final link in [
        '/invite/abc?x=1#topo',
        '$kAppId://invite/abc?x=1#topo',
        'https://example.com/lumina/invite/abc?x=1#topo',
      ]) {
        expect(inviteRouteFromUri(Uri.parse(link)), '/invite/abc');
        expect(normalizeInviteToken(link), 'abc');
      }
    });

    test('rota estável na segunda leitura', () {
      final links = [
        '$kAppId://invite/abc123/',
        'https://example.com/lumina/invite/%20abc123%20',
        '/invite/a%40b',
        '/invite/caf%C3%A9',
        '/invite/a%3Db',
        for (var c = 33; c < 127; c++)
          '/invite/${Uri.encodeComponent('a${String.fromCharCode(c)}b')}',
      ];
      for (final link in links) {
        final route = inviteRouteFromUri(Uri.parse(link));
        expect(route, isNotNull, reason: link);
        final second = Uri.parse(route!);
        expect(second.path, route, reason: link);
        expect(inviteRouteFromUri(second), route, reason: link);
        expect(
          authRedirect(loggedIn: true, location: second.path, uri: second),
          isNull,
          reason: link,
        );
      }
    });

    test('recusa códigos que mudam o caminho por serem pontos', () {
      expect(inviteRouteFromUri(Uri.parse('/invite/%20.%20')), isNull);
      expect(inviteRouteFromUri(Uri.parse('/invite/%20..%20')), isNull);
      expect(inviteRouteFromUri(Uri.parse('/invite/a.b')), '/invite/a.b');
    });

    test('aceita código simples sem codificar', () {
      expect(normalizeInviteToken('  abc123  '), 'abc123');
      expect(normalizeInviteToken('abc123'), 'abc123');
      expect(normalizeInviteToken('abc%41'), 'abc%41');
      expect(normalizeInviteToken('abc%FF'), 'abc%FF');
    });

    test('aceita esquema da app e path interno', () {
      expect(normalizeInviteToken('$kAppId://invite/xyz'), 'xyz');
      expect(normalizeInviteToken('/invite/xyz'), 'xyz');
      expect(normalizeInviteToken('https://example.com/invite/xyz'), 'xyz');
    });
  });

  group('inviteShareLink', () {
    test('normaliza código no esquema da app sem base', () {
      expect(
        inviteShareLink('  abc123  ', baseUrl: ''),
        '$kAppId://invite/abc123',
      );
      expect(
        inviteShareLink(
          'https://example.com/lumina/invite/abc123',
          baseUrl: '',
        ),
        '$kAppId://invite/abc123',
      );
    });

    test('devolve vazio se código inválido', () {
      expect(inviteShareLink('ab c', baseUrl: ''), '');
      expect(inviteShareLink('', baseUrl: ''), '');
      expect(
        inviteShareLink('javascript:abc', baseUrl: 'https://example.com'),
        '',
      );
    });

    test('usa base web válida quando disponível', () {
      expect(
        inviteShareLink(' abc ', baseUrl: 'https://example.github.io/lumina'),
        'https://example.github.io/lumina/invite/abc',
      );
    });
  });
}
