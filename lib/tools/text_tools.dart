part of '../amitar_slides.dart';

const List<String> _amitarFontFamilies = <String>[
  'AmitarSans',
  'AmitarArabic',
  'AmitarNaskh',
  'AmitarSerif',
  'AmitarMono',
];

Widget buildTextTools(BuildContext context, AppController c) {
  final bool fa = c.localeCode == 'fa';
  final SlideElement? selected = c.selectedElement;
  final bool enabled = c.canEditSelectedTypes(<String>{'text', 'card', 'table', 'icon'});
  final String currentFont = _safeFontFamily(selected?.fontFamily ?? 'AmitarSans');
  return RibbonPanel(
    isPersian: fa,
    touchMode: c.touchMode,
    groups: <RibbonGroupData>[
      RibbonGroupData(titleFa: 'قلم و اندازه', titleEn: 'Font and size', commands: <RibbonCommand>[
        RibbonCommand(
          icon: FluentIcons.text_font_24_regular,
          samplePreview: 'Aa',
          sampleFontFamily: currentFont,
          labelFa: 'نوع قلم', labelEn: 'Font family', enabled: enabled,
          onPressed: () => _showFontFamilyPicker(context, c),
        ),
        RibbonCommand(
          icon: FluentIcons.text_t_24_regular,
          labelFa: 'اندازه', labelEn: 'Size', enabled: enabled,
          valueText: selected?.fontSize.toStringAsFixed(0) ?? '—',
          onValueSubmitted: (String raw) {
            final double? value = double.tryParse(raw.trim().replaceAll(',', '.'));
            if (value != null && value.isFinite && enabled) {
              c.updateSelected((SlideElement e) => e.copyWith(fontSize: value.clamp(6, 250).toDouble()));
            }
          },
          onPressed: () => unawaited(_showRibbonNumericEditor(
            context, title: fa ? 'اندازهٔ قلم' : 'Font size',
            initialValue: selected?.fontSize.toStringAsFixed(0) ?? '34', isPersian: fa,
            onSubmitted: (String raw) {
              final double? value = double.tryParse(raw.trim().replaceAll(',', '.'));
              if (value != null && value.isFinite && enabled) {
                c.updateSelected((SlideElement e) => e.copyWith(fontSize: value.clamp(6, 250).toDouble()));
              }
            },
          )),
        ),
        RibbonCommand(icon: FluentIcons.text_bold_24_regular, samplePreview: 'B', sampleBold: true, labelFa: 'پررنگ', labelEn: 'Bold', selected: selected?.bold == true, enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(bold: !e.bold))),
        RibbonCommand(icon: FluentIcons.text_italic_24_regular, samplePreview: 'I', sampleItalic: true, labelFa: 'ایتالیک', labelEn: 'Italic', selected: selected?.italic == true, enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(italic: !e.italic))),
        RibbonCommand(icon: FluentIcons.text_underline_24_regular, samplePreview: 'U', labelFa: 'زیرخط', labelEn: 'Underline', selected: selected?.underline == true, enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(underline: !e.underline))),
        RibbonCommand(icon: FluentIcons.add_24_regular, labelFa: 'بزرگ‌تر', labelEn: 'Larger', enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(fontSize: (e.fontSize + 2).clamp(6, 250).toDouble()))),
        RibbonCommand(icon: FluentIcons.subtract_24_regular, labelFa: 'کوچک‌تر', labelEn: 'Smaller', enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(fontSize: (e.fontSize - 2).clamp(6, 250).toDouble()))),
      ]),
      _elementColorPaletteGroup(context, c),
      RibbonGroupData(titleFa: 'تراز و جهت', titleEn: 'Alignment and direction', commands: <RibbonCommand>[
        RibbonCommand(icon: FluentIcons.text_align_left_24_regular, labelFa: 'چپ', labelEn: 'Left', selected: selected?.alignment == 'left', enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(alignment: 'left'))),
        RibbonCommand(icon: FluentIcons.text_align_center_24_regular, labelFa: 'وسط', labelEn: 'Center', selected: selected?.alignment == 'center', enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(alignment: 'center'))),
        RibbonCommand(icon: FluentIcons.text_align_right_24_regular, labelFa: 'راست', labelEn: 'Right', selected: selected?.alignment == 'right', enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(alignment: 'right'))),
        RibbonCommand(icon: FluentIcons.text_align_justify_24_regular, labelFa: 'دوطرفه', labelEn: 'Justify', selected: selected?.alignment == 'justify', enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(alignment: 'justify'))),
        RibbonCommand(icon: FluentIcons.text_direction_horizontal_ltr_24_regular, labelFa: 'چپ‌به‌راست', labelEn: 'Left to right', selected: selected?.direction == 'ltr', enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(direction: 'ltr'))),
        RibbonCommand(icon: FluentIcons.text_direction_horizontal_rtl_24_regular, labelFa: 'راست‌به‌چپ', labelEn: 'Right to left', selected: selected?.direction == 'rtl', enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(direction: 'rtl'))),
        RibbonCommand(icon: FluentIcons.text_paragraph_direction_24_regular, labelFa: 'خودکار', labelEn: 'Auto direction', selected: selected?.direction == 'auto', enabled: enabled, onPressed: () => c.updateSelected((e) => e.copyWith(direction: 'auto'))),
      ]),
    ],
  );
}

const List<String> _amitarQuickColors = <String>[
  '#172033',
  '#FFFFFF',
  '#2869CE',
  '#8265E8',
  '#E97863',
  '#4D9870',
  '#D85D91',
  '#1499B7',
  '#E5A000',
  '#101A31',
  '#A64C58',
  '#7C8798',
  '#C7D2E2',
  '#000000',
  '#795548',
  '#00A6A6',
  '#2E7D32',
  '#66BB6A',
  '#C62828',
  '#EF6C00',
  '#6A1B9A',
  '#283593',
  '#00838F',
  '#5D4037',
  '#455A64',
  '#F5C542',
  '#F48FB1',
  '#80CBC4',
  '#90CAF9',
  '#B0BEC5',
];


RibbonGroupData _elementColorPaletteGroup(BuildContext context, AppController controller) {
  final SlideElement? selected = controller.selectedElement;
  final bool canStyle = selected == null || !selected.locked;
  return RibbonGroupData(
    titleFa: 'رنگ‌های عنصر',
    titleEn: 'Element colors',
    colorControlGroup: true,
    commands: <RibbonCommand>[
      ..._quickPaletteCommands(
        context: context,
        enabled: canStyle,
        initialColor: selected?.textColor ?? controller.defaultElementTextColor,
        selected: (String color) => (selected?.textColor ?? controller.defaultElementTextColor).toUpperCase() == color.toUpperCase(),
        onSelected: (String color) {
          final SlideElement? current = controller.selectedElement;
          if (current != null) {
            if (!current.locked) controller.updateSelected((SlideElement e) => e.copyWith(textColor: color));
          } else {
            controller.setDefaultElementColor('text', color);
          }
        },
        labelFa: 'متن', labelEn: 'Text',
      ),
      ..._quickPaletteCommands(
        context: context,
        enabled: canStyle,
        initialColor: selected?.fill ?? controller.defaultElementFillColor,
        selected: (String color) => (selected?.fill ?? controller.defaultElementFillColor).toUpperCase() == color.toUpperCase(),
        onSelected: (String color) {
          final SlideElement? current = controller.selectedElement;
          if (current != null) {
            if (!current.locked) controller.updateSelected((SlideElement e) => e.copyWith(fill: color));
          } else {
            controller.setDefaultElementColor('fill', color);
          }
        },
        labelFa: 'داخل', labelEn: 'Fill',
      ),
      ..._quickPaletteCommands(
        context: context,
        enabled: canStyle,
        initialColor: selected?.borderColor ?? controller.defaultElementBorderColor,
        selected: (String color) => (selected?.borderColor ?? controller.defaultElementBorderColor).toUpperCase() == color.toUpperCase(),
        onSelected: (String color) {
          final SlideElement? current = controller.selectedElement;
          if (current != null) {
            if (!current.locked) controller.updateSelected((SlideElement e) => e.copyWith(borderColor: color));
          } else {
            controller.setDefaultElementColor('border', color);
          }
        },
        labelFa: 'حاشیه', labelEn: 'Outline',
      ),
      ..._quickPaletteCommands(
        context: context,
        enabled: true,
        initialColor: controller.currentSlide.background,
        selected: (String color) => controller.currentSlide.background.toUpperCase() == color.toUpperCase(),
        onSelected: controller.setCurrentBackground,
        labelFa: 'پس‌زمینه', labelEn: 'Background',
      ),
    ],
  );
}

List<RibbonCommand> _quickPaletteCommands({
  required BuildContext context,
  required bool enabled,
  required String initialColor,
  required bool Function(String color) selected,
  required ValueChanged<String> onSelected,
  String labelFa = 'انتخاب رنگ…',
  String labelEn = 'Choose color…',
}) {
  final String initial = _amitarQuickColors.firstWhere(selected, orElse: () => initialColor.trim().isEmpty ? _amitarQuickColors[2] : initialColor.trim());
  return <RibbonCommand>[
    RibbonCommand(
      icon: FluentIcons.color_24_regular,
      previewColor: _ribbonColorOrNull(initial),
      isColorPickerButton: true,
      iconOnly: false,
      labelFa: labelFa,
      labelEn: labelEn,
      enabled: enabled,
      onPressed: () => unawaited(_showQuickPaletteDialog(context, initial, onSelected)),
    ),
  ];
}

Future<void> _showQuickPaletteDialog(BuildContext context, String initial, ValueChanged<String> onSelected) async {
  final String? color = await showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) => _AmitarColorPickerDialog(
      initialValue: initial,
      isPersian: Localizations.localeOf(dialogContext).languageCode == 'fa',
    ),
  );
  if (color != null) onSelected(color);
}

Color? _ribbonColorOrNull(String value) {
  try {
    final String hex = value.replaceFirst('#', '');
    if (hex.length == 6) return Color(int.parse('FF$hex', radix: 16));
    if (hex.length == 8) return Color(int.parse(hex, radix: 16));
  } catch (_) {}
  return null;
}

String _ribbonColorToHex(Color color) {
  final int argb = color.toARGB32();
  final String value = argb.toRadixString(16).padLeft(8, '0').toUpperCase();
  return value.startsWith('FF') ? '#${value.substring(2)}' : '#$value';
}

Future<void> _showElementColorPicker(BuildContext context, AppController controller, {required String target}) async {
  final SlideElement? element = controller.selectedElement;
  if (element == null || !controller.hasEditableSelection) return;
  final String initial = switch (target) {
    'fill' => element.fill,
    'borderColor' => element.borderColor,
    _ => element.textColor,
  };
  final String? selected = await showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) => AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) => _AmitarColorPickerDialog(initialValue: initial, isPersian: controller.localeCode == 'fa'),
    ),
  );
  if (selected == null || !controller.hasEditableSelection || controller.selectedElement?.id != element.id) return;
  controller.updateSelected((SlideElement current) => switch (target) {
    'fill' => current.copyWith(fill: selected),
    'borderColor' => current.copyWith(borderColor: selected),
    _ => current.copyWith(textColor: selected),
  });
}

Future<void> _showFontFamilyPicker(BuildContext context, AppController controller) async {
  final SlideElement? element = controller.selectedElement;
  if (element == null || !controller.hasEditableSelection) return;
  final String? family = await showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) => AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) => _AmitarFontPickerDialog(
        initialFamily: element.fontFamily,
        isPersian: controller.localeCode == 'fa',
      ),
    ),
  );
  if (family == null || !controller.hasEditableSelection || controller.selectedElement?.id != element.id) return;
  controller.updateSelected((SlideElement current) => current.copyWith(fontFamily: _safeFontFamily(family)));
}

class _AmitarFontPickerDialog extends StatefulWidget {
  const _AmitarFontPickerDialog({required this.initialFamily, required this.isPersian});
  final String initialFamily;
  final bool isPersian;
  @override
  State<_AmitarFontPickerDialog> createState() => _AmitarFontPickerDialogState();
}

class _AmitarFontPickerDialogState extends State<_AmitarFontPickerDialog> {
  String _query = '';
  @override
  void dispose() { super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final bool fa = widget.isPersian;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<String> filtered = _amitarFontFamilies.where((String family) => family.toLowerCase().contains(_query.toLowerCase())).toList();
    return Dialog(
      child: SizedBox(
        width: math.min(540.0, MediaQuery.sizeOf(context).width * .94),
        height: math.min(650.0, MediaQuery.sizeOf(context).height * .88),
        child: Column(children: <Widget>[
          Padding(padding: const EdgeInsets.all(18), child: Row(children: <Widget>[
            Icon(FluentIcons.text_font_24_regular, color: scheme.primary),
            const SizedBox(width: 10),
            Expanded(child: Text(fa ? 'انتخاب خانوادهٔ قلم' : 'Choose font family', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(FluentIcons.dismiss_24_regular)),
          ])),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextField(
            decoration: InputDecoration(prefixIcon: const Icon(FluentIcons.search_24_regular), hintText: fa ? 'جست‌وجوی فونت…' : 'Search fonts…', isDense: true),
            onChanged: (String value) => setState(() => _query = value.trim()),
          )),
          Padding(padding: const EdgeInsets.fromLTRB(16, 5, 16, 2), child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(fa ? 'همهٔ خانواده‌های این فهرست همراه برنامه و بسته‌های قالب ارائه می‌شوند.' : 'Every family in this list is bundled with the app and portable template packages.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          )),
          Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 6), child: Container(
            width: double.infinity, padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
            child: Text(fa ? 'نمونهٔ متن فارسی و English 123' : 'The quick brown fox · English · 123', textAlign: TextAlign.center, style: TextStyle(fontFamily: widget.initialFamily, fontSize: 22, fontWeight: FontWeight.w700)),
          )),
          Expanded(child: ListView.builder(
            itemCount: filtered.length,
            itemBuilder: (BuildContext context, int index) {
              final String family = filtered[index];
              final bool selected = family.toLowerCase() == widget.initialFamily.toLowerCase();
              return ListTile(
                dense: true,
                selected: selected,
                leading: selected ? Icon(FluentIcons.checkmark_circle_24_filled, color: scheme.primary) : const Icon(FluentIcons.text_font_24_regular),
                title: Text(switch (family) { 'AmitarSans' => 'Amitar Sans · Noto Sans', 'AmitarArabic' => 'Amitar Arabic · Noto Sans Arabic', 'AmitarNaskh' => 'Amitar Naskh · Noto Naskh Arabic', 'AmitarSerif' => 'Amitar Serif · Noto Serif', _ => 'Amitar Mono · Noto Sans Mono' }, style: TextStyle(fontFamily: family, fontWeight: FontWeight.w700)),
                subtitle: Text(fa ? 'نمونهٔ فارسی • English' : 'Persian sample • English', style: TextStyle(fontFamily: family, fontSize: 13)),
                onTap: () => Navigator.pop(context, family),
              );
            },
          )),
          Padding(padding: const EdgeInsets.all(14), child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: scheme.surfaceContainerHighest.withValues(alpha: .55), borderRadius: BorderRadius.circular(12)),
            child: Text(
              fa ? 'برای حفظ ظاهر یکسان در Android، Windows و Web، فقط قلم‌های همراه AmitarSlides استفاده می‌شوند.' : 'Only fonts bundled with AmitarSlides are used so typography stays consistent on Android, Windows, and Web.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          )),
        ]),
      ),
    );
  }
}

class _AmitarColorPickerDialog extends StatefulWidget {
  const _AmitarColorPickerDialog({required this.initialValue, required this.isPersian});
  final String initialValue;
  final bool isPersian;

  @override
  State<_AmitarColorPickerDialog> createState() => _AmitarColorPickerDialogState();
}

class _AmitarColorPickerDialogState extends State<_AmitarColorPickerDialog> {
  late Color _color;
  late final TextEditingController _hex;
  bool _hexValid = true;

  @override
  void initState() {
    super.initState();
    _color = _ribbonColorOrNull(widget.initialValue) ?? const Color(0xFF2869CE);
    _hex = TextEditingController(text: _ribbonColorToHex(_color).replaceFirst('#', ''));
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _update(Color color) {
    setState(() {
      _color = color;
      _hexValid = true;
      _hex.text = _ribbonColorToHex(color).replaceFirst('#', '');
    });
  }

  void _setHex(String raw) {
    String value = raw.trim().replaceAll('#', '');
    if (value.length == 6) value = 'FF$value';
    final bool valid = value.length == 8 && RegExp(r'^[0-9A-Fa-f]{8}$').hasMatch(value);
    setState(() {
      _hexValid = valid;
      if (valid) _color = Color(int.parse(value, radix: 16));
    });
  }

  Future<void> _openMoreColors() async {
    final String? selected = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => _AmitarExpandedColorPaletteDialog(
        isPersian: widget.isPersian,
        selectedColor: _ribbonColorToHex(_color),
      ),
    );
    if (!mounted || selected == null) return;
    final Color? parsed = _ribbonColorOrNull(selected);
    if (parsed != null) _update(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final bool fa = widget.isPersian;
    final HSLColor hsl = HSLColor.fromColor(_color);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Size viewport = MediaQuery.sizeOf(context);
    final BorderRadius radius = BorderRadius.circular(24);

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(18),
      child: AcrylicBackdrop(
        blur: 30,
        child: ClipRRect(
          borderRadius: radius,
          child: Container(
            width: math.min(460.0, viewport.width * .92),
            height: math.min(660.0, viewport.height * .88),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: <Color>[
                  scheme.surface.withValues(alpha: .91),
                  scheme.surfaceContainerHigh.withValues(alpha: .84),
                  scheme.primary.withValues(alpha: .065),
                ],
              ),
              border: Border.all(color: scheme.outlineVariant.withValues(alpha: .72)),
              borderRadius: radius,
              boxShadow: <BoxShadow>[
                BoxShadow(color: scheme.shadow.withValues(alpha: .22), blurRadius: 34, offset: const Offset(0, 16)),
                BoxShadow(color: scheme.primary.withValues(alpha: .08), blurRadius: 24, spreadRadius: -4),
              ],
            ),
            child: Column(children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 12, 12),
                child: Row(children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer.withValues(alpha: .56),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: scheme.primary.withValues(alpha: .22)),
                    ),
                    child: Icon(FluentIcons.color_24_regular, color: scheme.primary),
                  ),
                  const SizedBox(width: 11),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                    Text(fa ? 'انتخاب رنگ' : 'Color picker', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                    Text(fa ? 'رنگ، شفافیت و کد دقیق' : 'Color, opacity and exact value', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ])),
                  IconButton(tooltip: fa ? 'بستن' : 'Close', onPressed: () => Navigator.of(context).pop(), icon: const Icon(FluentIcons.dismiss_24_regular)),
                ]),
              ),
              Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: .55)),
              Expanded(child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  Container(
                    height: 64,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: _color,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: scheme.outlineVariant),
                      boxShadow: <BoxShadow>[BoxShadow(color: _color.withValues(alpha: .22), blurRadius: 18, offset: const Offset(0, 6))],
                    ),
                    alignment: Alignment.center,
                    child: Text(_ribbonColorToHex(_color), style: TextStyle(color: _color.computeLuminance() > .5 ? Colors.black87 : Colors.white, fontWeight: FontWeight.w900, shadows: const <Shadow>[Shadow(color: Colors.black26, blurRadius: 4)])),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _hex,
                    onChanged: _setHex,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'HEX / AARRGGBB',
                      prefixText: '#',
                      isDense: true,
                      filled: true,
                      fillColor: scheme.surface.withValues(alpha: .42),
                      errorText: _hexValid ? null : (fa ? 'کد رنگ باید ۶ یا ۸ رقم شانزدهی باشد.' : 'Enter a 6- or 8-digit hexadecimal color.'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ColorSliderRow(label: fa ? 'فام رنگ' : 'Hue', value: hsl.hue, min: 0, max: 360, color: _color, onChanged: (double value) => _update(hsl.withHue(value).toColor())),
                  _ColorSliderRow(label: fa ? 'اشباع' : 'Saturation', value: hsl.saturation, min: 0, max: 1, color: _color, onChanged: (double value) => _update(hsl.withSaturation(value).toColor())),
                  _ColorSliderRow(label: fa ? 'روشنایی' : 'Lightness', value: hsl.lightness, min: 0, max: 1, color: _color, onChanged: (double value) => _update(hsl.withLightness(value).toColor())),
                  _ColorSliderRow(label: fa ? 'شفافیت' : 'Opacity', value: _color.a, min: 0, max: 1, color: _color, onChanged: (double value) => _update(_color.withValues(alpha: value))),
                  const SizedBox(height: 12),
                  Row(children: <Widget>[
                    Expanded(child: Text(fa ? 'رنگ‌های سریع' : 'Quick colors', style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800))),
                    TextButton.icon(onPressed: () => unawaited(_openMoreColors()), icon: const Icon(FluentIcons.more_horizontal_24_regular, size: 17), label: Text(fa ? 'بیشتر' : 'More')),
                  ]),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 9,
                    runSpacing: 9,
                    children: _amitarQuickColors.take(12).map((String value) {
                      final Color color = _ribbonColorOrNull(value) ?? Colors.transparent;
                      final bool current = _color.toARGB32() == color.toARGB32();
                      return Tooltip(message: value, child: InkWell(
                        onTap: () => _update(color),
                        borderRadius: BorderRadius.circular(9),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          width: 31,
                          height: 31,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: current ? scheme.primary : scheme.outlineVariant, width: current ? 2.4 : 1),
                            boxShadow: current ? <BoxShadow>[BoxShadow(color: scheme.primary.withValues(alpha: .22), blurRadius: 8)] : const <BoxShadow>[],
                          ),
                          child: current ? Icon(FluentIcons.checkmark_24_regular, size: 16, color: color.computeLuminance() > .52 ? Colors.black87 : Colors.white) : null,
                        ),
                      ));
                    }).toList(growable: false),
                  ),
                ]),
              )),
              Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: .55)),
              Padding(padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 14), child: Row(children: <Widget>[
                TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(fa ? 'لغو' : 'Cancel')),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _hexValid ? () => Navigator.of(context).pop(_ribbonColorToHex(_color)) : null,
                  icon: const Icon(FluentIcons.checkmark_24_regular, size: 17),
                  label: Text(fa ? 'اعمال رنگ' : 'Apply color'),
                ),
              ])),
            ]),
          ),
        ),
      ),
    );
  }
}

class _AmitarExpandedColorPaletteDialog extends StatelessWidget {
  const _AmitarExpandedColorPaletteDialog({required this.isPersian, required this.selectedColor});
  final bool isPersian;
  final String selectedColor;

  @override
  Widget build(BuildContext context) {
    final bool fa = isPersian;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final BorderRadius radius = BorderRadius.circular(24);
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(18),
      child: AcrylicBackdrop(
        blur: 30,
        child: ClipRRect(
          borderRadius: radius,
          child: Container(
            width: math.min(500.0, MediaQuery.sizeOf(context).width * .92),
            height: math.min(520.0, MediaQuery.sizeOf(context).height * .84),
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: <Color>[
                scheme.surface.withValues(alpha: .93),
                scheme.surfaceContainerHigh.withValues(alpha: .85),
                scheme.tertiary.withValues(alpha: .055),
              ]),
              borderRadius: radius,
              border: Border.all(color: scheme.outlineVariant.withValues(alpha: .72)),
              boxShadow: <BoxShadow>[BoxShadow(color: scheme.shadow.withValues(alpha: .22), blurRadius: 34, offset: const Offset(0, 16))],
            ),
            child: Column(children: <Widget>[
              Padding(padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 12, 12), child: Row(children: <Widget>[
                Icon(FluentIcons.color_24_regular, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                  Text(fa ? 'همهٔ رنگ‌ها' : 'All colors', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                  Text(fa ? 'تمام رنگ‌های آمادهٔ AmitarSlides' : 'Complete AmitarSlides quick palette', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                ])),
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(FluentIcons.dismiss_24_regular)),
              ])),
              Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: .55)),
              Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Text(fa ? 'اصلی و برند' : 'Brand colors', style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 9),
                _buildColorGrid(context, _amitarQuickColors.take(10).toList(growable: false), selectedColor),
                const SizedBox(height: 18),
                Text(fa ? 'خاکی و خنثی' : 'Earth and neutral', style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 9),
                _buildColorGrid(context, _amitarQuickColors.skip(10).take(10).toList(growable: false), selectedColor),
                const SizedBox(height: 18),
                Text(fa ? 'روشن و ملایم' : 'Soft and pastel', style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 9),
                _buildColorGrid(context, _amitarQuickColors.skip(20).toList(growable: false), selectedColor),
              ]))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _buildColorGrid(BuildContext context, List<String> colors, String selectedColor) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int selected = (_ribbonColorOrNull(selectedColor) ?? Colors.transparent).toARGB32();
    return LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
      final int columns = constraints.maxWidth >= 390 ? 6 : (constraints.maxWidth >= 270 ? 5 : 4);
      final double side = ((constraints.maxWidth - (columns - 1) * 10) / columns).clamp(30.0, 48.0).toDouble();
      return Wrap(spacing: 10, runSpacing: 10, children: colors.map((String value) {
        final Color color = _ribbonColorOrNull(value) ?? Colors.transparent;
        final bool current = color.toARGB32() == selected;
        return Tooltip(message: value, child: InkWell(
          onTap: () => Navigator.of(context).pop(value),
          borderRadius: BorderRadius.circular(11),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: side,
            height: side,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: current ? scheme.primary : scheme.outlineVariant, width: current ? 2.5 : 1),
              boxShadow: current ? <BoxShadow>[BoxShadow(color: scheme.primary.withValues(alpha: .24), blurRadius: 9)] : const <BoxShadow>[],
            ),
            child: current ? Icon(FluentIcons.checkmark_24_regular, color: color.computeLuminance() > .52 ? Colors.black87 : Colors.white, size: 17) : null,
          ),
        ));
      }).toList(growable: false));
    });
  }
}

class _ColorSliderRow extends StatelessWidget {
  const _ColorSliderRow({required this.label, required this.value, required this.min, required this.max, required this.color, required this.onChanged});
  final String label;
  final double value;
  final double min;
  final double max;
  final Color color;
  final ValueChanged<double> onChanged;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
    final double labelWidth = constraints.maxWidth.isFinite
        ? constraints.maxWidth.clamp(56.0, 82.0).toDouble()
        : 76.0;
    return Row(children: <Widget>[
      SizedBox(
        width: labelWidth,
        child: Text(label, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelMedium),
      ),
      const SizedBox(width: 4),
      Expanded(child: Slider(
        value: value.clamp(min, max).toDouble(), min: min, max: max,
        activeColor: color, onChanged: onChanged,
      )),
    ]);
  });
}
