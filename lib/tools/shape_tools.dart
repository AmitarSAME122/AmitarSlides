part of '../amitar_slides.dart';

Widget buildShapeTools(BuildContext context, AppController c) {
  final bool fa = c.localeCode == 'fa';
  final List<RibbonGroupData> shapeGroups = <RibbonGroupData>[];
  for (int groupIndex = 0; groupIndex < 4; groupIndex++) {
    final List<(String, String, String)> entries = _amitarShapeOptions.skip(groupIndex * 25).take(25).toList(growable: false);
    shapeGroups.add(RibbonGroupData(
      titleFa: _amitarShapePaletteNames[groupIndex].$1,
      titleEn: _amitarShapePaletteNames[groupIndex].$2,
      commands: <RibbonCommand>[
        for (final (String id, String labelFa, String labelEn) in entries)
          RibbonCommand(icon: FluentIcons.shapes_24_regular, shapePreview: id, iconOnly: true,
            labelFa: labelFa, labelEn: labelEn, onPressed: () => c.addShapeElement(id)),
      ],
    ));
  }
  return RibbonPanel(
    isPersian: fa, touchMode: c.touchMode,
    groups: <RibbonGroupData>[
      ...shapeGroups,
      _elementColorPaletteGroup(context, c),
      RibbonGroupData(titleFa: 'ضخامت خط', titleEn: 'Stroke width', commands: <RibbonCommand>[
        RibbonCommand(icon: FluentIcons.text_t_24_regular, labelFa: 'ضخامت خط', labelEn: 'Line width',
          enabled: c.canEditSelectedTypes(<String>{'shape','card','image'}),
          valueText: c.selectedElement?.borderWidth.toStringAsFixed(0) ?? '—', onPressed: () => unawaited(_showRibbonNumericEditor(context, title: fa ? 'ضخامت خط' : 'Line width', initialValue: c.selectedElement?.borderWidth.toStringAsFixed(0) ?? '1', isPersian: fa, onSubmitted: (String raw) { final double? value = double.tryParse(raw.trim().replaceAll(',', '.')); if (value != null && value.isFinite) c.updateSelected((e) => e.copyWith(borderWidth: value.clamp(0, 40).toDouble())); })),
          onValueSubmitted: (String raw) {
            final double? value = double.tryParse(raw.trim().replaceAll(',', '.'));
            if (value != null && value.isFinite) c.updateSelected((e) => e.copyWith(borderWidth: value.clamp(0, 40).toDouble()));
          }),
      ]),
    ],
  );
}
