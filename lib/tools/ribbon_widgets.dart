part of '../amitar_slides.dart';

class RibbonCommand {
  const RibbonCommand({
    this.icon,
    required this.labelFa,
    required this.labelEn,
    required this.onPressed,
    this.enabled = true,
    this.selected = false,
    this.previewColor,
    this.isColorPickerButton = false,
    this.isColorSwatch = false,
    this.iconOnly = false,
    this.shapePreview,
    this.cardPreview,
    this.samplePreview,
    this.sampleFontSize = 18,
    this.sampleBold = false,
    this.sampleItalic = false,
    this.sampleFontFamily,
    this.valueText,
    this.onValueSubmitted,
  });

  /// Optional symbol: tool tiles adapt to symbol-only, text-only, or both.
  final IconData? icon;
  final String labelFa;
  final String labelEn;
  final VoidCallback onPressed;
  final bool enabled;
  final bool selected;
  final Color? previewColor;
  final bool isColorPickerButton;
  final bool isColorSwatch;
  final bool iconOnly;
  final String? shapePreview;
  final String? cardPreview;
  final String? samplePreview;
  final double sampleFontSize;
  final bool sampleBold;
  final bool sampleItalic;
  final String? sampleFontFamily;
  final String? valueText;
  final ValueChanged<String>? onValueSubmitted;
}

class RibbonGroupData {
  const RibbonGroupData({
    required this.titleFa,
    required this.titleEn,
    required this.commands,
    this.colorControlGroup = false,
  });
  final String titleFa;
  final String titleEn;
  final List<RibbonCommand> commands;
  /// Forces the four semantic color actions into one atomic 2×2 group.
  /// This avoids accidentally splitting the slide-background control from the
  /// text/fill/outline controls when a tool group is refactored.
  final bool colorControlGroup;
}

/// A compact contextual ribbon. Group widths are content-driven; spare space is intentionally left empty.
class RibbonPanel extends StatefulWidget {
  const RibbonPanel({required this.groups, required this.isPersian, this.touchMode = false, super.key});
  final List<RibbonGroupData> groups;
  final bool isPersian;
  final bool touchMode;

  @override
  State<RibbonPanel> createState() => _RibbonPanelState();
}

class _RibbonPanelState extends State<RibbonPanel> {
  static const int _visibleCommandLimit = 9;
  static const int _maximumColumns = 3;

  final ScrollController _groupScrollController = ScrollController();

  @override
  void dispose() {
    _groupScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<RibbonGroupData> groups = widget.groups;
    final bool isPersian = widget.isPersian;
    final bool touchMode = widget.touchMode;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool shortViewport = MediaQuery.sizeOf(context).height < 440;
    final bool mobilePlatform = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        MediaQuery.sizeOf(context).shortestSide < 600;
    // Keep targets readable while reducing the overall ribbon footprint.
    // Mobile receives a shorter panel because the entire editor is scaled to
    // fit a landscape phone; desktop remains dense without clipping captions.
    final double panelHeight = mobilePlatform
        ? (shortViewport ? (touchMode ? 96 : 92) : (touchMode ? 104 : 100))
        : (shortViewport ? (touchMode ? 148 : 142) : (touchMode ? 172 : 166));
    final double valueCellWidth = touchMode ? 132 : 124;
    final double tileHeight = mobilePlatform
        ? (shortViewport ? (touchMode ? 28 : 26) : (touchMode ? 32 : 30))
        : (shortViewport ? (touchMode ? 36 : 34) : (touchMode ? 44 : 40));
    final double captionHeight = mobilePlatform ? 19 : 28;

    return AcrylicBackdrop(
      blur: 24,
      child: Container(
        height: panelHeight,
        padding: const EdgeInsetsDirectional.fromSTEB(9, 4, 9, 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: <Color>[
              scheme.surface.withValues(alpha: .62),
              scheme.surfaceContainerHigh.withValues(alpha: .44),
              scheme.primary.withValues(alpha: .035),
            ],
          ),
          border: Border(bottom: BorderSide(color: scheme.outlineVariant.withValues(alpha: .52))),
          boxShadow: <BoxShadow>[
            BoxShadow(color: scheme.shadow.withValues(alpha: .045), blurRadius: 13, offset: const Offset(0, 3)),
          ],
        ),
        child: LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
          final double available = constraints.maxWidth.isFinite ? constraints.maxWidth : 1200;
          final List<Widget> groupWidgets = <Widget>[];

          for (int groupIndex = 0; groupIndex < groups.length; groupIndex++) {
            final RibbonGroupData group = groups[groupIndex];
            assert(!group.colorControlGroup || (group.commands.length == 4 &&
                group.commands.every((RibbonCommand command) => command.isColorPickerButton)),
                'A color control group must contain exactly four color-picker commands.');
            // A colour picker is a single trigger. The four semantic targets are
            // kept together in a 2×2 block; swatches stay inside the shared dialog.
            final bool paletteGroup = group.commands.length == 1 &&
                group.commands.single.isColorPickerButton;
            final bool colorControlGroup = group.colorControlGroup &&
                group.commands.length == 4 &&
                group.commands.every((RibbonCommand command) => command.isColorPickerButton);
            final bool compactPalette = paletteGroup;
            final bool compactShapeGroup = group.commands.isNotEmpty &&
                group.commands.every((RibbonCommand command) => command.shapePreview != null);
            final bool compactCardGroup = group.commands.isNotEmpty &&
                group.commands.every((RibbonCommand command) => command.cardPreview != null);
            final bool compactPresetGroup = group.commands.isNotEmpty &&
                group.commands.every((RibbonCommand command) => command.samplePreview != null);
            // Desktop keeps a three-row palette. Phone layouts expose six
            // commands (two comfortable rows); the remainder stays in More so
            // reducing ribbon height does not force the tool tiles to shrink.
            final int visibleLimit = paletteGroup
                ? group.commands.length
                : math.min(mobilePlatform ? 6 : _visibleCommandLimit, group.commands.length);
            final List<RibbonCommand> visible = group.commands.take(visibleLimit).toList(growable: false);
            final List<RibbonCommand> overflow = group.commands.skip(visibleLimit).toList(growable: false);
            final List<RibbonCommand> actionCommands = visible.where((RibbonCommand command) => command.valueText == null).toList(growable: false);
            final List<RibbonCommand> valueCommands = visible.where((RibbonCommand command) => command.valueText != null).toList(growable: false);
            final int actionCount = actionCommands.length;
            final double cellWidth = (
              compactPalette
                  ? (touchMode ? 82 : 78)
                  : colorControlGroup
                      ? (touchMode ? 92 : 88)
                      : compactShapeGroup
                          ? (touchMode ? 76 : 72)
                          : compactCardGroup
                              ? (touchMode ? 86 : 82)
                              : compactPresetGroup
                                  ? (touchMode ? 76 : 72)
                                  : (touchMode ? 114 : 106)
            );
            final int columns = compactPalette
                ? 1
                : (colorControlGroup ? 2 : (actionCount <= 1 ? 1 : (actionCount <= 4 ? 2 : _maximumColumns)));
            final double effectiveMainAxisSpacing = 8;
            final int actionRows = actionCount == 0 ? 0 : (actionCount / columns).ceil();
            // Reserve a small bottom rail for the always-visible horizontal
            // scrollbar so it never covers the group caption.
            final double groupHeight = panelHeight - 12;
            // The group is bounded to the ribbon's real inner height. Three-row
            // groups retain their normal tile size on desktop; compact viewport
            // groups shrink only as much as required to prevent RenderFlex overflow.
            final double bodyHeight = math.max(24, groupHeight - 9 - captionHeight).toDouble();
            final double effectiveTileHeight = actionRows == 0
                ? tileHeight
                : math.min(tileHeight, (bodyHeight - ((actionRows - 1) * effectiveMainAxisSpacing)) / actionRows);
            final double gridWidth = actionCount == 0 ? 0 : (columns * cellWidth) + ((columns - 1) * effectiveMainAxisSpacing);
            final double gridHeight = actionRows == 0 ? 0 : (actionRows * effectiveTileHeight) + ((actionRows - 1) * effectiveMainAxisSpacing);
            // Value controls remain individually usable; groups with many value
            // controls scroll inside the same bounded body instead of overflowing.
            final String groupCaption = isPersian ? group.titleFa : group.titleEn;
            final TextPainter captionMeasure = TextPainter(
              text: TextSpan(text: groupCaption, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
              textDirection: isPersian ? TextDirection.rtl : TextDirection.ltr,
              maxLines: 2,
            )..layout(maxWidth: 360);
            final double baseWidth = gridWidth + (valueCommands.isEmpty ? 0 : valueCellWidth + 9) + (overflow.isNotEmpty ? 34 : 24);
            final double naturalWidth = math.max(baseWidth, math.min(420, captionMeasure.width + 72));

            groupWidgets.add(
              Container(
                key: ValueKey<String>('ribbon-group-${group.titleEn}'),
                height: groupHeight,
                width: naturalWidth,
                margin: const EdgeInsetsDirectional.only(end: 12),
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 3),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      scheme.surfaceContainerHighest.withValues(alpha: .26),
                      scheme.surface.withValues(alpha: .18),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: scheme.outlineVariant.withValues(alpha: .42)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.max,
                  children: <Widget>[
                    SizedBox(
                      height: bodyHeight,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          if (actionCommands.isNotEmpty)
                            SizedBox(
                              width: gridWidth,
                              height: gridHeight,
                              child: GridView.builder(
                                padding: EdgeInsets.zero,
                                shrinkWrap: false,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  crossAxisSpacing: effectiveMainAxisSpacing,
                                  mainAxisSpacing: effectiveMainAxisSpacing,
                                  mainAxisExtent: effectiveTileHeight,
                                ),
                                itemCount: actionCommands.length,
                                itemBuilder: (BuildContext context, int commandIndex) {
                                  final RibbonCommand command = actionCommands[commandIndex];
                                  final String label = isPersian ? command.labelFa : command.labelEn;
                                  return _RibbonActionTile(
                                    key: ValueKey<String>('ribbon-${group.titleEn}-$commandIndex'),
                                    command: command,
                                    label: label,
                                    isPersian: isPersian,
                                    touchMode: touchMode,
                                    tileHeight: effectiveTileHeight,
                                    compactColor: colorControlGroup,
                                    compactCatalog: compactShapeGroup || compactCardGroup || compactPresetGroup,
                                    dense: cellWidth < 76,
                                  );
                                },
                              ),
                            ),
                          if (valueCommands.isNotEmpty) ...<Widget>[
                            const SizedBox(width: 5),
                            SizedBox(
                              width: valueCellWidth,
                              height: bodyHeight,
                              child: SingleChildScrollView(
                                primary: false,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    for (int valueIndex = 0; valueIndex < valueCommands.length; valueIndex++) ...<Widget>[
                                      if (valueIndex > 0) const SizedBox(height: 4),
                                      SizedBox(
                                        height: tileHeight,
                                        child: _RibbonActionTile(
                                          key: ValueKey<String>('ribbon-value-${group.titleEn}-$valueIndex'),
                                          command: valueCommands[valueIndex],
                                          label: isPersian ? valueCommands[valueIndex].labelFa : valueCommands[valueIndex].labelEn,
                                          isPersian: isPersian,
                                          touchMode: touchMode,
                                          tileHeight: tileHeight,
                                          compactColor: false,
                                          compactCatalog: false,
                                          dense: false,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(
                      height: captionHeight,
                      child: Row(
                        children: <Widget>[
                          if (overflow.isNotEmpty)
                            SizedBox(
                              width: 28,
                              child: PopupMenuButton<int>(
                                tooltip: isPersian ? 'نمایش گزینه‌های بیشتر' : 'Show additional tools',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 40, minHeight: 32),
                                onSelected: (int index) => overflow[index].onPressed(),
                                child: Center(child: Icon(FluentIcons.more_horizontal_24_regular, color: scheme.onSurfaceVariant, size: 18)),
                                itemBuilder: (BuildContext context) => List<PopupMenuEntry<int>>.generate(
                                  overflow.length,
                                  (int index) => PopupMenuItem<int>(
                                    value: index,
                                    enabled: overflow[index].enabled,
                                    child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                                      if (overflow[index].cardPreview != null)
                                        SizedBox(
                                          width: 28,
                                          height: 19,
                                          child: CustomPaint(
                                            painter: _RibbonCardPreviewPainter(
                                              overflow[index].cardPreview!,
                                              scheme.primary,
                                              scheme.primary.withValues(alpha: .12),
                                              scheme.outlineVariant,
                                            ),
                                          ),
                                        )
                                      else if (overflow[index].shapePreview != null)
                                        SizedBox.square(
                                          dimension: 21,
                                          child: CustomPaint(
                                            painter: _RibbonShapePreviewPainter(
                                              overflow[index].shapePreview!,
                                              scheme.primary,
                                              scheme.primary.withValues(alpha: .16),
                                            ),
                                          ),
                                        )
                                      else if (overflow[index].previewColor != null)
                                        Container(
                                          width: 20,
                                          height: 20,
                                          decoration: BoxDecoration(
                                            color: overflow[index].previewColor,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: scheme.onSurface.withValues(alpha: .24)),
                                          ),
                                        )
                                      else if (overflow[index].samplePreview != null)
                                        SizedBox(width: 30, child: Text(overflow[index].samplePreview!, textAlign: TextAlign.center,
                                          style: TextStyle(fontSize: overflow[index].sampleFontSize, fontWeight: FontWeight.w800, color: scheme.onSurface)))
                                      else if (overflow[index].icon != null)
                                        Icon(overflow[index].icon!, size: 19),
                                      if (overflow[index].icon != null || overflow[index].previewColor != null || overflow[index].shapePreview != null || overflow[index].cardPreview != null || overflow[index].samplePreview != null)
                                        const SizedBox(width: 10),
                                      Text(isPersian ? overflow[index].labelFa : overflow[index].labelEn),
                                    ]),
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 32),
                          Expanded(
                            child: Text(
                              isPersian ? group.titleFa : group.titleEn,
                              maxLines: 2,
                              softWrap: true,
                              overflow: TextOverflow.fade,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                                letterSpacing: .08,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          // Groups keep their natural width. Unused ribbon space intentionally stays empty.
          return ScrollConfiguration(
            // Horizontal group navigation must be usable with a desktop mouse,
            // not only touch/trackpads. The visible thumb is an additional
            // discoverable drag target when the groups exceed the viewport.
            behavior: const MaterialScrollBehavior().copyWith(
              dragDevices: <ui.PointerDeviceKind>{
                ui.PointerDeviceKind.touch,
                ui.PointerDeviceKind.mouse,
                ui.PointerDeviceKind.trackpad,
                ui.PointerDeviceKind.stylus,
              },
            ),
            child: Scrollbar(
              controller: _groupScrollController,
              thumbVisibility: true,
              trackVisibility: true,
              interactive: true,
              thickness: 4,
              radius: const Radius.circular(4),
              notificationPredicate: (ScrollNotification notification) => notification.metrics.axis == Axis.horizontal,
              child: SingleChildScrollView(
                controller: _groupScrollController,
                primary: false,
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: available),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: groupWidgets),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _RibbonActionTile extends StatefulWidget {
  const _RibbonActionTile({required this.command, required this.label, required this.isPersian, required this.touchMode, required this.tileHeight, this.compactColor = false, this.compactCatalog = false, this.dense = false, super.key});
  final RibbonCommand command;
  final String label;
  final bool isPersian;
  final bool touchMode;
  final double tileHeight;
  final bool compactColor;
  final bool compactCatalog;
  final bool dense;

  @override
  State<_RibbonActionTile> createState() => _RibbonActionTileState();
}

class _RibbonActionTileState extends State<_RibbonActionTile> {
  RibbonCommand get command => widget.command;
  String get label => widget.label;
  bool get isPersian => widget.isPersian;
  bool get touchMode => widget.touchMode;
  double get tileHeight => widget.tileHeight;
  bool get compactColor => widget.compactColor;
  bool get compactCatalog => widget.compactCatalog;
  bool get dense => widget.dense;
  bool get _hasVisual => command.icon != null || command.isColorPickerButton ||
      command.previewColor != null || command.shapePreview != null ||
      command.cardPreview != null || command.samplePreview != null;

  void _invokeCommand(BuildContext context) {
    if (!command.enabled) return;
    try {
      command.onPressed();
    } catch (error, stackTrace) {
      debugPrint('AmitarSlides ribbon command failed ($label): $error\n$stackTrace');
      final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.showSnackBar(SnackBar(content: Text('AmitarSlides · $label: $error')));
    }
  }

  Widget _actionSurface(BuildContext context, Widget visual, {String? tooltip}) {
    if (command.valueText != null) return visual;
    final BorderRadius radius = BorderRadius.circular(10);
    final MouseCursor cursor = command.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic;
    return Tooltip(
      message: tooltip ?? label,
      waitDuration: const Duration(milliseconds: 220),
      child: MouseRegion(
        cursor: cursor,
        opaque: true,
        child: Semantics(
          button: true,
          enabled: command.enabled,
          label: label,
          selected: command.selected,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: ValueKey<String>('ribbon-ink-$label'),
              onTap: command.enabled ? () => _invokeCommand(context) : null,
              mouseCursor: cursor,
              borderRadius: radius,
              splashFactory: InkRipple.splashFactory,
              child: SizedBox.expand(child: Center(child: visual)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _preview(BuildContext context, ColorScheme scheme) {
    if (command.isColorPickerButton && command.previewColor != null) {
      return SizedBox(width: 26, height: 26, child: Stack(alignment: Alignment.center, children: <Widget>[
        Icon(command.icon ?? Icons.color_lens_outlined, size: 22, color: scheme.onSurfaceVariant),
        Positioned(right: 0, bottom: 0, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: command.previewColor, shape: BoxShape.circle, border: Border.all(color: scheme.surface, width: 1.2)))),
      ]));
    }
    if (command.cardPreview != null) {
      return SizedBox(width: 36, height: 24, child: CustomPaint(painter: _RibbonCardPreviewPainter(command.cardPreview!, scheme.primary, scheme.primary.withValues(alpha: .12), scheme.outlineVariant)));
    }
    if (command.shapePreview != null) {
      return SizedBox.square(
        dimension: 17,
        child: CustomPaint(painter: _RibbonShapePreviewPainter(command.shapePreview!, scheme.primary, scheme.primary.withValues(alpha: .16))),
      );
    }
    if (command.previewColor != null) {
      return Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: command.previewColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: scheme.onSurface.withValues(alpha: .18)),
          boxShadow: <BoxShadow>[BoxShadow(color: command.previewColor!.withValues(alpha: .20), blurRadius: 4)],
        ),
      );
    }
    if (command.samplePreview != null) {
      return SizedBox(
        width: 25,
        child: Text(command.samplePreview!, textAlign: TextAlign.center, style: TextStyle(
          fontFamily: command.sampleFontFamily,
          color: command.selected ? scheme.primary : scheme.onSurface,
          fontSize: command.sampleFontSize,
          fontWeight: command.sampleBold ? FontWeight.w900 : FontWeight.w600,
          fontStyle: command.sampleItalic ? FontStyle.italic : FontStyle.normal,
        )),
      );
    }
    if (command.icon == null) return const SizedBox.shrink();
    return Icon(command.icon!, size: compactColor ? 17 : (touchMode ? 24 : 22), color: command.selected ? scheme.primary : scheme.onSurfaceVariant);
  }


  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool selected = command.selected;
    if (command.isColorSwatch) {
      final Color swatch = command.previewColor ?? scheme.primary;
      return _actionSurface(context, Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          width: touchMode ? 23 : 21,
          height: touchMode ? 23 : 21,
          decoration: BoxDecoration(
            color: swatch,
            shape: BoxShape.circle,
            border: Border.all(color: selected ? scheme.primary : scheme.onSurface.withValues(alpha: .28), width: selected ? 2.2 : 1),
            boxShadow: selected ? <BoxShadow>[BoxShadow(color: scheme.primary.withValues(alpha: .28), blurRadius: 5, spreadRadius: 1)] : const <BoxShadow>[],
          ),
          child: selected ? Icon(FluentIcons.checkmark_24_regular, size: 10, color: swatch.computeLuminance() > .52 ? Colors.black87 : Colors.white) : null,
        ),
      ));
    }

    // Four colour actions always show their semantic label beneath the swatch,
    // even if the command source also marks them iconOnly for legacy layouts.
    if (compactColor) {
      final Color swatch = command.previewColor ?? scheme.primary;
      final double swatchSize = math.min(touchMode ? 24.0 : 22.0, math.max(12.0, tileHeight * .58));
      final double colorLabelSize = math.min(touchMode ? 10.6 : 10.2, math.max(8.0, (tileHeight - swatchSize - 5) * .72));
      return _actionSurface(context, AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer.withValues(alpha: .55) : scheme.surface.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant.withValues(alpha: .24)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.max, children: <Widget>[
            Container(
              width: swatchSize,
              height: swatchSize,
              decoration: BoxDecoration(color: swatch, shape: BoxShape.circle,
                border: Border.all(color: scheme.onSurface.withValues(alpha: .22), width: selected ? 2 : 1),
                boxShadow: <BoxShadow>[BoxShadow(color: swatch.withValues(alpha: .18), blurRadius: 4)]),
              child: selected ? Icon(FluentIcons.checkmark_24_regular, size: math.min(12, swatchSize * .62), color: swatch.computeLuminance() > .52 ? Colors.black87 : Colors.white) : null,
            ),
            const SizedBox(height: 3),
            Flexible(child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: colorLabelSize, height: 1.0,
                  fontWeight: selected ? FontWeight.w900 : FontWeight.w700, color: selected ? scheme.primary : scheme.onSurfaceVariant)),
            )),
          ]),
        ),
      ));
    }

    if ((compactCatalog || dense) && !_hasVisual && label.trim().isNotEmpty) {
      final double labelFontSize = math.min(9.8, math.max(8.2, tileHeight * .54));
      return _actionSurface(context, AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer.withValues(alpha: .56) : scheme.surface.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant.withValues(alpha: .34)),
        ),
        child: Center(child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1, softWrap: false, textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: labelFontSize,
              height: 1, fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
              color: selected ? scheme.primary : scheme.onSurfaceVariant)),
        )),
      ));
    }

    if (compactCatalog || dense) {
      // Catalog tiles preserve a readable symbol/preview and label within the
      // three-row palette. FittedBox only scales unusually long labels down.
      final double previewHeight = _hasVisual
          ? math.min(compactCatalog ? 19.0 : 19.0, math.max(12.0, tileHeight * .52))
          : 0;
      final double labelFontSize = math.min(compactCatalog ? 9.8 : 10.2, math.max(8.2, (tileHeight - previewHeight - 4) * .78));
      final Widget preview = _hasVisual
          ? SizedBox(
              height: previewHeight,
              child: FittedBox(fit: BoxFit.contain, child: _preview(context, scheme)),
            )
          : const SizedBox.shrink();
      return _actionSurface(context, AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer.withValues(alpha: .56) : scheme.surface.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant.withValues(alpha: .34)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.max,
          children: <Widget>[
            preview,
            const SizedBox(height: 2),
            if (label.trim().isNotEmpty && (compactCatalog || !command.iconOnly || !_hasVisual))
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.center,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: labelFontSize,
                      height: 1,
                      fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                      color: selected ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ));
    }

    final bool showVisual = _hasVisual;
    final bool showLabel = label.trim().isNotEmpty && (!command.iconOnly || !showVisual);
    if (showVisual && !showLabel && command.valueText == null) {
      return _actionSurface(context, AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer.withValues(alpha: .56) : scheme.surface.withValues(alpha: .22),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant.withValues(alpha: .38)),
        ),
        child: Center(child: Opacity(opacity: command.enabled ? 1 : .35, child: _preview(context, scheme))),
      ));
    }

    final Widget labelWidget = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        fontSize: touchMode ? 13 : 12.2,
        color: selected ? scheme.primary : scheme.onSurface,
        fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
      ));
    final Widget contents;
    if (command.valueText != null) {
      contents = Row(children: <Widget>[
        if (showVisual) _preview(context, scheme),
        if (showVisual && showLabel) const SizedBox(width: 5),
        if (showLabel) Expanded(child: labelWidget),
        if (!showLabel) const Spacer(),
        const SizedBox(width: 4),
        SizedBox(width: 42, child: TextFormField(
          key: ValueKey<String>('ribbon-value-$label-${command.valueText}'),
          initialValue: command.valueText,
          enabled: command.enabled,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w900, fontSize: 11),
          decoration: InputDecoration(isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
            filled: true, fillColor: scheme.surfaceContainerHighest.withValues(alpha: .72),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: scheme.outlineVariant))),
          onFieldSubmitted: command.onValueSubmitted,
        )),
        const SizedBox(width: 1),
        IconButton(
          tooltip: isPersian ? 'ویرایش مقدار' : 'Edit value',
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 24, height: 28),
          onPressed: command.enabled ? () => _invokeCommand(context) : null,
          icon: const Icon(Icons.edit_rounded, size: 13),
        ),
      ]);
    } else if (showVisual && showLabel) {
      contents = Row(children: <Widget>[
        _preview(context, scheme),
        const SizedBox(width: 5),
        Expanded(child: labelWidget),
      ]);
    } else if (showVisual) {
      contents = Center(child: _preview(context, scheme));
    } else if (showLabel) {
      contents = Center(child: labelWidget);
    } else {
      contents = const SizedBox.shrink();
    }
    // Build only the content actually provided by each command: symbol-only,
    // text-only, symbol plus text, or an optional numeric value editor.
    final Widget normal = AnimatedContainer(
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        gradient: selected ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: <Color>[scheme.primaryContainer.withValues(alpha: .94), scheme.primary.withValues(alpha: .08)]) : null,
        color: selected ? null : scheme.surface.withValues(alpha: .42),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: selected ? scheme.primary.withValues(alpha: .55) : scheme.outlineVariant.withValues(alpha: .30), width: selected ? 1.1 : .7),
      ),
      child: command.valueText != null
          ? Opacity(opacity: command.enabled ? 1 : .42, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: contents))
          : Opacity(opacity: command.enabled ? 1 : .38, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: contents)),
    );
    return _actionSurface(context, normal);
  }

}

Future<void> _showRibbonNumericEditor(
  BuildContext context, {
  required String title,
  required String initialValue,
  required bool isPersian,
  required ValueChanged<String> onSubmitted,
}) async {
  final TextEditingController input = TextEditingController(text: initialValue == '—' ? '' : initialValue);
  try {
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          key: const ValueKey<String>('ribbon-numeric-editor-input'),
          controller: input,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: false),
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            labelText: isPersian ? 'مقدار' : 'Value',
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (String value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(isPersian ? 'لغو' : 'Cancel'),
          ),
          FilledButton(
            key: const ValueKey<String>('ribbon-numeric-editor-apply'),
            onPressed: () => Navigator.of(dialogContext).pop(input.text),
            child: Text(isPersian ? 'اعمال' : 'Apply'),
          ),
        ],
      ),
    );
    if (result != null) onSubmitted(result);
  } finally {
    input.dispose();
  }
}

class _RibbonShapePreviewPainter extends CustomPainter {
  const _RibbonShapePreviewPainter(this.shape, this.strokeColor, this.fillColor);
  final String shape;
  final Color strokeColor;
  final Color fillColor;

  Path _makePath(Rect r) => _buildShapePath(r, shape, math.min(r.width, r.height) * .12);


  @override
  void paint(Canvas canvas, Size size) {
    final Path path = _makePath(Offset.zero & size);
    final bool lineOnly = _amitarOpenShapeIds.contains(shape);
    if (!lineOnly) canvas.drawPath(path, Paint()..color = fillColor..style = PaintingStyle.fill);
    canvas.drawPath(path, Paint()..color = strokeColor..style = PaintingStyle.stroke..strokeWidth = 1.7..strokeJoin = StrokeJoin.round..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _RibbonShapePreviewPainter oldDelegate) => oldDelegate.shape != shape || oldDelegate.strokeColor != strokeColor || oldDelegate.fillColor != fillColor;
}


class _RibbonCardPreviewPainter extends CustomPainter {
  const _RibbonCardPreviewPainter(this.styleId, this.accent, this.surface, this.border);
  final String styleId;
  final Color accent;
  final Color surface;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = (Offset.zero & size).deflate(.8);
    final double fold = math.min(rect.shortestSide * .28, 6.0);
    final Paint surfacePaint = Paint()..color = surface;
    final Paint borderPaint = Paint()..color = border..style = PaintingStyle.stroke..strokeWidth = .8;
    final Paint accentPaint = Paint()..color = accent;
    final Paint softPaint = Paint()..color = accent.withValues(alpha: .16);
    final Paint linePaint = Paint()..color = border.withValues(alpha: .9)..strokeWidth = 1.1..strokeCap = StrokeCap.round;
    Path cardPath;
    switch (styleId) {
      case 'plainCard': cardPath = Path()..addRect(rect); break;
      case 'roundedCard': cardPath = Path()..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(5))); break;
      case 'letterCard':
      case 'foldedCard':
      case 'noteCard':
        cardPath = Path()..moveTo(rect.left, rect.top)..lineTo(rect.right - fold, rect.top)
          ..lineTo(rect.right, rect.top + fold)..lineTo(rect.right, rect.bottom)..lineTo(rect.left, rect.bottom)..close();
        break;
      case 'ticketCard':
        cardPath = Path()..moveTo(rect.left + 3, rect.top)..lineTo(rect.right - 3, rect.top)
          ..lineTo(rect.right - 3, rect.center.dy - 3)..quadraticBezierTo(rect.right - 6, rect.center.dy, rect.right - 3, rect.center.dy + 3)
          ..lineTo(rect.right - 3, rect.bottom)..lineTo(rect.left + 3, rect.bottom)
          ..lineTo(rect.left + 3, rect.center.dy + 3)..quadraticBezierTo(rect.left + 6, rect.center.dy, rect.left + 3, rect.center.dy - 3)..close();
        break;
      default: cardPath = Path()..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4))); break;
    }
    canvas.drawPath(cardPath, surfacePaint);
    canvas.drawPath(cardPath, borderPaint);

    switch (styleId) {
      case 'letterCard':
      case 'foldedCard':
      case 'noteCard': {
        final Path corner = Path()..moveTo(rect.right - fold, rect.top)..lineTo(rect.right, rect.top + fold)..lineTo(rect.right - fold, rect.top + fold)..close();
        canvas.drawPath(corner, softPaint);
        canvas.drawPath(corner, borderPaint);
        break;
      }
      case 'scrollCard':
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + 3, rect.top + 1, rect.width - 6, 3.2), const Radius.circular(2)), softPaint);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + 3, rect.bottom - 4.2, rect.width - 6, 3.2), const Radius.circular(2)), softPaint);
        break;
      case 'titleCard':
      case 'headerBand':
        canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height * .30), softPaint);
        canvas.drawLine(Offset(rect.left + 2, rect.top + rect.height * .32), Offset(rect.right - 2, rect.top + rect.height * .32), accentPaint..strokeWidth = 1.2);
        break;
      case 'sidebarCard':
      case 'timelineRailCard':
      case 'labelRail':
        canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width * .24, rect.height), softPaint);
        canvas.drawLine(Offset(rect.left + rect.width * .27, rect.top + 2), Offset(rect.left + rect.width * .27, rect.bottom - 2), accentPaint);
        if (styleId == 'timelineRailCard') {
          for (int i = 0; i < 3; i++) {
            canvas.drawCircle(Offset(rect.left + rect.width * .12, rect.top + rect.height * (.25 + i * .25)), 1.5, accentPaint);
          }
        }
        break;
      case 'twoColumnCard':
      case 'newspaperCard':
      case 'statsGridCard':
      case 'compareCard':
        canvas.drawLine(Offset(rect.center.dx, rect.top + 2), Offset(rect.center.dx, rect.bottom - 2), linePaint);
        if (styleId == 'statsGridCard') canvas.drawLine(Offset(rect.left + 2, rect.center.dy), Offset(rect.right - 2, rect.center.dy), linePaint);
        break;
      case 'twoRowCard':
        canvas.drawLine(Offset(rect.left + 2, rect.top + rect.height * .38), Offset(rect.right - 2, rect.top + rect.height * .38), accentPaint);
        break;
      case 'tabbedCard':
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + 2, rect.top, rect.width * .38, rect.height * .22), const Radius.circular(2)), accentPaint);
        break;
      case 'frameCard':
      case 'doubleOutline':
        canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(3), const Radius.circular(2)), borderPaint);
        break;
      case 'quoteLargeCard':
        canvas.drawCircle(Offset(rect.left + 5, rect.top + 5), 3.4, softPaint);
        break;
      case 'mediaCard':
        canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height * .42), softPaint);
        break;
      case 'checklistCard':
        for (int i = 0; i < 3; i++) {
          final double y = rect.top + rect.height * (.30 + i * .22);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + 3, y - 1.3, 2.8, 2.8), const Radius.circular(.6)), accentPaint);
          canvas.drawLine(Offset(rect.left + 8, y), Offset(rect.right - 3, y), linePaint);
        }
        break;
      case 'bannerCard':
        canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height * .16), accentPaint);
        canvas.drawRect(Rect.fromLTWH(rect.left, rect.bottom - rect.height * .12, rect.width, rect.height * .12), softPaint);
        break;
      default: {
        final int code = styleId.codeUnits.fold<int>(0, (int value, int unit) => value + unit);
        final int variant = code % 6;
        switch (variant) {
          case 0:
            canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + 3, rect.top + 3, rect.width * .42, 2.4), const Radius.circular(1)), accentPaint);
            break;
          case 1:
            canvas.drawRect(Rect.fromLTWH(rect.left + 2.5, rect.top + 2.5, 2.2, rect.height - 5), accentPaint);
            break;
          case 2:
            canvas.drawCircle(Offset(rect.right - 6, rect.top + 6), 3, accentPaint);
            break;
          case 3:
            canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + 3, rect.top + 3, rect.width - 6, 4), const Radius.circular(1.5)), softPaint);
            break;
          case 4:
            canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(3), const Radius.circular(2)), Paint()..color = accent..style = PaintingStyle.stroke..strokeWidth = 1);
            break;
          case 5:
            canvas.drawLine(Offset(rect.left + 3, rect.top + 6), Offset(rect.right - 3, rect.top + 6), accentPaint);
            break;
        }
        break;
      }
    }
    final double lineY = rect.top + rect.height * .64;
    if (!const <String>{'checklistCard', 'twoColumnCard', 'newspaperCard', 'statsGridCard', 'compareCard', 'twoRowCard'}.contains(styleId)) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + 3, lineY, rect.width * .62, 1.35), const Radius.circular(1)), linePaint);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + 3, lineY + 3.2, rect.width * .38, 1.1), const Radius.circular(1)), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RibbonCardPreviewPainter oldDelegate) => oldDelegate.styleId != styleId || oldDelegate.accent != accent || oldDelegate.surface != surface || oldDelegate.border != border;
}
