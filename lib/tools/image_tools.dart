part of '../amitar_slides.dart';

Widget buildImageTools(BuildContext context, AppController c) => RibbonPanel(
  isPersian: c.localeCode == 'fa',
  touchMode: c.touchMode,
  groups: <RibbonGroupData>[
    RibbonGroupData(titleFa: 'تصویر', titleEn: 'Image', commands: <RibbonCommand>[
      RibbonCommand(icon: FluentIcons.image_24_regular, labelFa: 'افزودن / جایگزین', labelEn: 'Add / Replace', onPressed: c.insertImage),
      RibbonCommand(icon: FluentIcons.image_24_regular, labelFa: 'پرکردن قاب', labelEn: 'Cover', selected: c.selectedElement?.imageFit == 'cover', enabled: c.canEditSelectedTypes(<String>{'image'}), onPressed: () => c.updateSelected((e) => e.copyWith(imageFit: 'cover'))),
      RibbonCommand(icon: FluentIcons.image_24_regular, labelFa: 'جاسازی کامل', labelEn: 'Contain', selected: c.selectedElement?.imageFit == 'contain', enabled: c.canEditSelectedTypes(<String>{'image'}), onPressed: () => c.updateSelected((e) => e.copyWith(imageFit: 'contain'))),
      RibbonCommand(icon: FluentIcons.image_24_regular, labelFa: 'گوشه گرد', labelEn: 'Round corners', shapePreview: 'roundedRectangle', enabled: c.canEditSelectedTypes(<String>{'image'}), onPressed: () => c.updateSelected((e) => e.copyWith(radius: (e.radius + 6).clamp(0, 60).toDouble()))),
      RibbonCommand(icon: FluentIcons.image_24_regular, labelFa: 'گوشه تیز', labelEn: 'Square corners', shapePreview: 'rectangle', enabled: c.canEditSelectedTypes(<String>{'image'}), onPressed: () => c.updateSelected((e) => e.copyWith(radius: 0))),
    ]),
    RibbonGroupData(titleFa: 'قاب و شفافیت', titleEn: 'Frame and opacity', commands: <RibbonCommand>[
      RibbonCommand(icon: FluentIcons.border_all_24_regular, previewColor: _ribbonColorOrNull(c.selectedElement?.borderColor ?? '#6A9FF2'), labelFa: 'رنگ قاب…', labelEn: 'Frame color…', enabled: c.canEditSelectedTypes(<String>{'image'}), onPressed: () => _showElementColorPicker(context, c, target: 'borderColor')),
      RibbonCommand(icon: FluentIcons.border_all_24_regular, previewColor: const Color(0xFF6A9FF2), labelFa: 'قاب روشن/خاموش', labelEn: 'Toggle frame', enabled: c.canEditSelectedTypes(<String>{'image'}), onPressed: () => c.updateSelected((e) => e.copyWith(borderWidth: e.borderWidth == 0 ? 3 : 0, borderColor: e.borderColor == '#00000000' ? '#6A9FF2' : e.borderColor))),
      RibbonCommand(icon: FluentIcons.text_t_24_regular, labelFa: 'ضخامت قاب', labelEn: 'Frame width', enabled: c.canEditSelectedTypes(<String>{'image'}), valueText: c.selectedElement?.borderWidth.toStringAsFixed(0) ?? '—', onPressed: () => unawaited(_showRibbonNumericEditor(context, title: c.localeCode == 'fa' ? 'ضخامت قاب تصویر' : 'Image frame width', initialValue: c.selectedElement?.borderWidth.toStringAsFixed(0) ?? '0', isPersian: c.localeCode == 'fa', onSubmitted: (String raw) { final double? value = double.tryParse(raw.trim().replaceAll(',', '.')); if (value != null && value.isFinite) c.updateSelected((e) => e.copyWith(borderWidth: value.clamp(0, 32).toDouble())); })), onValueSubmitted: (String raw) { final double? value = double.tryParse(raw.trim().replaceAll(',', '.')); if (value != null && value.isFinite) c.updateSelected((e) => e.copyWith(borderWidth: value.clamp(0, 32).toDouble())); }),
      RibbonCommand(icon: FluentIcons.text_t_24_regular, labelFa: 'شفافیت', labelEn: 'Opacity', enabled: c.canEditSelectedTypes(<String>{'image'}), valueText: c.selectedElement == null ? '—' : (c.selectedElement!.opacity * 100).round().toString(), onPressed: () => unawaited(_showRibbonNumericEditor(context, title: c.localeCode == 'fa' ? 'شفافیت تصویر (درصد)' : 'Image opacity (%)', initialValue: c.selectedElement == null ? '100' : (c.selectedElement!.opacity * 100).round().toString(), isPersian: c.localeCode == 'fa', onSubmitted: (String raw) { final double? value = double.tryParse(raw.trim().replaceAll(',', '.')); if (value != null && value.isFinite) c.updateSelected((e) => e.copyWith(opacity: (value / 100).clamp(0, 1).toDouble())); })), onValueSubmitted: (String raw) { final double? value = double.tryParse(raw.trim().replaceAll(',', '.')); if (value != null && value.isFinite) c.updateSelected((e) => e.copyWith(opacity: (value / 100).clamp(0, 1).toDouble())); }),
    ]),
    _elementColorPaletteGroup(context, c),
  ],
);
