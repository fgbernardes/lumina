import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/i18n/gen/app_localizations.dart';
import '../../../core/theme/lumina_palette.dart';
import '../../../core/theme/lumina_tokens.dart';
import '../../../core/theme/lumina_widgets.dart';
import '../../../domain/models/decor_access.dart';
import '../../../domain/models/decor_parts.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/zone_decoration.dart';
import '../../../shared/widgets/lumina_dialogs.dart';
import '../../../shared/widgets/premium_badge.dart';
import '../zone_floor.dart';
import 'decor_objects.dart';
import 'decor_surfaces.dart';
import 'decoration_draft.dart';
import 'plant_care.dart';

/// Fundo e contorno do que está escolhido, nas cores do tema em uso, com um
/// visto ao lado, para a cor não estar sozinha.
({Color fill, Color line}) _chosen(BuildContext context) =>
    (fill: context.palette.tint, line: context.palette.scheme.primary);

/// Cartão que se escolhe com um toque: uma opção do catálogo, um chão, uma cor.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    super.key,
    required this.selected,
    required this.label,
    required this.onTap,
    required this.child,
    this.minHeight = LuminaTokens.touchMin,
  });

  final bool selected;

  /// O que o leitor de ecrã diz, em vez do que está dentro.
  final String label;
  final VoidCallback onTap;
  final Widget child;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chosen = _chosen(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(LuminaRadius.sm),
      side: BorderSide(
        color: selected ? chosen.line : scheme.outlineVariant,
        width: selected ? 2 : 1,
      ),
    );
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? chosen.fill : scheme.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Que artigos são premium e, se for o caso, que edição os oferece. O símbolo
/// mostra-se sempre, mesmo quando são gratuitos (ADR-066).
class DecorPremium {
  const DecorPremium({this.keys = const {}, this.editionName});

  final Set<String> keys;
  final String? editionName;

  /// O que o leitor de ecrã junta ao nome do artigo.
  String? labelOf(AppLocalizations t, String? key) => keys.contains(key)
      ? PremiumBadge.labelFor(t, editionName: editionName)
      : null;

  Widget? badgeOf(String? key) => keys.contains(key)
      ? PremiumBadge.compact(editionName: editionName)
      : null;

  /// Porque é que há símbolos no catálogo. Só aparece se houver algum.
  Widget? hint(BuildContext context, AppLocalizations t) => keys.isEmpty
      ? null
      : Text(
          editionName == null ? t.editionElsewhere : t.editionIncluded,
          key: const Key('decor-premium-hint'),
          style: Theme.of(context).textTheme.bodySmall,
        );
}

class _ChosenMark extends StatelessWidget {
  const _ChosenMark();

  @override
  Widget build(BuildContext context) {
    final chosen = _chosen(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: chosen.fill, shape: BoxShape.circle),
      child: Icon(Icons.check_circle_rounded, size: 20, color: chosen.line),
    );
  }
}

/// Filas de cartões da mesma largura, com a altura do maior de cada fila.
class _CardRows extends StatelessWidget {
  const _CardRows({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    spacing: LuminaSpacing.sm,
    children: [
      for (var i = 0; i < children.length; i += columns)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: LuminaSpacing.sm,
            children: [
              for (var j = i; j < i + columns; j++)
                Expanded(
                  child: j < children.length
                      ? children[j]
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
    ],
  );
}

/// Quantas colunas cabem sem partir nenhuma palavra de [names], até [most].
int _columnsFor(
  BuildContext context, {
  required double width,
  required Iterable<String> names,
  required TextStyle? style,
  required int most,
  double chrome = 16,
}) {
  final scaler = MediaQuery.textScalerOf(context);
  final widest = names
      .expand((name) => name.split(' '))
      .map((word) => luminaTextWidth(context, word, style, scaler))
      .fold<double>(0, math.max);
  for (var columns = most; columns > 1; columns--) {
    final card = (width - (columns - 1) * LuminaSpacing.sm) / columns;
    if (card - chrome >= widest) return columns;
  }
  return 1;
}

/// O que se está a procurar no catálogo. Fica no editor, para não se perder ao
/// passar por «Chão» ou «Paredes».
class DecorSearch {
  final text = TextEditingController();
  DecorCategory? category;
}

/// Pesquisa, categorias e cartões dos objetos.
class DecorCatalog extends StatefulWidget {
  const DecorCatalog({
    super.key,
    required this.draft,
    required this.search,
    required this.suggested,
    required this.wrapCategories,
    required this.showCategories,
    this.extra = const [],
    this.access = DecorAccess.none,
    this.premium = const DecorPremium(),
  });

  final Iterable<DecorPiece> extra;
  final DecorAccess access;
  final DecorPremium premium;

  final DecorationDraft draft;
  final DecorSearch search;

  /// Categoria do tipo da divisão, logo a seguir a «Tudo».
  final DecorCategory? suggested;

  /// Em computador as categorias passam à linha seguinte: com o rato não se
  /// arrasta uma fila para o lado.
  final bool wrapCategories;

  /// No telemóvel a barra do objeto toma o lugar das categorias.
  final bool showCategories;

  @override
  State<DecorCatalog> createState() => _DecorCatalogState();
}

class _DecorCatalogState extends State<DecorCatalog> {
  TextEditingController get _search => widget.search.text;
  DecorCategory? get _category => widget.search.category;

  void _show(DecorCategory? category) =>
      setState(() => widget.search.category = category);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final wanted = searchable(_search.text);
    final found = [
      for (final item in <DecorPiece>[...DecorItem.values, ...widget.extra])
        if ((!item.isReward || widget.access.unlocked.contains(item.key)) &&
            (_category == null || item.category == _category) &&
            searchable(pieceName(t, item)).contains(wanted))
          item,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: LuminaSpacing.sm,
      children: [
        TextField(
          key: const Key('decor-search'),
          controller: _search,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: t.decorSearch,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    key: const Key('decor-search-clear'),
                    tooltip: t.decorSearchClear,
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(_search.clear),
                  ),
          ),
        ),
        if (widget.showCategories) _categories(t),
        ?widget.premium.hint(context, t),
        if (found.isEmpty) _nothing(t) else _cards(t, found),
      ],
    );
  }

  Widget _categories(AppLocalizations t) {
    final suggested = widget.suggested;
    final chips = [
      for (final category in [
        null,
        ?suggested,
        for (final c in DecorCategory.values)
          if (c != suggested) c,
      ])
        _chip(
          category,
          category == null
              ? t.decorCategoryAll
              : t.decorCategoryName(category.name),
        ),
    ];
    if (widget.wrapCategories) {
      return Wrap(spacing: LuminaSpacing.sm, children: chips);
    }
    return SingleChildScrollView(
      key: const Key('decor-categories'),
      scrollDirection: Axis.horizontal,
      child: Row(spacing: LuminaSpacing.sm, children: chips),
    );
  }

  Widget _chip(DecorCategory? category, String label) {
    final selected = category == _category;
    final chosen = _chosen(context);
    return ChoiceChip(
      key: Key('decor-category-${category?.name ?? 'all'}'),
      label: Text(label),
      selected: selected,
      checkmarkColor: chosen.line,
      selectedColor: chosen.fill,
      side: selected ? BorderSide(color: chosen.line, width: 2) : null,
      onSelected: (_) => _show(category),
    );
  }

  Widget _nothing(AppLocalizations t) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: LuminaSpacing.sm),
        child: Semantics(liveRegion: true, child: Text(t.decorSearchEmpty)),
      ),
      if (_category != null)
        TextButton(
          key: const Key('decor-search-everywhere'),
          onPressed: () => _show(null),
          child: Text(t.decorSearchEverywhere),
        ),
    ],
  );

  Widget _cards(AppLocalizations t, List<DecorPiece> items) => LayoutBuilder(
    builder: (context, box) {
      final columns = _columnsFor(
        context,
        width: box.maxWidth,
        // Pelo catálogo todo, para as colunas não mudarem ao procurar.
        names: <DecorPiece>[
          ...DecorItem.values,
          ...widget.extra,
        ].map((i) => pieceName(t, i)),
        style: Theme.of(context).textTheme.labelMedium,
        most: 3,
        chrome: 10,
      );
      return _CardRows(
        columns: columns,
        children: [for (final i in items) _card(t, i, single: columns == 1)],
      );
    },
  );

  Widget _card(AppLocalizations t, DecorPiece item, {required bool single}) {
    final theme = Theme.of(context);
    final name = pieceName(t, item);
    final fits = widget.draft.room.canHold(item);
    final selected = widget.draft.choice?.key == item.key;
    final texts = [
      Text(
        name,
        textAlign: single ? null : TextAlign.center,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurface,
        ),
      ),
      if (!fits)
        Text(
          t.decorTooBigCard,
          textAlign: single ? null : TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
    ];
    final picture = Stack(
      clipBehavior: Clip.none,
      children: [
        DecorItemThumbnail(item),
        if (widget.premium.badgeOf(item.key) case final badge?)
          Positioned(left: -4, top: -4, child: badge),
        if (selected)
          const Positioned(right: -4, top: -4, child: _ChosenMark()),
      ],
    );
    return _ChoiceCard(
      key: Key('decor-item-${item.key}'),
      selected: selected,
      label: [
        t.decorItemSize(name, item.width, item.height),
        if (!fits) t.decorTooBigCard,
        ?widget.premium.labelOf(t, item.key),
      ].join(', '),
      onTap: () {
        if (!widget.access.canUse(item.key)) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(t.decorPremiumLocked)));
          return;
        }
        widget.draft.choose(selected ? null : item);
      },
      minHeight: single ? 80 : 112,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: single ? 8 : 4, vertical: 8),
        child: single
            ? Row(
                spacing: 12,
                children: [
                  picture,
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: texts,
                    ),
                  ),
                ],
              )
            : Column(spacing: 4, children: [picture, ...texts]),
      ),
    );
  }
}

/// Uma amostra de chão ou de parede: 48 dp, com o nome ao lado.
class _Swatch extends StatelessWidget {
  const _Swatch({
    super.key,
    required this.name,
    required this.selected,
    required this.onTap,
    required this.sample,
    this.round = false,
    this.premiumLabel,
    this.premiumBadge,
  });

  final String? premiumLabel;
  final Widget? premiumBadge;

  final String name;
  final bool selected;
  final VoidCallback onTap;
  final Widget sample;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final chosen = _chosen(context);
    final radius = BorderRadius.circular(round ? 24 : 10);
    return _ChoiceCard(
      selected: selected,
      label: [name, ?premiumLabel].join(', '),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          spacing: 10,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  foregroundDecoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(
                      color: selected
                          ? chosen.line
                          : Theme.of(context).colorScheme.outline,
                      width: selected ? 3 : 1,
                    ),
                  ),
                  child: ClipRRect(borderRadius: radius, child: sample),
                ),
                if (premiumBadge != null)
                  Positioned(left: -5, top: -5, child: premiumBadge!),
                if (selected)
                  const Positioned(right: -5, top: -5, child: _ChosenMark()),
              ],
            ),
            Expanded(
              child: Text(
                name,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Swatches extends StatelessWidget {
  const _Swatches({required this.names, required this.children});

  final List<String> names;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => _CardRows(
      columns: _columnsFor(
        context,
        width: box.maxWidth,
        names: names,
        style: Theme.of(context).textTheme.labelMedium,
        most: 2,
        // Amostra, folgas e contorno.
        chrome: 48 + 10 + 16 + 4,
      ),
      children: children,
    ),
  );
}

/// Os 9 chãos: o de sempre e os 8 à escolha.
class DecorFloorChoices extends StatelessWidget {
  const DecorFloorChoices({
    super.key,
    required this.draft,
    required this.kind,
    this.premium = const DecorPremium(),
  });

  final DecorPremium premium;

  final DecorationDraft draft;
  final ZoneKind kind;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final palette = context.palette;
    final options = <DecorFloor?>[null, ...DecorFloor.values];
    String nameOf(DecorFloor? floor) =>
        floor == null ? t.decorFloorDefault : t.decorFloorName(floor.key);
    return _Swatches(
      names: [for (final f in options) nameOf(f)],
      children: [
        for (final floor in options)
          _Swatch(
            key: Key(floor?.key ?? 'floor_default'),
            name: nameOf(floor),
            premiumLabel: premium.labelOf(t, floor?.key),
            premiumBadge: premium.badgeOf(floor?.key),
            selected: draft.current.floor == floor,
            onTap: () => draft.setFloor(floor),
            sample: floor == null
                ? ColoredBox(
                    color: palette.zones.of(kind),
                    child: CustomPaint(
                      painter: ZoneFloorPainter(
                        kind: kind,
                        isDark: palette.darkZones,
                      ),
                    ),
                  )
                : CustomPaint(painter: DecorFloorPainter(floor)),
          ),
      ],
    );
  }
}

/// As 7 cores de parede: a de sempre e as 6 à escolha.
class DecorWallChoices extends StatelessWidget {
  const DecorWallChoices({
    super.key,
    required this.draft,
    this.premium = const DecorPremium(),
  });

  final DecorPremium premium;

  final DecorationDraft draft;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final onDark = context.darkGround(chosenFloor: draft.current.floor != null);
    final options = <DecorWall?>[null, ...DecorWall.values];
    String nameOf(DecorWall? wall) =>
        wall == null ? t.decorWallDefault : t.decorWallName(wall.key);
    return _Swatches(
      names: [for (final w in options) nameOf(w)],
      children: [
        for (final wall in options)
          _Swatch(
            key: Key(wall?.key ?? 'wall_default'),
            name: nameOf(wall),
            premiumLabel: premium.labelOf(t, wall?.key),
            premiumBadge: premium.badgeOf(wall?.key),
            selected: draft.current.wall == wall,
            onTap: () => draft.setWall(wall),
            round: true,
            sample: ColoredBox(
              color: wall != null
                  ? decorWallColor(wall, onDark: onDark)
                  : context.palette.planWall,
            ),
          ),
      ],
    );
  }
}

/// Mover, rodar, mudar a cor, retirar e concluir, com as setas quando se está a
/// mover.
class DecorObjectBar extends StatelessWidget {
  const DecorObjectBar({super.key, required this.draft});

  final DecorationDraft draft;

  /// Largura de cada botão, pela ordem deles: a do nome, para caberem todos
  /// numa fila só.
  static List<double> _needs(BuildContext context) {
    final t = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.labelMedium;
    final scaler = MediaQuery.textScalerOf(context);
    return [
      for (final name in [
        t.decorMove,
        t.decorRotate,
        t.decorColorShort,
        t.decorRemove,
        t.decorDone,
      ])
        math.max(
          LuminaTokens.touchMin,
          luminaTextWidth(context, name, style, scaler) + 8,
        ),
    ];
  }

  /// Os botões cabem numa fila só em [width]? Se não, passam a duas ou três.
  static bool fitsOneRow(BuildContext context, double width) {
    final needs = _needs(context);
    return needs.reduce((a, b) => a + b) +
            (needs.length - 1) * LuminaSpacing.sm <=
        width;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final error = Theme.of(context).colorScheme.error;
    final buttons = [
      _button(
        context,
        'decor-move',
        Icons.open_with_rounded,
        t.decorMove,
        draft.toggleMoving,
        selected: draft.moving,
      ),
      _button(
        context,
        'decor-rotate',
        Icons.rotate_90_degrees_cw_outlined,
        t.decorRotate,
        draft.rotate,
      ),
      if (draft.selected?.item != null)
        _button(
          context,
          'decor-color',
          Icons.palette_outlined,
          t.decorColorShort,
          () => openDecorColors(context, draft),
          spoken: t.decorColor,
        ),
      _button(
        context,
        'decor-remove',
        Icons.delete_outline_rounded,
        t.decorRemove,
        draft.remove,
        color: error,
      ),
      _button(
        context,
        'decor-done',
        Icons.check_rounded,
        t.decorDone,
        () => draft.select(null),
      ),
    ];
    return Column(
      key: const Key('decor-object-bar'),
      spacing: LuminaSpacing.sm,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final needs = _needs(context);
            if (draft.selected?.item == null) needs.removeAt(2);
            if (!fitsOneRow(context, box.maxWidth)) {
              return _CardRows(
                columns: MediaQuery.textScalerOf(context).scale(1) > 1.3
                    ? 2
                    : 3,
                children: buttons,
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: LuminaSpacing.sm,
                children: [
                  for (final (i, button) in buttons.indexed)
                    Expanded(flex: needs[i].round(), child: button),
                ],
              ),
            );
          },
        ),
        if (draft.moving)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: LuminaSpacing.sm,
            children: [
              for (final (key, icon, label, dx, dy) in [
                ('left', Icons.arrow_back_rounded, t.decorMoveLeft, -1, 0),
                ('up', Icons.arrow_upward_rounded, t.decorMoveUp, 0, -1),
                ('down', Icons.arrow_downward_rounded, t.decorMoveDown, 0, 1),
                ('right', Icons.arrow_forward_rounded, t.decorMoveRight, 1, 0),
              ])
                IconButton.outlined(
                  key: Key('decor-move-$key'),
                  tooltip: label,
                  icon: Icon(icon),
                  onPressed: () => draft.nudge(dx, dy),
                ),
            ],
          ),
      ],
    );
  }

  Widget _button(
    BuildContext context,
    String key,
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool selected = false,
    Color? color,
    String? spoken,
  }) {
    final tint = color ?? Theme.of(context).colorScheme.primary;
    return _ChoiceCard(
      key: Key(key),
      selected: selected,
      label: spoken ?? label,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: tint),
            Text(
              label,
              maxLines: 1,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: color ?? Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Abre as cores do objeto selecionado.
Future<void> openDecorColors(BuildContext context, DecorationDraft draft) =>
    openDialog<void>(context, builder: (_) => _DecorColorDialog(draft: draft));

/// As cores do objeto selecionado, parte a parte (ADR-062). Cada toque muda
/// logo a prévia e desfaz-se como os outros passos.
class _DecorColorDialog extends StatelessWidget {
  const _DecorColorDialog({required this.draft});

  final DecorationDraft draft;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) {
        final object = draft.selected;
        final item = object?.item;
        if (object == null || item == null) return const SizedBox.shrink();
        return LuminaFormDialog(
          title: t.decorColor,
          icon: Icons.palette_outlined,
          children: [
            MergeSemantics(
              child: Row(
                spacing: 12,
                children: [
                  DecorItemThumbnail.of(object, size: 88),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          t.decorItemName(item.key),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          item.isPlant
                              ? t.decorColorPlantHint
                              : t.decorColorHint,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            for (final part in item.parts) _part(context, t, object, part),
            if (item.isPlant)
              SwitchListTile(
                key: const Key('decor-pebbles'),
                contentPadding: EdgeInsets.zero,
                title: Text(t.decorPebbles),
                subtitle: Text(t.decorPebblesHint),
                value: object.pebbles,
                onChanged: draft.setPebbles,
              ),
          ],
        );
      },
    );
  }

  Widget _part(
    BuildContext context,
    AppLocalizations t,
    DecorObject object,
    DecorPart part,
  ) {
    final current = object.paint[part];
    final partName = t.decorPartName(part.name);
    String nameOf(DecorColor? color) => t.decorColorName(color?.key ?? 'other');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: LuminaSpacing.sm,
      children: [
        Semantics(
          header: true,
          child: Text(
            t.decorColorOf(partName, nameOf(current)),
            key: Key('decor-part-${part.name}'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        Wrap(
          spacing: LuminaSpacing.sm,
          runSpacing: LuminaSpacing.sm,
          children: [
            for (final color in [null, ...part.palette])
              _ColorDot(
                key: Key(
                  'decor-paint-${part.name}-${color?.key ?? 'original'}',
                ),
                color: color,
                name: nameOf(color),
                label: t.decorColorOf(partName, nameOf(color)),
                selected: color == current,
                onTap: () => draft.setColor(part, color),
              ),
          ],
        ),
      ],
    );
  }
}

/// Uma cor à escolha, num círculo de 48 dp. O nome aparece ao passar o rato e a
/// cor escolhida está escrita por cima da fila.
class _ColorDot extends StatelessWidget {
  const _ColorDot({
    super.key,
    required this.color,
    required this.name,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// Nulo é a cor de origem.
  final DecorColor? color;
  final String name;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = CircleBorder(
      side: BorderSide(
        color: selected ? _chosen(context).line : scheme.outline,
        width: selected ? 3 : 1,
      ),
    );
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: name,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: color == null ? scheme.surface : Color(color!.argb),
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                customBorder: shape,
                child: SizedBox.square(
                  dimension: LuminaTokens.touchMin,
                  child: color == null
                      ? Icon(
                          Icons.format_color_reset_outlined,
                          color: scheme.onSurface,
                        )
                      : null,
                ),
              ),
            ),
            if (selected)
              const Positioned(right: -4, top: -4, child: _ChosenMark()),
          ],
        ),
      ),
    );
  }
}

/// Objetos da divisão em lista: a maneira de os escolher sem tocar na planta.
class DecorObjectList extends StatelessWidget {
  const DecorObjectList({
    super.key,
    required this.draft,
    this.onPick,
    this.premium = const DecorPremium(),
  });

  final DecorPremium premium;

  final DecorationDraft draft;

  /// Depois de escolher um objeto da lista.
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final objects = draft.current.drawable;
    if (objects.isEmpty) {
      return Text(t.decorListEmpty, key: const Key('decor-list-empty'));
    }
    return Column(
      children: [
        for (final object in objects)
          _row(context, t, object, draft.selected?.id == object.id),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    AppLocalizations t,
    DecorObject object,
    bool selected,
  ) {
    final chosen = _chosen(context);
    final misfit = draft.isMisfit(object);
    final details = [
      describeDecorPosition(t, draft.room, object),
      if (object.plant case final plant?) describePlant(t, plant),
      if (misfit) t.decorDoesNotFit,
    ].join(', ');
    final name = pieceName(t, object.piece!);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: [name, ?premium.labelOf(t, object.catalogKey), details].join(', '),
      excludeSemantics: true,
      onTap: () => _pick(object),
      child: ListTile(
        key: Key('decor-object-${object.id}'),
        minTileHeight: LuminaTokens.touchMin,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuminaRadius.sm),
          side: selected
              ? BorderSide(color: chosen.line, width: 2)
              : BorderSide.none,
        ),
        tileColor: selected ? chosen.fill : null,
        leading: DecorItemThumbnail.of(object, size: 40),
        title: switch (premium.badgeOf(object.catalogKey)) {
          null => Text(name),
          final badge => Row(
            spacing: LuminaSpacing.sm,
            children: [
              Flexible(child: Text(name)),
              badge,
            ],
          ),
        },
        subtitle: Text(details),
        trailing: misfit
            ? Icon(
                Icons.error_outline,
                color: Theme.of(context).colorScheme.error,
              )
            : selected
            ? Icon(Icons.check_rounded, color: chosen.line)
            : null,
        onTap: () => _pick(object),
      ),
    );
  }

  void _pick(DecorObject object) {
    draft.select(object.id);
    onPick?.call();
  }
}

/// «Sofá, coluna 2, linha 3, rodado 90 graus», para o leitor de ecrã.
String describeDecorObject(
  AppLocalizations t,
  DecorRoom room,
  DecorObject object,
) =>
    '${pieceName(t, object.piece!)}, '
    '${describeDecorPosition(t, room, object)}';

/// «coluna 2, linha 3, rodado 90 graus», pela célula de cima à esquerda.
String describeDecorPosition(
  AppLocalizations t,
  DecorRoom room,
  DecorObject object,
) {
  final spot = room.spotOf(object);
  return [
    t.decorPosition(math.max(1, spot.column + 1), math.max(1, spot.row + 1)),
    if (object.rotation != 0) t.decorRotated(object.rotation),
  ].join(', ');
}
