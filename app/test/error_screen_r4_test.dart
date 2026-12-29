import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/errors/error_screen.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';

const _title = Key('lumina-error-title');
const _body = Key('lumina-error-body');
const _retry = Key('lumina-error-retry');

void main() {
  group('LuminaErrorScreen na raiz e acessível', () {
    testWidgets(
      'funciona diretamente na raiz sem exceções e o botão responde',
      (tester) async {
        var tentou = false;
        await tester.pumpWidget(
          LuminaErrorScreen(onRetry: () => tentou = true),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(_title), findsOneWidget);
        expect(find.byKey(_retry), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.byKey(_title))),
          TextDirection.ltr,
        );

        await tester.tap(find.byKey(_retry));
        await tester.pump();
        expect(tentou, isTrue);
      },
    );

    testWidgets('preserva TextDirection.rtl quando já existe no ancestral', (
      tester,
    ) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.rtl,
          child: LuminaErrorScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      for (final key in [_title, _body]) {
        expect(
          Directionality.of(tester.element(find.byKey(key))),
          TextDirection.rtl,
        );
      }
      expect(find.byKey(_retry), findsNothing);
    });

    testWidgets(
      'marca título e mensagem para o leitor de ecrã e exclui o ícone',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          var tentou = 0;
          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('pt', 'PT'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: LuminaErrorScreen(onRetry: () => tentou++),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final t = AppLocalizations.of(tester.element(find.byKey(_title)));
          for (final key in [_title, _body]) {
            final wrapper = find.ancestor(
              of: find.byKey(key),
              matching: find.byWidgetPredicate(
                (w) => w is Semantics && w.properties.liveRegion == true,
              ),
            );
            expect(wrapper, findsOneWidget);
            final data = tester
                .getSemantics(find.byKey(key))
                .getSemanticsData();
            expect(data.flagsCollection.isLiveRegion, isTrue);
            expect(data.label, tester.widget<Text>(find.byKey(key)).data);
          }

          final title = tester
              .getSemantics(find.byKey(_title))
              .getSemanticsData();
          final body = tester
              .getSemantics(find.byKey(_body))
              .getSemanticsData();
          expect(title.flagsCollection.isHeader, isTrue);
          expect(title.label, t.errorUnexpectedTitle);
          expect(body.flagsCollection.isHeader, isFalse);
          expect(body.label, t.errorUnexpectedBody);

          expect(
            find.ancestor(
              of: find.byType(Icon),
              matching: find.byType(ExcludeSemantics),
            ),
            findsOneWidget,
          );

          final retryNode = tester.getSemantics(find.byKey(_retry));
          final retry = retryNode.getSemanticsData();
          expect(retry.label, t.retry);
          expect(retry.flagsCollection.isButton, isTrue);
          expect(retry.hasAction(SemanticsAction.tap), isTrue);
          expect(
            retryNode.id,
            isNot(tester.getSemantics(find.byKey(_title)).id),
          );
          expect(
            retryNode.id,
            isNot(tester.getSemantics(find.byKey(_body)).id),
          );
          tester.semantics.tap(
            find.semantics.byPredicate((node) => node.id == retryNode.id),
          );
          await tester.pump();
          expect(tentou, 1);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets('botão continua alcançável em ecrã pequeno com letra a 200%', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 300);
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(top: 40, bottom: 40);
      addTearDown(tester.view.reset);
      var tentou = false;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('pt', 'PT'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: LuminaErrorScreen(onRetry: () => tentou = true),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        MediaQuery.textScalerOf(tester.element(find.byKey(_title))).scale(10),
        20,
      );
      expect(tester.getRect(find.byKey(_title)).top, greaterThanOrEqualTo(40));

      final scroll = find.byType(SingleChildScrollView);
      final bounds = tester.getRect(scroll);
      expect(bounds.top, greaterThanOrEqualTo(40));
      expect(bounds.bottom, lessThanOrEqualTo(260));

      await tester.drag(scroll, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final button = tester.getRect(find.byKey(_retry));
      expect(button.top, greaterThanOrEqualTo(40));
      expect(button.bottom, lessThanOrEqualTo(260));
      expect(find.byKey(_retry).hitTestable(), findsOneWidget);

      await tester.tap(find.byKey(_retry));
      await tester.pump();
      expect(tentou, isTrue);
    });
  });
}
