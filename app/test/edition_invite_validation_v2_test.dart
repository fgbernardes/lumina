import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/domain/models/space_edition.dart';
import 'package:lumina/features/space_life/edition_invite_fields.dart';

import 'hardening_support.dart';

String emailWithLength(int length) => '${"a" * (length - 12)}@example.com';

void main() {
  const ava = SpaceEdition();

  group('previewEditionCode', () {
    test('mostra o nome seguido de reticências', () {
      expect(previewEditionCode(ava, 'João Silva'), 'AVAjoao…');
      expect(previewEditionCode(ava, 'Ana Maria'), 'AVAana…');
      expect(
        previewEditionCode(const SpaceEdition(codePrefix: 'XYZ'), 'João'),
        'XYZjoao…',
      );
    });

    test('limita o primeiro nome a 20 letras', () {
      expect(
        previewEditionCode(ava, 'Abcdefghijklmnopqrstuvwxyz Extra'),
        'AVAabcdefghijklmnopqrst…',
      );
    });

    test('usa convite quando o primeiro nome não tem letras latinas', () {
      expect(previewEditionCode(ava, 'Олена'), 'AVAconvite…');
      expect(previewEditionCode(ava, 'Олена Maria'), 'AVAconvite…');
    });

    test('remove acentos combinados', () {
      expect(previewEditionCode(ava, 'Jo\u0301ao'), 'AVAjoao…');
    });

    test('entrada sem letras devolve nulo', () {
      for (final name in ['', '   ', '123 !!!', '!!!']) {
        expect(previewEditionCode(ava, name), isNull, reason: name);
      }
    });

    test('nunca inventa o número final', () {
      for (final name in ['Maria', 'João Silva', 'Ana23', 'Олена', 'a' * 30]) {
        expect(
          previewEditionCode(ava, name),
          matches(RegExp(r'^AVA[a-z]+…$')),
          reason: name,
        );
      }
    });
  });

  group('validação do nome', () {
    for (final length in [40, 41, 60, 61]) {
      test('nome com $length caracteres', () {
        expect(isEditionInviteNameLengthValid('A' * length), length <= 60);
      });
    }

    test('espaços nas pontas não contam', () {
      expect(editionInviteNameRuneLength('  João  '), 4);
      expect(isEditionInviteNameLengthValid('  ${"A" * 60}  '), isTrue);
      expect(isEditionInviteNameLengthValid('  '), isFalse);
    });

    test('conta cada caráter, incluindo acentos combinados', () {
      final combined = 'Jo${"a\u0301" * 29}';
      expect(editionInviteNameRuneLength(combined), 60);
      expect(isEditionInviteNameLengthValid(combined), isTrue);
      expect(isEditionInviteNameLengthValid('${combined}a'), isFalse);
      expect(isEditionInviteNameLengthValid('😀${"a" * 59}'), isTrue);
    });
  });

  group('validação do email', () {
    for (final length in [254, 255]) {
      test('email com $length caracteres, com e sem espaços', () {
        final email = emailWithLength(length);
        expect(email.runes.length, length);
        expect(isEditionInviteEmailValid(email), length <= 254);
        expect(isEditionInviteEmailValid('  $email  '), length <= 254);
      });
    }

    test('formatos inválidos são recusados', () {
      for (final email in ['', 'sem-arroba', 'sem@dominio', '@semlocal.com']) {
        expect(isEditionInviteEmailValid(email), isFalse, reason: email);
      }
    });
  });

  test('normalizeEditionCode e isEditionCodeValid continuam iguais', () {
    expect(normalizeEditionCode('  ava joao 1 '), 'AVAJOAO1');
    expect(isEditionCodeValid('AVAJOAO1'), isTrue);
    expect(isEditionCodeValid('abc'), isFalse);
    expect(isEditionCodeValid('AVÁ_123'), isTrue);
    expect(isEditionCodeValid('AVÁ!123'), isFalse);
  });

  final t = AppLocalizationsPtPt();
  Finder key(String value) => find.byKey(Key(value));

  group('EditionInviteFields widget', () {
    late TextEditingController nameCtrl;
    late TextEditingController emailCtrl;
    late GlobalKey<FormState> form;
    late int submissions;

    setUpAll(loadLuminaFonts);

    setUp(() {
      nameCtrl = TextEditingController();
      emailCtrl = TextEditingController();
      form = GlobalKey<FormState>();
      submissions = 0;
    });

    tearDown(() {
      nameCtrl.dispose();
      emailCtrl.dispose();
    });

    Future<void> pumpForm(WidgetTester tester, {bool busy = false}) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('pt', 'PT'),
          supportedLocales: const [Locale('pt', 'PT')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => Form(
                  key: form,
                  child: EditionInviteFields(
                    edition: const SpaceEdition(),
                    nameController: nameCtrl,
                    emailController: emailCtrl,
                    busy: busy,
                    onChanged: () => setState(() {}),
                    onSubmitted: () => submissions++,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('funciona a 320 px com letra a 200%', (tester) async {
      await pumpForm(tester);

      expect(key('edition-name'), findsOneWidget);
      expect(key('edition-email'), findsOneWidget);
      expect(key('edition-preview'), findsOneWidget);

      await tester.enterText(key('edition-name'), 'João Silva');
      await tester.pump();
      expect(find.text('AVAjoao…'), findsOneWidget);

      await tester.enterText(key('edition-name'), 'a' * 61);
      await tester.enterText(key('edition-email'), emailWithLength(255));
      expect(form.currentState!.validate(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text(t.accountNameLength), findsOneWidget);
      expect(find.text(t.authEmailInvalid), findsOneWidget);
      expect(find.text('61/60'), findsOneWidget);
      expect(
        MediaQuery.textScalerOf(tester.element(key('edition-name'))).scale(10),
        20,
      );
      expect(tester.getSize(find.byType(EditionInviteFields)).width, 320);
      expect(tester.takeException(), isNull);

      await tester.enterText(key('edition-name'), '123');
      expect(form.currentState!.validate(), isFalse);
      await tester.pumpAndSettle();
      expect(
        find.text('Escreve o nome, com pelo menos uma letra e no máximo 60.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('respeita o estado ocupado e o envio pelo teclado', (
      tester,
    ) async {
      await pumpForm(tester);
      await tester.enterText(key('edition-email'), 'maria@example.com');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      expect(submissions, 1);

      await pumpForm(tester, busy: true);
      expect(
        tester.widget<TextFormField>(key('edition-name')).enabled,
        isFalse,
      );
      expect(
        tester.widget<TextFormField>(key('edition-email')).enabled,
        isFalse,
      );
    });
  });

  group('ecrã do convite da edição', () {
    setUpAll(loadLuminaFonts);

    Future<AuditHousehold> open(WidgetTester tester, {double scale = 1}) async {
      final home = AuditHousehold()..editions.edition = const SpaceEdition();
      await openLumina(
        tester,
        home,
        route: AppRoutes.editionInvite,
        size: scale == 1 ? commonPhone : const Size(320, 800),
        textScale: scale,
      );
      return home;
    }

    Future<void> enter(WidgetTester tester, String field, String value) async {
      await tester.enterText(await reveal(tester, field), value);
      await tester.pumpAndSettle();
    }

    for (final length in [40, 41, 60]) {
      testWidgets('envia um nome com $length caracteres', (tester) async {
        final home = await open(tester);
        final name = 'a' * length;
        await enter(tester, 'edition-name', name);
        expect(find.text('AVA${"a" * 20}…'), findsOneWidget);
        await enter(tester, 'edition-email', 'maria@example.com');
        await tapKey(tester, 'edition-submit');
        expect(home.editions.invited, [(name, 'maria@example.com')]);
        expect(find.text('AVAmaria7'), findsOneWidget);
      });
    }

    testWidgets('ignora espaços nas pontas de um nome com 60 caracteres', (
      tester,
    ) async {
      final home = await open(tester);
      final name = 'a' * 60;
      await enter(tester, 'edition-name', '  $name  ');
      await enter(tester, 'edition-email', '  maria@example.com  ');
      await tapKey(tester, 'edition-submit');
      expect(home.editions.invited, [(name, '  maria@example.com  ')]);
    });

    testWidgets('recusa um nome com 61 caracteres', (tester) async {
      final home = await open(tester);
      final field = await reveal(tester, 'edition-name');
      tester
              .widget<EditableText>(
                find.descendant(of: field, matching: find.byType(EditableText)),
              )
              .controller
              .text =
          'a' * 61;
      await enter(tester, 'edition-email', 'maria@example.com');
      await tapKey(tester, 'edition-submit');
      expect(home.editions.invited, isEmpty);
      expect(find.text(t.accountNameLength), findsOneWidget);
    });

    for (final length in [254, 255]) {
      testWidgets('valida um email com $length caracteres', (tester) async {
        final home = await open(tester);
        final email = emailWithLength(length);
        await enter(tester, 'edition-name', 'Maria');
        await enter(tester, 'edition-email', '  $email  ');
        await tapKey(tester, 'edition-submit');
        if (length == 254) {
          expect(home.editions.invited, [('Maria', '  $email  ')]);
          expect(find.text('AVAmaria7'), findsOneWidget);
        } else {
          expect(home.editions.invited, isEmpty);
          expect(find.text(t.authEmailInvalid), findsOneWidget);
        }
      });
    }

    testWidgets('mantém o erro e permite repetir', (tester) async {
      final home = await open(tester);
      home.editions.writeError = Exception('falha fictícia');
      await enter(tester, 'edition-name', 'Maria');
      await enter(tester, 'edition-email', 'maria@example.com');
      await tapKey(tester, 'edition-submit');
      expect(await reveal(tester, 'edition-error'), findsOneWidget);
      expect(home.editions.invited, isEmpty);

      home.editions.writeError = null;
      await tapKey(tester, 'edition-submit');
      expect(home.editions.invited, [('Maria', 'maria@example.com')]);
      expect(key('edition-code'), findsOneWidget);
      expect(find.text('AVAmaria7'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
