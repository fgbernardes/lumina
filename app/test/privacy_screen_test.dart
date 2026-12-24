import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/privacy_repository.dart';
import 'package:lumina/data/repositories/providers.dart';
import 'package:lumina/features/privacy/privacy_screen.dart';

import 'fakes.dart';

class _FakePrivacy implements PrivacyRepository {
  _FakePrivacy({this.error});
  final Object? error;
  int calls = 0;

  @override
  Future<Map<String, dynamic>> exportMyData() async {
    calls++;
    if (error != null) throw error!;
    return {
      'user_id': 'u1',
      'profile': {'display_name': 'Filipe'},
    };
  }
}

void main() {
  testWidgets('mostra o texto honesto de privacidade e o botão de exportação', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          privacyRepositoryProvider.overrideWithValue(_FakePrivacy()),
        ],
        child: localized(child: const PrivacyScreen()),
      ),
    );
    expect(find.text('Os teus dados'), findsOneWidget);
    expect(find.byKey(const Key('privacy-body')), findsOneWidget);
    expect(find.textContaining('União Europeia'), findsOneWidget);
    expect(find.textContaining('eu-west-1'), findsOneWidget);
    expect(find.textContaining('RLS'), findsOneWidget);
    expect(find.textContaining('cifra ponta a ponta'), findsOneWidget);
    expect(find.textContaining('exportar os teus dados'), findsOneWidget);
    expect(find.textContaining('apagar a conta'), findsOneWidget);
    expect(find.byKey(const Key('privacy-export')), findsOneWidget);
  });

  testWidgets('exporta os dados em JSON e copia para a área de transferência', (
    tester,
  ) async {
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final repo = _FakePrivacy();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [privacyRepositoryProvider.overrideWithValue(repo)],
        child: localized(child: const PrivacyScreen()),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('privacy-export')));
    await tester.tap(find.byKey(const Key('privacy-export')));
    await tester.pumpAndSettle();

    expect(repo.calls, 1);
    await tester.drag(
      find.byKey(const Key('privacy-body')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('privacy-export-json')), findsOneWidget);
    expect(find.textContaining('"display_name": "Filipe"'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('privacy-export-copy')));
    await tester.tap(find.byKey(const Key('privacy-export-copy')));
    await tester.pumpAndSettle();
    expect(copied, contains('"user_id": "u1"'));
    expect(
      find.text('JSON copiado para a área de transferência.'),
      findsOneWidget,
    );
  });

  testWidgets('mostra erro honesto quando a exportação falha', (tester) async {
    final repo = _FakePrivacy(error: StateError('falha'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [privacyRepositoryProvider.overrideWithValue(repo)],
        child: localized(child: const PrivacyScreen()),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('privacy-export')));
    await tester.tap(find.byKey(const Key('privacy-export')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('privacy-body')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('privacy-export-error')), findsOneWidget);
    expect(find.text('Não deu para exportar os teus dados.'), findsOneWidget);
  });
}
