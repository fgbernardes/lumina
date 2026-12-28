import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations_pt.dart';
import 'package:lumina/core/router/app_router.dart';
import 'package:lumina/domain/models/decor_access.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/fairness.dart';
import 'package:lumina/domain/models/maintenance.dart';
import 'package:lumina/domain/models/shopping_suggestion.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'hardening_support.dart';
import 'luma_care_fakes.dart';
import 'space_life_fakes.dart';

final _t = AppLocalizationsPtPt();

Finder _key(String key) => find.byKey(Key(key));

const _refused = PostgrestException(message: 'recusado');

Future<void> _open(
  WidgetTester tester,
  AuditHousehold home, {
  String? tab,
}) async {
  await openLumina(tester, home, route: AppRoutes.luma);
  if (tab == null) return;
  final finder = find.widgetWithText(Tab, tab);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

MaintenanceItem _item(String id, String title, DateTime next) =>
    MaintenanceItem(
      id: id,
      title: title,
      points: 10,
      everyCount: 3,
      everyUnit: MaintenanceUnit.month,
      nextDueOn: next,
    );

AuditHousehold _withMaintenance({SpaceRole role = SpaceRole.admin}) {
  final home = AuditHousehold(role: role);
  home.maintenance.items.addAll([
    _item('m1', 'Filtros do exaustor', DateTime(2026, 12, 20)),
    _item('m2', 'Caldeira', DateTime(2027, 6, 1)),
  ]);
  return home;
}

void main() {
  test('os 12 modelos têm nome e os intervalos leem-se bem', () {
    final names = {
      for (final template in maintenanceTemplates)
        _t.maintenanceTemplateName(template.key),
    };
    expect(names, hasLength(12));
    expect(names, isNot(contains(_t.maintenanceTemplateName('desconhecido'))));
    expect(_t.maintenanceEvery('day', 1), 'Todos os dias');
    expect(_t.maintenanceEvery('week', 2), 'A cada 2 semanas');
    expect(_t.maintenanceEvery('month', 1), 'Todos os meses');
    expect(_t.maintenanceEvery('month', 12), 'A cada 12 meses');
  });

  group('manutenção', () {
    testWidgets('mostra a próxima data e o que já passou', (tester) async {
      await _open(tester, _withMaintenance(), tab: _t.lumaTabMaintenance);
      expect(find.text(_t.maintenanceLate('20/12/2026')), findsOneWidget);
      expect(find.text(_t.maintenanceNext('1/06/2027')), findsOneWidget);
      // O manual e a lei vêm primeiro.
      expect(find.text(_t.maintenanceHint), findsOneWidget);
    });

    testWidgets('junta a partir de um modelo, com o intervalo dele', (
      tester,
    ) async {
      final home = AuditHousehold();
      await _open(tester, home, tab: _t.lumaTabMaintenance);
      await tapKey(tester, 'maintenance-add');
      await tapKey(tester, 'maintenance-template');
      // Os da casa vêm primeiro: este espaço é uma casa.
      await tester.tap(find.text('Caldeira ou esquentador').last);
      await tester.pumpAndSettle();
      await tapKey(tester, 'maintenance-save');
      expect(home.maintenance.calls, [
        'create:s1:boiler:Caldeira ou esquentador:12 month',
      ]);
      expect(find.text('Caldeira ou esquentador'), findsOneWidget);
    });

    testWidgets('junta uma coisa personalizada e valida', (tester) async {
      final home = AuditHousehold();
      await _open(tester, home, tab: _t.lumaTabMaintenance);
      await tapKey(tester, 'maintenance-add');
      await tester.enterText(_key('maintenance-count'), '0');
      await tapKey(tester, 'maintenance-save');
      expect(find.text(_t.maintenanceNameInvalid), findsOneWidget);
      expect(find.text(_t.maintenanceCountInvalid), findsOneWidget);
      await tester.enterText(_key('maintenance-title'), 'Aquário');
      await tester.enterText(_key('maintenance-count'), '2');
      await tapKey(tester, 'maintenance-save');
      expect(home.maintenance.calls, ['create:s1:null:Aquário:2 month']);
    });

    testWidgets('muda e apaga', (tester) async {
      final home = _withMaintenance();
      await _open(tester, home, tab: _t.lumaTabMaintenance);
      await tapKey(tester, 'maintenance-menu-m2');
      await tapKey(tester, 'maintenance-edit-m2');
      expect(_key('maintenance-template'), findsNothing);
      await tapKey(tester, 'maintenance-active');
      await tapKey(tester, 'maintenance-save');
      expect(home.maintenance.items.last.active, isFalse);
      expect(find.text(_t.maintenancePaused), findsOneWidget);
      await tapKey(tester, 'maintenance-menu-m2');
      await tapKey(tester, 'maintenance-remove-m2');
      await tapKey(tester, 'maintenance-remove-ok');
      expect(home.maintenance.calls, ['update:m2', 'remove:m2']);
      expect(find.text('Caldeira'), findsNothing);
    });

    testWidgets('um admin aceita e salta os avisos', (tester) async {
      final home = _withMaintenance();
      home.maintenance.proposals.addAll([
        for (final (id, title) in [('p1', 'Filtros'), ('p2', 'Portão')])
          MaintenanceProposal(
            id: id,
            itemId: 'm1',
            title: title,
            dueOn: DateTime(2026, 12, 28),
          ),
      ]);
      await _open(tester, home, tab: _t.lumaTabMaintenance);
      await tapKey(tester, 'maintenance-accept-p1');
      await tapKey(tester, 'maintenance-assignee');
      await tester.tap(find.text('Rui').last);
      await tester.pumpAndSettle();
      await tapKey(tester, 'maintenance-accept-ok');
      expect(find.text(_t.maintenanceAccepted), findsOneWidget);
      await tapKey(tester, 'maintenance-skip-p2');
      await tapKey(tester, 'maintenance-skip-ok');
      expect(home.maintenance.calls, ['accept:p1:u3', 'skip:p2:null']);
      expect(find.text(_t.maintenancePending), findsNothing);
    });

    testWidgets('uma recusa fica no diálogo', (tester) async {
      final home = _withMaintenance()..maintenance.writeError = _refused;
      home.maintenance.proposals.add(
        MaintenanceProposal(
          id: 'p1',
          itemId: 'm1',
          title: 'Filtros',
          dueOn: DateTime(2026, 12, 28),
        ),
      );
      await _open(tester, home, tab: _t.lumaTabMaintenance);
      await tapKey(tester, 'maintenance-accept-p1');
      await tapKey(tester, 'maintenance-accept-ok');
      expect(_key('maintenance-error'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('quem não é admin só vê', (tester) async {
      await _open(tester, _withMaintenance(role: SpaceRole.member));
      expect(_key('luma-admin-only'), findsOneWidget);
      await reveal(tester, 'maintenance-item-m1');
      expect(_key('maintenance-item-m1'), findsOneWidget);
      for (final key in ['maintenance-add', 'maintenance-menu-m1']) {
        expect(find.byKey(Key(key), skipOffstage: false), findsNothing);
      }
    });
  });

  group('carga e disponibilidade', () {
    testWidgets('um admin vê a de toda a gente', (tester) async {
      final home = AuditHousehold()
        ..fairness.fairness = const Fairness(
          workloads: [
            Workload(
              userId: 'u1',
              conceived: 10,
              planned: 0,
              executed: 20,
              total: 14,
            ),
            Workload(
              userId: 'u3',
              conceived: 0,
              planned: 0,
              executed: 5,
              total: 3.5,
            ),
          ],
        );
      await _open(tester, home, tab: _t.lumaTabFairness);
      expect(find.text(_t.fairnessWorkAdmin), findsOneWidget);
      expect(find.text(_t.fairnessTotal('14')), findsOneWidget);
      expect(find.text(_t.fairnessTotal('3,5')), findsOneWidget);
    });

    testWidgets('quem não é admin vê a sua e muda a disponibilidade', (
      tester,
    ) async {
      final home = AuditHousehold(role: SpaceRole.member);
      await _open(tester, home);
      expect(find.text(_t.fairnessWorkMine), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
      await tapKey(tester, 'availability-change');
      await tapKey(tester, 'availability-level-field');
      await tester.tap(find.text('Pouco tempo').last);
      await tester.pumpAndSettle();
      // Uma data sozinha não chega.
      await tapKey(tester, 'availability-from');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tapKey(tester, 'availability-save');
      expect(find.text(_t.fairnessAwayInvalid), findsOneWidget);
      expect(home.fairness.saved, isEmpty);
      await tapKey(tester, 'availability-until');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tapKey(tester, 'availability-save');
      final saved = home.fairness.saved.single;
      expect(saved.level, AvailabilityLevel.little);
      expect(saved.awayFrom, DateTime(2026, 12, 27));
      expect(saved.awayUntil, DateTime(2026, 12, 27));
      expect(find.text('Pouco tempo'), findsOneWidget);
    });
  });

  group('trocar a pessoa de uma proposta', () {
    testWidgets('só enquanto está pendente, e mostra o motivo', (tester) async {
      final home = AuditHousehold();
      await _open(tester, home);
      expect(
        find.byKey(const Key('luma-reassign-prop2-0'), skipOffstage: false),
        findsNothing,
      );
      // Uma tarefa sem ninguém disponível diz-o e deixa escolher.
      expect(find.textContaining(_t.lumaNobody), findsWidgets);
      await tapKey(tester, 'luma-reassign-prop1-4');
      await tapKey(tester, 'luma-reassign-who');
      await tester.tap(find.text('Rui').last);
      await tester.pumpAndSettle();
      await tapKey(tester, 'luma-reassign-save');
      expect(home.luma.calls, contains('reassign:prop1-4:u3'));
      expect(find.text(_t.lumaReassigned), findsOneWidget);
      expect(
        find.textContaining('Escolha de um admin.', skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets('num servidor sem a 0051, diz que não está disponível', (
      tester,
    ) async {
      final home = AuditHousehold()..luma.reassignError = missingFunction;
      await _open(tester, home);
      await tapKey(tester, 'luma-reassign-prop1-4');
      await tapKey(tester, 'luma-reassign-who');
      await tester.tap(find.text('Rui').last);
      await tester.pumpAndSettle();
      await tapKey(tester, 'luma-reassign-save');
      expect(find.text(_t.featureMissingTitle), findsOneWidget);
    });
  });

  group('compras sugeridas', () {
    AuditHousehold home() => AuditHousehold()
      ..suggestions.suggestions.addAll([
        ShoppingSuggestion(
          kind: SuggestionKind.usual,
          name: 'Leite',
          quantity: 6,
          unit: 'l',
          everyDays: 7,
          lastBoughtOn: DateTime(2026, 12, 19),
        ),
        ShoppingSuggestion(
          kind: SuggestionKind.expense,
          name: 'Café',
          quantity: 1,
          everyDays: 20,
          lastBoughtOn: DateTime(2026, 12, 26),
          shoppingItemId: 'i9',
        ),
      ]);

    testWidgets('põe na lista com a quantidade de sempre', (tester) async {
      final h = home();
      await openLumina(tester, h, route: AppRoutes.shopping);
      await tapKey(tester, 'suggest-do-Leite');
      expect(h.shopping.calls, contains('create:s1:Leite'));
      final added = h.shopping.items.last;
      expect((added.name, added.quantity, added.unit), ('Leite', 6, 'l'));
      expect(find.text(_t.suggestAdded('Leite')), findsOneWidget);
    });

    testWidgets('uma compra sem despesa abre o registo da despesa', (
      tester,
    ) async {
      final h = home();
      await openLumina(tester, h, route: AppRoutes.shopping);
      await tapKey(tester, 'suggest-do-Café');
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Café'), findsOneWidget);
      expect(h.shopping.calls, isNot(contains('create:s1:Café')));
    });

    testWidgets('«Não sugerir mais» tira a sugestão e pode anular-se', (
      tester,
    ) async {
      final h = home();
      await openLumina(tester, h, route: AppRoutes.shopping);
      await tapKey(tester, 'suggest-mute-Leite');
      expect(h.suggestions.muted, {'Leite'});
      expect(_key('suggest-Leite'), findsNothing);
      await tester.tap(find.text(_t.suggestUndo));
      await tester.pumpAndSettle();
      expect(h.suggestions.muted, isEmpty);
      await reveal(tester, 'suggest-Leite');
      expect(_key('suggest-Leite'), findsOneWidget);
    });

    testWidgets('descer e voltar a subir não as pede outra vez', (
      tester,
    ) async {
      final h = home();
      await openLumina(tester, h, route: AppRoutes.shopping);
      final reads = h.suggestions.reads;
      final list = tester.state<ScrollableState>(mainScrollable(tester));
      for (final end in [true, false]) {
        list.position.jumpTo(end ? list.position.maxScrollExtent : 0);
        await tester.pumpAndSettle();
      }
      expect(_key('suggest-section'), findsOneWidget);
      expect(h.suggestions.reads, reads);
    });

    testWidgets('sem sugestões não ocupa espaço', (tester) async {
      await openLumina(tester, AuditHousehold(), route: AppRoutes.shopping);
      expect(_key('suggest-section'), findsNothing);
      expect(_key('suggest-missing'), findsNothing);
    });
  });

  group('servidor por atualizar', () {
    AuditHousehold old({SpaceRole role = SpaceRole.admin}) =>
        AuditHousehold(role: role)
          ..maintenance.listError = missingFunction
          ..fairness.listError = missingTable
          ..suggestions.listError = missingFunction;

    testWidgets('os separadores novos avisam e os antigos funcionam', (
      tester,
    ) async {
      for (final tab in [_t.lumaTabMaintenance, _t.lumaTabFairness]) {
        await _open(tester, old(), tab: tab);
        expect(_key('feature-missing'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
      await _open(tester, old());
      expect(_key('luma-proposal-prop1'), findsOneWidget);
    });

    testWidgets('quem não é admin vê um só aviso', (tester) async {
      await _open(tester, old(role: SpaceRole.member));
      expect(
        find.byKey(const Key('feature-missing'), skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets('a lista de compras continua a funcionar', (tester) async {
      await openLumina(tester, old(), route: AppRoutes.shopping);
      expect(find.text(_t.suggestMissing), findsOneWidget);
      expect(_key('shopping-create'), findsOneWidget);
    });
  });

  testWidgets('uma peça premium recusada explica-se ao guardar', (
    tester,
  ) async {
    final home = AuditHousehold()
      ..decorAccess.access = const DecorAccess(premium: {'floor_stone'})
      ..decorations.saveError = const PostgrestException(
        message: 'Esta peça é premium',
        code: '23514',
      );
    await openLumina(
      tester,
      home,
      route: AppRoutes.customizeZone('z-k'),
      size: webDesktop,
    );
    await tester.tap(find.text(_t.decorTabFloor));
    await tester.pumpAndSettle();
    await tapKey(tester, 'floor_stone');
    await tapKey(tester, 'decor-save');
    expect(find.text(_t.decorPremiumLocked), findsOneWidget);
  });
}
