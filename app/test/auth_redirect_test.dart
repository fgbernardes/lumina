import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/config/auth_redirect.dart';

void main() {
  test('no Android e no iOS o redirect é o deep link da app', () {
    expect(
      authEmailRedirectTo(isWeb: false),
      'com.culturagratis.lumina://login-callback',
    );
    expect(kAppId, 'com.culturagratis.lumina');
    expect(kAppAuthRedirectUri, 'com.culturagratis.lumina://login-callback');
  });

  test('na web o redirect é o origin atual', () {
    expect(
      authEmailRedirectTo(isWeb: true, webOrigin: 'https://app.exemplo.pt'),
      'https://app.exemplo.pt',
    );
  });
}
