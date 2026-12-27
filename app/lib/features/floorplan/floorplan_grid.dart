import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/formatters.dart';
import '../../core/i18n/gen/app_localizations.dart';
import '../../core/theme/lumina_tokens.dart';
import '../../core/theme/lumina_widgets.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/floorplan.dart';
import '../../domain/models/zone_decoration.dart';
import '../../shared/widgets/lumina_illustrations.dart';
import 'decoration/decor_objects.dart';
import 'decoration/decor_surfaces.dart';
import 'floorplan_walls.dart';
import 'zone_floor.dart';

/// Área de toque de uma divisão: pelo menos 48 dp de lado, sem sair da planta.
/// Num telemóvel uma divisão com uma só linha fica com 18 dp de altura.
Rect _touchRect(Rect cell, Size plan) {
  final width = math.max(
    cell.width,
    math.min(LuminaTokens.touchMin, plan.width),
  );
  final height = math.max(
    cell.height,
    math.min(LuminaTokens.touchMin, plan.height),
  );
  return Rect.fromLTWH(
    (cell.center.dx - width / 2).clamp(0, math.max(0, plan.width - width)),
    (cell.center.dy - height / 2).clamp(0, math.max(0, plan.height - height)),
    width,
    height,
  );
}

/// A planta vista de cima, com as divisões, a decoração de cada uma e as
/// paredes por cima.
class FloorplanGrid extends StatelessWidget {
  const FloorplanGrid({
    super.key,
    required this.plan,
    required this.zones,
    this.decorations = const {},
    this.selectedZoneId,
    this.openByZone = const {},
    this.statusFor,
    this.onZoneTap,
    this.editing,
    this.maxWidth = 520,
  });
  final Floorplan plan;
  final List<Zone> zones;

  /// Decoração por id da divisão. Sem ela, a divisão tem o aspeto de sempre.
  final Map<String, ZoneDecoration> decorations;
  final String? selectedZoneId;
  final Map<String, int> openByZone;
  final String Function(Zone zone)? statusFor;
  final void Function(Zone zone)? onZoneTap;

  /// No editor: a divisão que se está a personalizar e o que vai por cima
  /// dela. As outras ficam esbatidas e nenhuma se pode tocar.
  final FloorplanEditing? editing;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final outerWall = isDark
        ? LuminaTokens.escuroBorda
        : LuminaTokens.azulPetroleo.withValues(alpha: 0.72);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: AspectRatio(
          aspectRatio: plan.gridCols / plan.gridRows,
          child: LayoutBuilder(
            builder: (context, c) {
              final inner = Size(c.maxWidth - 8, c.maxHeight - 8);
              final cell = (inner.width / plan.gridCols).clamp(1.0, 200.0);
              // As mais pequenas ficam por cima, para a área de toque delas
              // ganhar à da vizinha grande.
              final bySize = [...zones]
                ..sort((a, b) => _area(b).compareTo(_area(a)));
              return Container(
                key: const Key('floorplan-grid'),
                decoration: BoxDecoration(
                  color: isDark
                      ? LuminaTokens.escuroSuperficie
                      : LuminaTokens.superficieSuave,
                  borderRadius: BorderRadius.circular(LuminaRadius.md),
                  border: Border.all(color: outerWall, width: 4),
                  boxShadow: isDark
                      ? const []
                      : const [
                          BoxShadow(
                            color: LuminaTokens.sombraPlanta,
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    for (final z in bySize) _zone(t, z, cell, inner),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: FloorplanWallsPainter(
                            plan: plan,
                            zones: zones,
                            cell: cell,
                            wallColor: isDark
                                ? LuminaTokens.escuroBorda.withValues(
                                    alpha: 0.72,
                                  )
                                : LuminaTokens.azulPetroleo.withValues(
                                    alpha: 0.48,
                                  ),
                            colors: {
                              for (final z in zones)
                                if (decorations[z.id] case final decoration?)
                                  if (decoration.wall case final wall?)
                                    z.id: decorWallColor(
                                      wall,
                                      onDark:
                                          isDark && decoration.floor == null,
                                    ),
                            },
                          ),
                        ),
                      ),
                    ),
                    if (editing case final editing?)
                      Positioned.fromRect(
                        rect: _gridRect(editing.zone, cell),
                        child: editing.builder(context, cell),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  static Rect _gridRect(Zone z, double cell) =>
      Rect.fromLTWH(z.x * cell, z.y * cell, z.width * cell, z.height * cell);

  Widget _zone(AppLocalizations t, Zone z, double cell, Size inner) {
    final visible = Rect.fromLTWH(
      z.x * cell + _wallRoom,
      z.y * cell + _wallRoom,
      math.max(12, z.width * cell - 2 * _wallRoom),
      math.max(12, z.height * cell - 2 * _wallRoom),
    );
    final decoration = decorations[z.id] ?? ZoneDecoration.none;
    final editing = this.editing;
    Widget cellAs(_ZoneLook look) => _FloorplanZoneCell(
      zone: z,
      label: zoneLabel(t, z.name),
      selected: z.id == selectedZoneId,
      isOk: (openByZone[z.id] ?? 0) == 0,
      decoration: decoration,
      cell: cell,
      onTap: onZoneTap == null ? null : () => onZoneTap!(z),
      look: look,
      showFurniture:
          look != _ZoneLook.active || (editing?.showFurniture ?? true),
    );
    if (editing != null) {
      return Positioned.fromRect(
        rect: visible,
        child: ExcludeSemantics(
          child: IgnorePointer(
            child: editing.zone.id == z.id
                ? cellAs(_ZoneLook.active)
                // O nome fica com a cor inteira, para se ler.
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Opacity(opacity: 0.55, child: cellAs(_ZoneLook.backdrop)),
                      cellAs(_ZoneLook.name),
                    ],
                  ),
          ),
        ),
      );
    }
    final touch = _touchRect(visible, inner);
    final count = decoration.known.length;
    final wilted = decoration.wiltedPlants;
    return Positioned.fromRect(
      rect: touch,
      child: Semantics(
        container: true,
        button: true,
        selected: z.id == selectedZoneId,
        label: [
          zoneLabel(t, z.name),
          zoneKindLabel(t, z.kind),
          ?statusFor?.call(z),
          if (count > 0) t.decorObjectCount(count),
          if (wilted > 0) t.plantWiltedCount(wilted),
        ].join(', '),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onZoneTap == null ? null : () => onZoneTap!(z),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              math.max(0, visible.left - touch.left),
              math.max(0, visible.top - touch.top),
              math.max(0, touch.right - visible.right),
              math.max(0, touch.bottom - visible.bottom),
            ),
            child: cellAs(_ZoneLook.full),
          ),
        ),
      ),
    );
  }
}

/// Folga entre a linha da grelha e a divisão, para a parede.
const _wallRoom = 2.5;

/// A divisão aberta no editor e o que se desenha por cima dela.
class FloorplanEditing {
  const FloorplanEditing({
    required this.zone,
    required this.builder,
    this.showFurniture = true,
  });

  final Zone zone;

  /// Falso enquanto se vê a prévia de um objeto do catálogo.
  final bool showFurniture;
  final Widget Function(BuildContext context, double cell) builder;
}

int _area(Zone zone) => zone.width * zone.height;

/// O que se mostra de uma divisão. No editor, a que se está a decorar aparece
/// sem nome, selo nem cantos, e as outras em duas camadas: o chão e os móveis
/// esbatidos, e o nome por cima.
enum _ZoneLook { full, active, backdrop, name }

class _FloorplanZoneCell extends StatelessWidget {
  const _FloorplanZoneCell({
    required this.zone,
    required this.label,
    required this.selected,
    required this.isOk,
    required this.decoration,
    required this.cell,
    required this.onTap,
    required this.look,
    required this.showFurniture,
  });

  final Zone zone;
  final String label;
  final bool selected;
  final bool isOk;
  final ZoneDecoration decoration;
  final double cell;
  final VoidCallback? onTap;

  final _ZoneLook look;
  final bool showFurniture;

  /// Um chão escolhido é claro nos dois temas: por cima dele usam-se as cores
  /// do tema claro.
  bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark &&
      decoration.floor == null;

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark(context);
    final floor = decoration.floor;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(6),
    );
    if (look == _ZoneLook.name) return LayoutBuilder(builder: _content);
    return Material(
      color: floor == null
          ? zoneFill(zone.kind, isDark: isDark)
          : decorFloorColor(floor),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('floorplan-zone-${zone.id}'),
        customBorder: shape,
        onTap: onTap,
        // O nome e o estado já vêm na etiqueta da divisão.
        child: ExcludeSemantics(
          child: CustomPaint(
            painter: floor == null
                ? ZoneFloorPainter(kind: zone.kind, isDark: isDark)
                : DecorFloorPainter(floor),
            child: decoration.known.isEmpty
                ? LayoutBuilder(builder: _content)
                : CustomPaint(
                    key: Key('floorplan-zone-objects-${zone.id}'),
                    painter: DecorObjectsPainter(
                      decoration: decoration,
                      room: DecorRoom(zone.width, zone.height),
                      cell: cell,
                      onDark: isDark,
                      origin: const Offset(-_wallRoom, -_wallRoom),
                    ),
                    child: LayoutBuilder(builder: _content),
                  ),
          ),
        ),
      ),
    );
  }

  /// Nome inteiro em cima, móvel no espaço que sobra e selo no canto de baixo.
  /// As divisões não crescem com a letra: o nome passa à linha seguinte e, se
  /// uma palavra não couber, encolhe um pouco. Um nome comprido demais para a
  /// divisão está completo na lista ao lado da planta.
  Widget _content(BuildContext context, BoxConstraints box) {
    final isDark = _isDark(context);
    // Com objetos colocados o móvel automático sai da frente.
    final furnished =
        decoration.known.isNotEmpty || !showFurniture || look == _ZoneLook.name;
    final width = box.maxWidth;
    final height = box.maxHeight;
    // Uma divisão com uma só linha tem 18 dp de altura num telemóvel: o nome
    // vai ao meio, com o selo ao lado.
    final slim = height < 36;
    final badge = isOk && look == _ZoneLook.full
        ? _okBadge(isDark, small: slim || width < 56)
        : null;
    final selected = this.selected && look == _ZoneLook.full;
    final style = Theme.of(context).textTheme.labelSmall!.copyWith(
      color: isDark ? LuminaTokens.marfim : LuminaTokens.azulPetroleo,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    );
    final edge = width < 72 ? 5.0 : 8.0;
    final room = width - 2 * edge - (slim && isOk ? 18 : 0);
    final scaler = _nameScaler(
      context,
      style,
      room,
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: slim ? 1 : 1.3),
    );

    if (look == _ZoneLook.active) {
      final side = math.min(math.min(width, height) - 12, 120.0);
      return furnished || side < 18
          ? const SizedBox.expand()
          : Center(
              child: LuminaZoneFurniture(
                kind: zone.kind,
                size: side,
                isDark: isDark,
              ),
            );
    }

    if (slim) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: edge),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: _plate(
                isDark,
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                  textScaler: scaler,
                ),
              ),
            ),
            ?badge,
          ],
        ),
      );
    }

    final line = scaler.scale(style.fontSize!) * style.height!;
    // Reticências antes de uma palavra partida a meio.
    final wholeWords = _widestWord(context, style, scaler) <= room;
    final maxLines = wholeWords
        ? ((height - 10) / line).floor().clamp(1, 3)
        : 1;
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: maxLines,
    )..layout(maxWidth: room);
    final nameBottom = 6 + painter.height;
    final nameRight = edge + painter.width;
    painter.dispose();

    // Numa divisão baixa e larga o móvel cabe ao lado do nome, e não por baixo.
    final tall = height - 12;
    final alongside = (width - tall) / 2 > nameRight + 6;
    final top = alongside ? 6.0 : nameBottom + 2;
    final free = height - top - 6;
    final side = math.min(math.min(width - 12, free), _maxFurniture(free));
    // Sem folga para os dois lado a lado, o móvel chega-se para a esquerda.
    final beside = isOk && (width - side) / 2 < 26;
    return Stack(
      children: [
        Positioned(
          left: edge,
          right: edge,
          top: 6,
          child: Align(
            alignment: Alignment.topLeft,
            child: _plate(
              isDark,
              Text(
                label,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                style: style,
                textScaler: scaler,
              ),
            ),
          ),
        ),
        if (side >= 18 && !furnished)
          Positioned(
            left: 6,
            right: beside ? 24 : 6,
            top: top,
            bottom: 6,
            child: Center(
              child: LuminaZoneFurniture(
                kind: zone.kind,
                size: beside ? math.min(side, width - 30) : side,
                isDark: isDark,
              ),
            ),
          ),
        if (badge != null)
          Positioned(
            right: selected ? 9 : 6,
            bottom: selected ? 9 : 6,
            child: badge,
          ),
        // Quatro cantos de seleção, nunca um visto, que é do «Em dia».
        if (selected)
          Positioned.fill(
            child: LuminaCornerBrackets(
              color: isDark
                  ? LuminaTokens.turquesa
                  : LuminaTokens.verdeProfundo,
            ),
          ),
      ],
    );
  }

  /// Fundo atrás do nome quando há objetos por baixo dele, da cor do chão.
  /// Não muda o tamanho nem o lugar do texto.
  Widget _plate(bool isDark, Widget name) {
    if (look == _ZoneLook.backdrop) {
      return const SizedBox.shrink();
    }
    final floor = decoration.floor;
    // Um chão claro esbatido sobre o tema escuro fica a meio tom.
    final faded = look == _ZoneLook.name && floor != null;
    if (decoration.known.isEmpty && !faded) return name;
    final color = floor == null
        ? zoneFill(zone.kind, isDark: isDark)
        : decorFloorColor(floor);
    return CustomPaint(
      painter: _NamePlatePainter(color.withValues(alpha: 0.92)),
      child: name,
    );
  }

  /// Num ecrã largo o móvel cresce com a divisão, sem a encher.
  static double _maxFurniture(double free) =>
      math.max(72, math.min(free * 0.7, 120));

  /// Encolhe o nome só o preciso para a palavra mais comprida caber, até um
  /// mínimo que ainda se lê.
  TextScaler _nameScaler(
    BuildContext context,
    TextStyle style,
    double room,
    TextScaler scaler,
  ) {
    final size = style.fontSize!;
    var scale = scaler.scale(size) / size;
    while (scale > 0.8) {
      final widest = _widestWord(context, style, scaler);
      if (widest <= room) break;
      scale = math.max(0.8, scale * room / widest - 0.01);
      scaler = TextScaler.linear(scale);
    }
    return scaler;
  }

  double _widestWord(
    BuildContext context,
    TextStyle style,
    TextScaler scaler,
  ) => label
      .split(' ')
      .map((word) => luminaTextWidth(context, word, style, scaler))
      .reduce(math.max);

  Widget _okBadge(bool isDark, {required bool small}) {
    final color = isDark ? LuminaTokens.turquesa : LuminaTokens.verdeProfundo;
    return Container(
      key: Key('floorplan-zone-ok-${zone.id}'),
      padding: EdgeInsets.all(small ? 1 : 2),
      decoration: BoxDecoration(
        color: isDark
            ? LuminaTokens.escuroSucessoFundo
            : LuminaTokens.mentaSuave,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 1.2),
      ),
      child: Icon(Icons.check_rounded, size: small ? 10 : 12, color: color),
    );
  }
}

class _NamePlatePainter extends CustomPainter {
  const _NamePlatePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      (Offset.zero & size).inflate(2.5),
      const Radius.circular(5),
    ),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_NamePlatePainter old) => old.color != color;
}

Color zoneFill(ZoneKind kind, {bool isDark = false}) {
  if (isDark) {
    return switch (kind) {
      ZoneKind.kitchen => LuminaTokens.escuroDivisaoCozinha,
      ZoneKind.livingRoom => LuminaTokens.escuroDivisaoSala,
      ZoneKind.bedroom => LuminaTokens.escuroDivisaoQuarto,
      ZoneKind.bathroom => LuminaTokens.escuroDivisaoBanho,
      ZoneKind.laundry => LuminaTokens.escuroDivisaoLavandaria,
      ZoneKind.balcony => LuminaTokens.escuroDivisaoVaranda,
      ZoneKind.hallway => LuminaTokens.escuroDivisaoCorredor,
      ZoneKind.garageBay => LuminaTokens.escuroDivisaoGaragem,
      ZoneKind.storageArea => LuminaTokens.escuroDivisaoArrumos,
      ZoneKind.workspace => LuminaTokens.escuroDivisaoEscritorio,
      ZoneKind.outdoor => LuminaTokens.escuroDivisaoExterior,
      ZoneKind.other => LuminaTokens.escuroDivisaoOutra,
    };
  }
  return switch (kind) {
    ZoneKind.kitchen => LuminaTokens.divisaoCozinha,
    ZoneKind.livingRoom => LuminaTokens.divisaoSala,
    ZoneKind.bedroom => LuminaTokens.divisaoQuarto,
    ZoneKind.bathroom => LuminaTokens.divisaoBanho,
    ZoneKind.laundry => LuminaTokens.mentaSuave,
    ZoneKind.balcony => LuminaTokens.divisaoVaranda,
    ZoneKind.hallway => LuminaTokens.marfim,
    ZoneKind.garageBay => LuminaTokens.divisaoGaragem,
    ZoneKind.storageArea => LuminaTokens.divisaoArrumos,
    ZoneKind.workspace => LuminaTokens.divisaoEscritorio,
    ZoneKind.outdoor => LuminaTokens.divisaoExterior,
    ZoneKind.other => LuminaTokens.superficieSuave,
  };
}
