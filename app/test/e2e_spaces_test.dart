import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/domain/models/enums.dart';

import 'e2e_support.dart';

const _badInvite =
    'Não deu para aceitar o convite. Confirma o código e se ainda é válido.';

void main() {
  testWidgets('da conta nova a uma casa partilhada', (tester) async {
    final server = HouseServer();
    final copied = watchClipboard(tester);
    final ana = HouseDevice(server);

    await pickUp(tester, ana);
    await tester.tap(find.text('Criar conta').first);
    await tester.pumpAndSettle();
    await write(tester, 'auth-name', 'Ana');
    await write(tester, 'auth-email', 'ana@exemplo.pt');
    await write(tester, 'auth-password', 'segredo1');
    await tapKey(tester, 'auth-submit');
    expect(find.textContaining('enviámos um link'), findsOneWidget);

    ana.auth.openConfirmationEmail();
    await tester.pumpAndSettle();
    expect(
      find.text('Ainda não tens espaços. Cria o primeiro.'),
      findsOneWidget,
    );

    await tapKey(tester, 'space-create');
    await write(tester, 'space-name', '  Casa da Rua Nova  ');
    await tapKey(tester, 'space-create-submit');
    // Entra logo no espaço novo, que diz por onde começar.
    expect(find.byKey(const Key('my-all-clear')), findsOneWidget);

    await openFromHome(tester, 'Membros');
    await tapKey(tester, 'members-invite');
    await tapKey(tester, 'members-invite-create-confirm');
    await tapKey(tester, 'members-invite-copy-link');
    await tapKey(tester, 'members-invite-done');
    expect(find.text('Convites por aceitar'), findsOneWidget);

    // O Rui já tem conta mas está sem sessão: entra e volta ao convite.
    server.register('Rui');
    final rui = HouseDevice(server);
    await pickUp(tester, rui);
    rui.openLink(copied.last);
    await tester.pumpAndSettle();
    expect(
      find.text('Entra na tua conta para aceitar este convite.'),
      findsOneWidget,
    );
    await tapKey(tester, 'invite-login');
    await write(tester, 'auth-email', 'rui@exemplo.pt');
    await write(tester, 'auth-password', 'segredo1');
    await tapKey(tester, 'auth-submit');
    expect(
      find.text('Tens um convite para o espaço «Casa da Rua Nova».'),
      findsOneWidget,
    );
    await tapKey(tester, 'invite-accept');
    expect(find.byKey(const Key('my-all-clear')), findsOneWidget);
    expect(
      server.roleIn(server.spaceId('Casa da Rua Nova'), server.person('Rui')),
      (SpaceRole.member, 'resident'),
    );

    // A Ana volta a abrir a app: continua na casa e já vê o Rui.
    await pickUp(tester, ana);
    await openFromHome(tester, 'Membros');
    expect(find.text('Rui'), findsWidgets);
    expect(find.text('Convites por aceitar'), findsNothing);
  });

  testWidgets('um convite que já não serve não deixa entrar', (tester) async {
    final server = HouseServer();
    final ana = server.register('Ana');
    final rui = server.register('Rui');
    final casa = server.openHouse('Casa', ana, [rui]);
    final eva = HouseDevice(server, signedInAs: server.register('Eva'));

    Future<void> tryCode(String code) async {
      await pickUp(tester, eva);
      await tapKey(tester, 'space-accept-invite');
      await write(tester, 'space-accept-token', code);
      await tapKey(tester, 'space-accept-submit');
      expect(find.text(_badInvite), findsOneWidget, reason: code);
      expect(server.roleIn(casa, server.person('Eva')), isNull);
    }

    await tryCode('inventado');

    // Revogado pela Ana.
    final revoked = server.invite(casa, ana);
    await pickUp(tester, HouseDevice(server, signedInAs: ana));
    await tester.tap(find.text('Casa'));
    await tester.pumpAndSettle();
    await openFromHome(tester, 'Membros');
    await tapKey(
      tester,
      'members-invite-revoke-${server.allInvites.single.id}',
    );
    await tapKey(tester, 'members-invite-revoke-confirm');
    await expectMessage(tester, 'Convite revogado.');
    await tryCode(revoked);

    // De quem não é admin.
    await tryCode(server.invite(casa, rui));

    // Fora de prazo.
    final late = server.invite(casa, ana);
    server.now = server.now.add(const Duration(days: 8));
    await tryCode(late);

    // Só serve uma vez.
    final good = server.invite(casa, ana);
    await tester.pumpAndSettle();
    await pickUp(
      tester,
      HouseDevice(server, signedInAs: server.register('Zé')),
    );
    await tapKey(tester, 'space-accept-invite');
    await write(tester, 'space-accept-token', good);
    await tapKey(tester, 'space-accept-submit');
    expect(server.roleIn(casa, server.person('Zé')), isNotNull);
    await tryCode(good);
  });

  testWidgets('mudar o nome, passar a posse, sair e apagar', (tester) async {
    final server = HouseServer();
    final ana = server.register('Ana');
    final rui = server.register('Rui');
    final casa = server.openHouse('Casa', ana, [rui]);
    final anaDevice = HouseDevice(server, signedInAs: ana);

    await pickUp(tester, anaDevice, size: webDesktop);
    await tapKey(tester, 'space-actions-$casa');
    await tapKey(tester, 'space-rename-$casa');
    await write(tester, 'space-rename-field', 'Casa nova');
    await tapKey(tester, 'space-rename-save');
    await expectMessage(tester, 'Nome do espaço atualizado.');
    await tester.tap(find.text('Casa nova'));
    await tester.pumpAndSettle();

    // A dona não sai sem passar a posse.
    await openFromHome(tester, 'Membros');
    await tapKey(tester, 'members-leave-space');
    expect(find.byKey(const Key('members-leave-owner-body')), findsOneWidget);
    await tapKey(tester, 'members-leave-owner-transfer');
    if (find.byKey(const Key('members-transfer-confirm')).evaluate().isEmpty) {
      await tapKey(tester, 'members-leave-owner-pick-${rui.id}');
    }
    await tapKey(tester, 'members-transfer-confirm');
    await expectMessage(tester, 'Posse passada.');
    expect(server.roleIn(casa, rui), (SpaceRole.admin, 'owner'));

    await tapKey(tester, 'members-leave-space');
    await tapKey(tester, 'members-leave-confirm');
    expect(server.roleIn(casa, ana), isNull);
    expect(
      find.text('Ainda não tens espaços. Cria o primeiro.'),
      findsOneWidget,
    );

    // O Rui, agora dono, só apaga a casa se escrever o nome exato.
    await pickUp(tester, HouseDevice(server, signedInAs: rui));
    await tapKey(tester, 'space-actions-$casa');
    await tapKey(tester, 'space-delete-$casa');
    await write(tester, 'space-delete-confirm-field', 'casa');
    await tapKey(tester, 'space-delete-confirm');
    expect(server.spaceNames, ['Casa nova']);
    await write(tester, 'space-delete-confirm-field', 'Casa nova');
    await tapKey(tester, 'space-delete-confirm');
    await expectMessage(tester, 'Espaço apagado.');
    expect(server.spaceNames, isEmpty);
  });

  testWidgets('quem é removido perde o acesso à casa', (tester) async {
    final server = HouseServer();
    final ana = server.register('Ana');
    final rui = server.register('Rui');
    final casa = server.openHouse('Casa', ana, [rui]);
    final ruiDevice = HouseDevice(server, signedInAs: rui);
    await ruiDevice.store.write(rui.id, casa);
    final anaDevice = HouseDevice(server, signedInAs: ana);
    await anaDevice.store.write(ana.id, casa);

    await pickUp(tester, ruiDevice, size: narrowPhone, mode: ThemeMode.dark);
    expect(find.byKey(const Key('my-all-clear')), findsOneWidget);

    await pickUp(tester, anaDevice, size: narrowPhone, mode: ThemeMode.dark);
    await openFromHome(tester, 'Membros');
    await tapKey(tester, 'members-actions-${rui.id}');
    await tapKey(tester, 'members-remove-${rui.id}');
    await tapKey(tester, 'members-remove-confirm');
    await expectMessage(tester, 'Membro removido.');

    await pickUp(tester, ruiDevice, size: narrowPhone, mode: ThemeMode.dark);
    expect(
      find.text('Ainda não tens espaços. Cria o primeiro.'),
      findsOneWidget,
    );
  });

  testWidgets('cada espaço só mostra o que é seu', (tester) async {
    final server = HouseServer();
    final ana = server.register('Ana');
    server
      ..openHouse('Casa', ana)
      ..openHouse('Praia', ana);
    await pickUp(tester, HouseDevice(server, signedInAs: ana));
    await tester.tap(find.text('Casa'));
    await tester.pumpAndSettle();
    await goTo(tester, 'Compras');
    await tapKey(tester, 'shopping-create');
    await write(tester, 'shopping-name', 'Pão');
    await tapKey(tester, 'shopping-create-submit');
    expect(find.text('Pão'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(RegExp('^Espaço atual: Casa')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Praia'));
    await tester.pumpAndSettle();
    await goTo(tester, 'Compras');
    expect(find.text('Pão'), findsNothing);
    expect(server.item('Pão').spaceId, server.spaceId('Casa'));
  });
}
