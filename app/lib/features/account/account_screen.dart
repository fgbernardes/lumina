import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/friendly_error.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/color_theme_provider.dart';
import '../../core/theme/living_home_provider.dart';
import '../../core/theme/lumina_palette.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../core/theme/theme_mode_provider.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/providers.dart';
import '../../shared/widgets/lumina_back_button.dart';
import '../../shared/widgets/lumina_dialogs.dart';
import '../../shared/widgets/lumina_page_list.dart';

/// Ecrã «A minha conta»: email (leitura), nome editável (1..60),
/// terminar sessão e eliminar a conta (R-25).
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();

  /// Nome gravado na conta. Nulo enquanto o perfil não chega.
  String? _savedName;
  bool _busy = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Só há o que guardar quando o nome escrito é outro e não está vazio.
  bool get _canSave {
    final typed = _name.text.trim();
    return !_busy && typed.isNotEmpty && typed != _savedName;
  }

  Future<void> _save() async {
    if (!_canSave) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final t = AppLocalizations.of(context);
    if (!validateForm(_form)) return;
    final name = _name.text.trim();
    setState(() {
      _busy = true;
      _saving = true;
      _error = null;
    });
    try {
      await container.read(accountRepositoryProvider).updateDisplayName(name);
      _savedName = name;
      container.invalidate(myDisplayNameProvider);
      final spaceId = container.read(currentSpaceProvider);
      if (spaceId != null) {
        container.invalidate(spaceMembersForSpaceProvider(spaceId));
        container.invalidate(spaceDashboardProvider(spaceId));
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.accountSaved)));
      }
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              _error = friendlyErrorMessage(t, e, fallback: t.accountSaveError),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _saving = false;
        });
      }
    }
  }

  Future<void> _signOut() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await signOutAndClear(ref);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(t, e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAccount() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    // O aviso final aparece já no ecrã de entrada, para onde o router leva
    // quem fica sem sessão.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final deleted = await openDialog<bool>(
        context,
        barrierDismissible: false,
        builder: (_) => const _DeleteAccountDialog(),
      );
      if (deleted != true || !mounted) return;
      await signOutAndClear(ref);
      messenger.showSnackBar(SnackBar(content: Text(t.accountDeleted)));
    } catch (_) {
      // Os erros a eliminar ficam no diálogo: aqui só falhou o fim da sessão.
      messenger.showSnackBar(
        SnackBar(content: Text(t.accountDeletedSignOutError)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final email = ref.watch(authRepositoryProvider).userEmail ?? '';
    final profile = ref.watch(myDisplayNameProvider);
    return Scaffold(
      appBar: AppBar(
        leading: const LuminaBackButton(),
        title: LuminaFitText(t.navAccount, oneLine: true),
      ),
      body: profile.when(
        loading: () => const LuminaLoading(),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(LuminaSpacing.lg),
          child: LuminaEmptyState(
            title: friendlyErrorMessage(t, e, fallback: t.accountLoadError),
            actionLabel: t.retry,
            onAction: () => ref.invalidate(myDisplayNameProvider),
          ),
        ),
        data: (displayName) {
          if (_savedName == null) _name.text = _savedName = displayName;
          return LuminaPageList(
            children: [
              LuminaTwoColumns(
                left: [
                  LuminaCard(
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (email.isNotEmpty) ...[
                            Text(
                              t.accountEmail,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                            const SizedBox(height: 4),
                            SelectionArea(
                              child: Text(
                                email,
                                key: const Key('account-email'),
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            key: const Key('account-name'),
                            controller: _name,
                            maxLength: kMaxDisplayNameLength,
                            autofillHints: const [AutofillHints.name],
                            // Com o botão desativado, é o campo que explica porquê.
                            autovalidateMode:
                                AutovalidateMode.onUserInteraction,
                            onFieldSubmitted: (_) => _save(),
                            decoration: InputDecoration(
                              labelText: t.accountName,
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.always,
                            ),
                            validator: (v) {
                              final len = (v ?? '').trim().length;
                              if (len < 1 || len > kMaxDisplayNameLength) {
                                return t.accountNameLength;
                              }
                              return null;
                            },
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 8),
                            LuminaErrorText(_error!),
                          ],
                          const SizedBox(height: 12),
                          ListenableBuilder(
                            listenable: _name,
                            builder: (_, _) => LuminaCardAction(
                              child: FilledButton(
                                key: const Key('account-save'),
                                onPressed: _canSave ? _save : null,
                                child: LuminaBusyLabel(
                                  busy: _saving,
                                  child: Text(t.accountSave),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: LuminaSpacing.md),
                  LuminaCardAction(
                    child: OutlinedButton.icon(
                      key: const Key('account-avatars'),
                      onPressed: _busy
                          ? null
                          : () =>
                                GoRouter.maybeOf(context)
                                    ?.push(AppRoutes.avatars),
                      icon: const Icon(Icons.face_rounded),
                      label: Text(t.accountAvatars),
                    ),
                  ),
                  const SizedBox(height: 12),
                  LuminaCardAction(
                    child: OutlinedButton.icon(
                      key: const Key('account-privacy'),
                      onPressed: _busy
                          ? null
                          : () =>
                                GoRouter.maybeOf(context)
                                    ?.push(AppRoutes.privacy),
                      icon: const Icon(Icons.policy_outlined),
                      label: Text(t.accountPrivacy),
                    ),
                  ),
                  const SizedBox(height: 12),
                  LuminaCardAction(
                    child: OutlinedButton.icon(
                      key: const Key('account-sign-out'),
                      onPressed: _busy ? null : _signOut,
                      icon: const Icon(Icons.logout),
                      label: Text(t.accountSignOut),
                    ),
                  ),
                  const SizedBox(height: LuminaSpacing.md),
                ],
                right: [
                  const _AppearanceCard(),
                  const SizedBox(height: LuminaSpacing.md),
                  const _LivingHomeCard(),
                ],
              ),
              const SizedBox(height: LuminaSpacing.lg),
              LuminaCardAction(
                child: OutlinedButton.icon(
                  key: const Key('account-delete'),
                  style: luminaDestructiveOutlineStyle(context),
                  onPressed: _busy ? null : _deleteAccount,
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: Text(t.accountDelete),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Confirmação de eliminar a conta. Fecha com `true` só depois de a base de
/// dados a eliminar; os erros ficam à vista aqui, para se poder tentar de novo.
class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _delete() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(accountRepositoryProvider).deleteAccount();
      if (mounted) closeDialog(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = accountDeleteErrorMessage(t, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: LuminaDialogTitle(
          t.accountDeleteTitle,
          icon: Icons.warning_amber_rounded,
          tone: LuminaBadgeTone.error,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t.accountDeleteIrreversible,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(t.accountDeleteRemoved),
            const SizedBox(height: 12),
            Text(t.accountDeleteKept),
            const SizedBox(height: 12),
            Text(t.accountDeleteSpaces),
            const SizedBox(height: 12),
            Text(t.accountDeleteChildren),
            if (_error != null) ...[
              const SizedBox(height: 12),
              LuminaErrorText(_error!, key: const Key('account-delete-error')),
            ],
          ],
        ),
        actions: [
          TextButton(
            key: const Key('account-delete-cancel'),
            autofocus: true,
            onPressed: _busy ? null : () => closeDialog(context, false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('account-delete-confirm'),
            style: luminaDestructiveStyle(context),
            onPressed: _busy ? null : _delete,
            child: LuminaBusyLabel(
              busy: _busy,
              busyLabel: t.accountDeleteBusy,
              child: Text(t.accountDeleteConfirm),
            ),
          ),
        ],
      ),
    );
  }
}

/// Nome de cada tema de cor.
String colorThemeLabel(AppLocalizations t, LuminaColorTheme theme) =>
    switch (theme) {
      LuminaColorTheme.azulLumina => t.themeColorAzulLumina,
      LuminaColorTheme.verdeAgua => t.themeColorVerdeAgua,
    };

/// Cartão «Aparência»: o tema de cor e o modo (claro, escuro ou sistema).
class _AppearanceCard extends ConsumerWidget {
  const _AppearanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final colorTheme = ref.watch(colorThemeProvider);
    final mode = ref.watch(themeModeProvider);
    final options = [
      (
        mode: ThemeMode.light,
        key: const Key('account-theme-light'),
        label: t.themeLight,
        icon: Icons.light_mode_outlined,
        activeIcon: Icons.light_mode,
      ),
      (
        mode: ThemeMode.dark,
        key: const Key('account-theme-dark'),
        label: t.themeDark,
        icon: Icons.dark_mode_outlined,
        activeIcon: Icons.dark_mode,
      ),
      (
        mode: ThemeMode.system,
        key: const Key('account-theme-system'),
        label: t.themeSystem,
        icon: Icons.brightness_auto_outlined,
        activeIcon: Icons.brightness_auto,
      ),
    ];
    final titles = Theme.of(context).textTheme;
    Widget heading(String text, TextStyle? style) =>
        Semantics(header: true, child: Text(text, style: style));
    return LuminaCard(
      key: const Key('account-appearance'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading(t.themeAppearance, titles.titleMedium),
          const SizedBox(height: 12),
          heading(t.themeColor, titles.labelMedium),
          const SizedBox(height: 4),
          for (final option in LuminaColorTheme.values)
            _AppearanceOption(
              optionKey: Key('account-color-${option.key}'),
              label: colorThemeLabel(t, option),
              leading: _ColorThemeSample(option),
              selected: colorTheme == option,
              onTap: () =>
                  ref.read(colorThemeProvider.notifier).setTheme(option),
            ),
          const SizedBox(height: 12),
          heading(t.themeMode, titles.labelMedium),
          const SizedBox(height: 4),
          for (final option in options)
            _AppearanceOption(
              optionKey: option.key,
              label: option.label,
              leading: Icon(
                mode == option.mode ? option.activeIcon : option.icon,
              ),
              selected: mode == option.mode,
              onTap: () =>
                  ref.read(themeModeProvider.notifier).setMode(option.mode),
            ),
        ],
      ),
    );
  }
}

/// Luz do dia, resposta tátil e sons: ligam-se e desligam-se aqui (V1).
class _LivingHomeCard extends ConsumerWidget {
  const _LivingHomeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final enabled = ref.watch(livingHomeProvider);
    Widget option(LivingHomeOption option, String title, String hint) =>
        SwitchListTile(
          key: Key('account-living-${option.name}'),
          contentPadding: EdgeInsets.zero,
          title: Text(title),
          subtitle: Text(hint),
          value: enabled.contains(option),
          onChanged: (on) =>
              ref.read(livingHomeProvider.notifier).set(option, enabled: on),
        );
    return LuminaCard(
      key: const Key('account-living-home'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(t.livingHomeTitle, style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: LuminaSpacing.xs),
          Text(t.livingHomeHint),
          option(
            LivingHomeOption.daylight,
            t.livingHomeDaylight,
            t.livingHomeDaylightHint,
          ),
          if (ref.watch(hapticsSupportedProvider))
            option(
              LivingHomeOption.haptics,
              t.livingHomeHaptics,
              t.livingHomeHapticsHint,
            ),
          option(
            LivingHomeOption.sound,
            t.livingHomeSound,
            t.livingHomeSoundHint,
          ),
        ],
      ),
    );
  }
}

/// Amostra redonda de um tema: metade da cor de ação, metade do fundo suave.
/// Só enfeita, porque o nome está ao lado.
class _ColorThemeSample extends StatelessWidget {
  const _ColorThemeSample(this.colorTheme);

  final LuminaColorTheme colorTheme;

  @override
  Widget build(BuildContext context) {
    final palette = colorTheme.of(Theme.of(context).brightness);
    return Container(
      width: 24,
      height: 24,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.tint,
        border: Border.all(color: context.palette.border, width: 1.5),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: 0.5,
          heightFactor: 1,
          child: ColoredBox(color: palette.scheme.primary),
        ),
      ),
    );
  }
}

class _AppearanceOption extends StatelessWidget {
  const _AppearanceOption({
    required this.optionKey,
    required this.label,
    required this.leading,
    required this.selected,
    required this.onTap,
  });

  final Key optionKey;
  final String label;
  final Widget leading;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: selected ? scheme.primaryContainer : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LuminaRadius.sm),
            side: selected
                ? BorderSide(color: scheme.primary, width: 2)
                : BorderSide(color: scheme.outline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: optionKey,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: LuminaTokens.touchMin,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    IconTheme.merge(
                      data: IconThemeData(color: fg),
                      child: leading,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: fg,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                    // Visto além da cor, para o estado ativo não depender só da cor.
                    if (selected) Icon(Icons.check_rounded, color: fg),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
