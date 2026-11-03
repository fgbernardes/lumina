import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';

void main() {
  test('pt_PT está suportado', () {
    expect(
      AppLocalizations.supportedLocales,
      contains(const Locale('pt', 'PT')),
    );
  });

  test('textos pt-PT e plural', () async {
    final t = await AppLocalizations.delegate.load(const Locale('pt', 'PT'));
    expect(t.navShopping, 'Compras');
    expect(t.navExpenses, 'Despesas');
    expect(t.openTasks(0), 'Sem tarefas abertas');
    expect(t.openTasks(1), '1 tarefa aberta');
    expect(t.openTasks(3), '3 tarefas abertas');
  });
}
