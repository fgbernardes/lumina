import 'package:flutter/material.dart';

import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';

/// Largura dos formulários em diálogo. Em telemóvel o diálogo encolhe sozinho.
const double luminaDialogWidth = 420;

/// Verdadeiro se nada está aberto por cima do ecrã (ou do diálogo) de
/// [context].
bool isOnTop(BuildContext context) => ModalRoute.of(context)?.isCurrent ?? true;

/// Abre um diálogo uma só vez: num duplo clique o segundo toque chega antes de
/// o diálogo se desenhar e abriria outro igual por cima.
Future<T?> openDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) async {
  if (!isOnTop(context)) return null;
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push<T>(
    _LuminaDialogRoute<T>(
      context: context,
      builder: builder,
      barrierDismissible: barrierDismissible,
      barrierColor: Theme.of(context).dialogTheme.barrierColor,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
    ),
  );
}

/// Diálogo que segura os toques enquanto se fecha. Sem isto, o segundo toque
/// de um duplo clique atravessava-o e carregava no que estivesse por baixo.
class _LuminaDialogRoute<T> extends DialogRoute<T> {
  _LuminaDialogRoute({
    required super.context,
    required super.builder,
    super.barrierDismissible,
    super.barrierColor,
    super.themes,
    super.traversalEdgeBehavior,
  });

  @override
  Iterable<OverlayEntry> createOverlayEntries() => [
    OverlayEntry(
      builder: (_) => AnimatedBuilder(
        animation: animation!,
        builder: (_, _) => animation!.status == AnimationStatus.reverse
            ? const ExcludeSemantics(
                child: AbsorbPointer(child: SizedBox.expand()),
              )
            : const SizedBox.shrink(),
      ),
    ),
    ...super.createOverlayEntries(),
  ];
}

/// Fecha o diálogo de [context] uma só vez. Num duplo clique o segundo toque
/// chega com o diálogo já a sair e fecharia também o ecrã de baixo.
void closeDialog<T>(BuildContext context, [T? result]) {
  if (isOnTop(context)) Navigator.of(context).pop(result);
}

/// Botão cheio das ações que apagam ou não têm volta atrás.
ButtonStyle luminaDestructiveStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: scheme.error,
    foregroundColor: scheme.onError,
  ).copyWith(side: const WidgetStatePropertyAll(BorderSide.none));
}

/// Botão de contorno que leva a apagar alguma coisa. A confirmação vem depois.
ButtonStyle luminaDestructiveOutlineStyle(BuildContext context) {
  final error = Theme.of(context).colorScheme.error;
  return OutlinedButton.styleFrom(
    foregroundColor: error,
    side: BorderSide(color: error, width: 1.2),
  );
}

/// Cabeçalho dos diálogos da app: o ícone da ação e o título. Com letra muito
/// grande o ícone sai, para o título não se partir a meio das palavras.
class LuminaDialogTitle extends StatelessWidget {
  const LuminaDialogTitle(
    this.title, {
    super.key,
    required this.icon,
    this.tone = LuminaBadgeTone.success,
  });

  final String title;
  final IconData icon;
  final LuminaBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final showIcon = scale <= 1.3;
    // O diálogo mede o conteúdo antes de o desenhar, e aí não se pode usar o
    // LuminaFitText. Em telemóvel a largura é a do ecrã, menos as margens de
    // fora e as de dentro, que o AlertDialog encolhe de 24 até 8 dp.
    final inner = 24 * (1 - 2 / 3 * (scale.clamp(1, 2) - 1));
    final room =
        MediaQuery.sizeOf(context).width - 2 * (LuminaSpacing.md + inner);
    return Row(
      spacing: 12,
      children: [
        if (showIcon) LuminaIconTile(icon, tone: tone),
        Expanded(
          child: Text(
            title,
            textScaler: showIcon
                ? null
                : luminaFitScaler(
                    context,
                    title.split(' '),
                    DefaultTextStyle.of(context).style,
                    room,
                  ),
          ),
        ),
      ],
    );
  }
}

/// Pergunta de confirmação da app: título, consequência e dois botões. O foco
/// começa em «Cancelar», para um Enter distraído não apagar nada.
///
/// Devolve verdadeiro só quando a pessoa confirma.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  String? cancelLabel,
  String? warning,
  Key? bodyKey,
  Key? warningKey,
  Key? confirmKey,
  Key? cancelKey,
  bool destructive = false,
}) async {
  final cancel = cancelLabel ?? AppLocalizations.of(context).cancel;
  final confirmed = await openDialog<bool>(
    context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: LuminaDialogTitle(
        title,
        icon: destructive
            ? Icons.warning_amber_rounded
            : Icons.help_outline_rounded,
        tone: destructive ? LuminaBadgeTone.error : LuminaBadgeTone.success,
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(body, key: bodyKey),
          if (warning != null)
            Text(
              warning,
              key: warningKey,
              style: TextStyle(
                color: Theme.of(dialogContext).colorScheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          key: cancelKey,
          autofocus: true,
          onPressed: () => closeDialog(dialogContext, false),
          child: Text(cancel),
        ),
        FilledButton(
          key: confirmKey,
          style: destructive ? luminaDestructiveStyle(dialogContext) : null,
          onPressed: () => closeDialog(dialogContext, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Formulário em diálogo, igual em toda a app: desloca-se quando não cabe,
/// separa os campos, mostra o erro lá dentro e, enquanto grava, não fecha nem
/// aceita outro envio.
class LuminaFormDialog extends StatelessWidget {
  const LuminaFormDialog({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.submitLabel,
    this.onSubmit,
    this.submitKey,
    this.cancelKey,
    this.formKey,
    this.busy = false,
    this.error,
    this.errorKey,
    this.destructive = false,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  /// Nulo num diálogo só de leitura: fica apenas o botão «Fechar».
  final String? submitLabel;

  /// Nulo deixa o botão desativado.
  final VoidCallback? onSubmit;
  final Key? submitKey;
  final Key? cancelKey;
  final GlobalKey<FormState>? formKey;
  final bool busy;
  final String? error;
  final Key? errorKey;
  final bool destructive;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      scrollable: true,
      title: LuminaDialogTitle(
        title,
        icon: icon,
        tone: destructive ? LuminaBadgeTone.error : LuminaBadgeTone.success,
      ),
      content: SizedBox(
        width: luminaDialogWidth,
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: LuminaSpacing.md,
            children: [
              ...children,
              if (error != null) LuminaErrorText(error!, key: errorKey),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: cancelKey,
          onPressed: busy ? null : () => closeDialog(context),
          child: Text(
            submitLabel == null
                ? AppLocalizations.of(context).close
                : AppLocalizations.of(context).cancel,
          ),
        ),
        if (submitLabel != null)
          FilledButton(
            key: submitKey,
            style: destructive ? luminaDestructiveStyle(context) : null,
            onPressed: busy ? null : onSubmit,
            child: LuminaBusyLabel(busy: busy, child: Text(submitLabel!)),
          ),
      ],
    ),
  );
}

/// Valida o formulário e mostra o primeiro campo errado, que num diálogo
/// comprido pode estar fora da vista.
bool validateForm(GlobalKey<FormState> form) {
  final invalid = form.currentState!.validateGranularly();
  if (invalid.isEmpty) return true;
  _bringIntoView(invalid.first.context);
  return false;
}

void _bringIntoView(BuildContext context) => context
    .findRenderObject()
    ?.showOnScreen(duration: const Duration(milliseconds: 200));

/// Mensagem que aparece depois de uma ação: é lida em voz alta assim que
/// aparece e trazida para a vista, mesmo que o ecrã esteja deslocado.
class LuminaLiveMessage extends StatefulWidget {
  const LuminaLiveMessage({
    super.key,
    required this.message,
    required this.child,
  });

  /// O texto de [child]. Quando muda, a mensagem volta a ser mostrada.
  final String message;
  final Widget child;

  @override
  State<LuminaLiveMessage> createState() => _LuminaLiveMessageState();
}

class _LuminaLiveMessageState extends State<LuminaLiveMessage> {
  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(LuminaLiveMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message) _show();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _bringIntoView(context);
  });

  @override
  Widget build(BuildContext context) =>
      Semantics(liveRegion: true, child: widget.child);
}

/// Erro de um formulário, na cor de erro do tema.
class LuminaErrorText extends StatelessWidget {
  const LuminaErrorText(this.message, {super.key, this.textAlign});

  final String message;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => LuminaLiveMessage(
    message: message,
    child: Text(
      message,
      textAlign: textAlign,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

/// Texto de um botão, trocado por uma roda enquanto a ação decorre. O botão
/// fica do mesmo tamanho e o leitor de ecrã ouve [busyLabel].
class LuminaBusyLabel extends StatelessWidget {
  const LuminaBusyLabel({
    super.key,
    required this.busy,
    required this.child,
    this.busyLabel,
  });

  final bool busy;
  final Widget child;
  final String? busyLabel;

  @override
  Widget build(BuildContext context) => busy
      ? Stack(
          alignment: Alignment.center,
          children: [
            Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: child,
            ),
            SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                semanticsLabel:
                    busyLabel ?? AppLocalizations.of(context).loadingLabel,
                // A cor das letras do botão, seja qual for o estado dele.
                color: DefaultTextStyle.of(context).style.color,
              ),
            ),
          ],
        )
      : child;
}

/// Calendário da app. Em computador abre ao alto, porque deitado o Flutter
/// encolhe os dias para 34 dp de altura; em telemóvel gasta menos margem, para
/// cada dia ficar o maior possível. Com letra grande, ou num ecrã baixo demais
/// para dias fáceis de acertar com o dedo, abre logo o campo para escrever a
/// data (o botão do calendário continua lá).
Future<DateTime?> pickLuminaDate(
  BuildContext context, {
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  // Uma data guardada fora do intervalo faria o calendário rebentar.
  final initial = initialDate.isBefore(firstDate)
      ? firstDate
      : initialDate.isAfter(lastDate)
      ? lastDate
      : initialDate;
  var mode =
      MediaQuery.textScalerOf(context).scale(1) >
              _calendarTextScale(MediaQuery.of(context)) ||
          !_calendarFits(MediaQuery.of(context))
      ? DatePickerEntryMode.input
      : DatePickerEntryMode.calendar;
  return openDialog<DateTime>(
    context,
    builder: (_) => StatefulBuilder(
      builder: (dialogContext, setState) {
        final media = MediaQuery.of(dialogContext);
        final size = media.size;
        final sideways = size.width > size.height;
        return MediaQuery(
          data: media.copyWith(
            size: sideways && _calendarFits(media)
                ? Size(size.height - 1, size.height)
                : size,
            textScaler: mode == DatePickerEntryMode.calendar
                ? media.textScaler.clamp(
                    maxScaleFactor: _calendarTextScale(media),
                  )
                : media.textScaler,
          ),
          child: Localizations.override(
            context: dialogContext,
            locale: const Locale('pt', 'PT'),
            child: DatePickerDialog(
              initialDate: initial,
              firstDate: firstDate,
              lastDate: lastDate,
              initialEntryMode: mode,
              onDatePickerModeChange: (next) => setState(() => mode = next),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: _calendarMargin,
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Maior aumento de letra em que ainda cabem os números do calendário e, num
/// ecrã mais estreito, o mês e o ano ao lado das setas.
double _calendarTextScale(MediaQueryData media) =>
    media.size.width < 340 ? 1 : 1.3;

/// Margem por cima e por baixo do calendário.
const double _calendarMargin = 8;

/// Verdade se, ao alto, cada dia fica com pelo menos 44 dp de altura: cabeçalho
/// (120), mês (52), os dias da semana e seis semanas, e os botões (52).
bool _calendarFits(MediaQueryData media) =>
    media.size.height - media.padding.vertical >=
    120 + 52 + 7 * 44 + 52 + 2 * _calendarMargin;

/// Lista pendente da app: ocupa a largura toda e um nome comprido acaba em
/// reticências (ou passa à segunda linha, com a lista aberta) em vez de
/// transbordar.
DropdownButtonFormField<T> luminaDropdown<T>(
  BuildContext context, {
  Key? key,
  required String label,
  required T? value,
  required List<(T, String)> options,
  required ValueChanged<T?>? onChanged,
  FormFieldValidator<T>? validator,
}) => DropdownButtonFormField<T>(
  key: key,
  initialValue: value,
  isExpanded: true,
  itemHeight: null,
  // A mesma letra dos outros campos.
  style: Theme.of(context).textTheme.bodyLarge,
  iconDisabledColor: Theme.of(context).disabledColor,
  decoration: InputDecoration(labelText: label),
  items: [
    for (final (option, text) in options)
      DropdownMenuItem<T>(
        value: option,
        child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
  ],
  selectedItemBuilder: (_) => [
    for (final (_, text) in options)
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: LuminaFitText(text, oneLine: true),
      ),
  ],
  validator: validator,
  onChanged: onChanged,
);

/// Campo de data: tem o aspeto dos outros campos, mas abre o calendário. Com
/// [onClear] mostra ao lado um botão para tirar a data.
class LuminaDateField extends StatelessWidget {
  const LuminaDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
    this.clearKey,
    this.clearTooltip,
    this.showIcon = true,
  });

  final String label;
  final String value;

  /// Falso quando o campo é estreito e a data precisa do espaço todo. Com letra
  /// muito grande o ícone sai sempre.
  final bool showIcon;

  /// Nulo deixa a data só de leitura.
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final Key? clearKey;
  final String? clearTooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hugeText = MediaQuery.textScalerOf(context).scale(1) > 1.5;
    final field = InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: onTap == null || !showIcon || hugeText
            ? null
            : Icon(Icons.event_outlined, color: scheme.onSurfaceVariant),
        suffixIconConstraints: const BoxConstraints(
          minWidth: 40,
          minHeight: LuminaTokens.touchMin,
        ),
      ),
      child: Text(value),
    );
    final tappable = MergeSemantics(
      child: onTap == null
          ? field
          : Semantics(
              button: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(LuminaRadius.field),
                onTap: onTap,
                child: field,
              ),
            ),
    );
    if (onClear == null) return tappable;
    return Row(
      children: [
        Expanded(child: tappable),
        IconButton(
          key: clearKey,
          tooltip: clearTooltip,
          icon: const Icon(Icons.clear),
          onPressed: onClear,
        ),
      ],
    );
  }
}
