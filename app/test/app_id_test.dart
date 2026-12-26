import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/config/auth_redirect.dart';

/// O identificador repete-se em ficheiros nativos que o Dart não valida. Se um
/// ficar para trás, a app instala mas as ligações deixam de a abrir.
void main() {
  test('o Android usa o kAppId no pacote e nas duas ligações', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('namespace = "$kAppId"'));
    expect(gradle, contains('applicationId = "$kAppId"'));

    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    for (final host in ['login-callback', 'invite']) {
      expect(
        manifest,
        matches(
          RegExp(
            'android:scheme="${RegExp.escape(kAppId)}"\\s+android:host="$host"',
          ),
        ),
      );
    }

    final activity = File(
      'android/app/src/main/kotlin/${kAppId.replaceAll('.', '/')}/MainActivity.kt',
    ).readAsStringSync();
    expect(activity, startsWith('package $kAppId\n'));
  });

  test('o iOS usa o kAppId no bundle e no esquema', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    expect(project, contains('PRODUCT_BUNDLE_IDENTIFIER = $kAppId;'));

    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(
      plist,
      matches(
        RegExp(
          'CFBundleURLSchemes</key>\\s*<array>\\s*'
          '<string>${RegExp.escape(kAppId)}</string>',
        ),
      ),
    );
  });
}
