import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../data/repositories/providers.dart';
import '../../domain/models/space_edition.dart';
import '../../shared/widgets/lumina_back_button.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_page_list.dart';
import '../../shared/widgets/premium_badge.dart';
import 'space_home_screen.dart' show EditionCard;
import 'space_page.dart';

const _maxNameLength = 40;

/// «Gerar convite da Edição Especial»: para qualquer admin de um espaço da
/// edição.
class EditionInviteScreen extends StatelessWidget {
  const EditionInviteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SpacePage(
      title: t.editionInviteBar,
      builder: (context, ref, spaceId) => AdminOnly(
        spaceId: spaceId,
        child: Consumer(
          builder: (context, ref, _) => SpaceAsync(
            value: ref.watch(editionForSpaceProvider(spaceId)),
            errorMessage: t.editionLoadError,
            onRetry: () => ref.invalidate(editionForSpaceProvider(spaceId)),
            builder: (edition) => LuminaPageList(
              maxWidth: LuminaTokens.readingMaxWidth,
              children: edition == null
                  ? [
                      LuminaEmptyState(
                        key: const Key('edition-not-here'),
                        icon: Icons.workspace_premium_outlined,
                        title: t.editionInviteNotHere,
                      ),
                    ]
                  : [
                      _InviteForm(spaceId: spaceId, edition: edition),
                      const EditionCard(),
                    ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InviteForm extends ConsumerStatefulWidget {
  const _InviteForm({required this.spaceId, required this.edition});

  final String spaceId;
  final SpaceEdition edition;

  @override
  ConsumerState<_InviteForm> createState() => _InviteFormState();
}

class _InviteFormState extends ConsumerState<_InviteForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;

  /// O código verdadeiro, tal como o servidor o devolveu.
  ({String name, String code})? _ready;
  bool _copied = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !validateForm(_form)) return;
    final t = AppLocalizations.of(context);
    final name = _name.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final code = await ref
          .read(editionsRepositoryProvider)
          .invite(widget.spaceId, name: name, email: _email.text);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _copied = false;
        _ready = (name: name, code: code);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        // O único conflito possível é a pessoa já ter aceitado um convite.
        _error = e is PostgrestException && e.code == '23505'
            ? t.editionInviteAlready
            : friendlyErrorMessage(
                t,
                e,
                fallback: t.editionInviteError,
                creating: true,
              );
      });
    }
  }

  void _again() => setState(() {
    _ready = null;
    _name.clear();
    _email.clear();
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final ready = _ready;
    return LuminaCard(
      child: ready == null ? _fields(t) : _result(t, ready.name, ready.code),
    );
  }

  Widget _fields(AppLocalizations t) {
    final text = Theme.of(context).textTheme;
    final preview = previewEditionCode(widget.edition, _name.text);
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: LuminaSpacing.md,
        children: [
          Semantics(
            header: true,
            child: Text(t.editionInviteTitle, style: text.titleMedium),
          ),
          Text(t.editionInviteHint),
          TextFormField(
            key: const Key('edition-name'),
            controller: _name,
            enabled: !_busy,
            maxLength: _maxNameLength,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: t.editionInviteName),
            onChanged: (_) => setState(() {}),
            validator: (value) =>
                (value ?? '').trim().length > _maxNameLength ||
                    previewEditionCode(widget.edition, value ?? '') == null
                ? t.editionInviteNameInvalid
                : null,
          ),
          TextFormField(
            key: const Key('edition-email'),
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(labelText: t.editionInviteEmail),
            onFieldSubmitted: (_) => _submit(),
            validator: (value) =>
                RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                    .hasMatch((value ?? '').trim())
                ? null
                : t.authEmailInvalid,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(t.editionInvitePreview, style: text.titleSmall),
              Text(
                preview ?? t.editionInvitePreviewEmpty,
                key: const Key('edition-preview'),
                style: preview == null ? null : text.titleLarge,
              ),
              Text(t.editionInvitePreviewHint, style: text.bodySmall),
            ],
          ),
          if (_error != null)
            LuminaErrorText(_error!, key: const Key('edition-error')),
          LuminaCardAction(
            child: FilledButton(
              key: const Key('edition-submit'),
              onPressed: _busy ? null : _submit,
              child: LuminaBusyLabel(
                busy: _busy,
                child: Text(t.editionInviteSubmit),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _result(AppLocalizations t, String name, String code) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: LuminaSpacing.md,
      children: [
        LuminaLiveMessage(
          message: code,
          child: Text(t.editionInviteReady(name), style: text.titleMedium),
        ),
        SelectionArea(
          child: Text(
            code,
            key: const Key('edition-code'),
            style: text.headlineSmall,
          ),
        ),
        Text(t.editionInviteShare),
        if (_copied)
          LuminaLiveMessage(
            message: t.editionInviteCopied,
            child: Text(
              t.editionInviteCopied,
              key: const Key('edition-copied'),
              style: text.titleSmall,
            ),
          ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              key: const Key('edition-copy'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (mounted) setState(() => _copied = true);
              },
              icon: const Icon(Icons.copy_outlined),
              label: Text(t.editionInviteCopy),
            ),
            OutlinedButton(
              key: const Key('edition-again'),
              onPressed: _again,
              child: Text(t.editionInviteAnother),
            ),
          ],
        ),
      ],
    );
  }
}

/// Resgatar um código da Edição Especial. Não precisa de um espaço escolhido:
/// quem o recebe pode ainda não ter nenhum.
class RedeemCodeScreen extends ConsumerStatefulWidget {
  const RedeemCodeScreen({super.key});

  @override
  ConsumerState<RedeemCodeScreen> createState() => _RedeemCodeScreenState();
}

class _RedeemCodeScreenState extends ConsumerState<RedeemCodeScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _busy = false;
  bool _done = false;
  bool _missing = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !validateForm(_form)) return;
    final t = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await container.read(editionsRepositoryProvider).redeem(_code.text);
      // O acesso é da pessoa, em qualquer espaço. Não entra em nenhum novo.
      container.invalidate(decorAccessForSpaceProvider);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _done = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _missing = isFeatureMissing(e);
        final text = friendlyErrorMessage(t, e, fallback: t.redeemError);
        // Uma recusa do servidor é sempre o código não servir.
        _error =
            networkErrorHint(t, e) ??
            (text == t.errorSessionExpired ? text : t.redeemError);
      });
    }
  }

  /// Volta à casa em que estava ou, sem nenhuma escolhida, à lista de espaços.
  void _go() => context.go(
    ref.read(currentSpaceProvider) == null
        ? AppRoutes.spaces
        : AppRoutes.dashboard,
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: const LuminaBackButton(),
        title: LuminaFitText(t.redeemTitle, oneLine: true),
      ),
      body: LuminaPageList(
        maxWidth: LuminaTokens.readingMaxWidth,
        children: [
          if (_missing)
            const FeatureMissing()
          else if (_done) ...[
            LuminaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: LuminaSpacing.md,
                children: [
                  LuminaLiveMessage(
                    message: t.redeemDone,
                    child: Text(
                      t.redeemDone,
                      key: const Key('redeem-done'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  LuminaCardAction(
                    child: FilledButton(
                      key: const Key('redeem-go'),
                      onPressed: _go,
                      child: Text(t.redeemGo),
                    ),
                  ),
                ],
              ),
            ),
            const EditionCard(),
          ] else
            _fields(t),
        ],
      ),
    );
  }

  Widget _fields(AppLocalizations t) => LuminaCard(
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: LuminaSpacing.md,
        children: [
          Semantics(
            header: true,
            child: Text(
              t.editionTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Text(t.redeemHint),
          TextFormField(
            key: const Key('redeem-code'),
            controller: _code,
            enabled: !_busy,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: t.redeemCode),
            onFieldSubmitted: (_) => _submit(),
            validator: (value) =>
                isEditionCodeValid(value ?? '') ? null : t.redeemInvalid,
          ),
          if (_error != null)
            LuminaErrorText(_error!, key: const Key('redeem-error')),
          LuminaCardAction(
            child: FilledButton(
              key: const Key('redeem-submit'),
              onPressed: _busy ? null : _submit,
              child: LuminaBusyLabel(busy: _busy, child: Text(t.redeemSubmit)),
            ),
          ),
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: PremiumBadge(),
          ),
          Text(t.editionElsewhere),
        ],
      ),
    ),
  );
}
