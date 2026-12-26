part of '../amitar_slides.dart';

Widget buildCardTools(BuildContext context, AppController c) {
  final bool fa = c.localeCode == 'fa';
  const List<(String,String)> groupNames = <(String,String)>[
    ('کارت‌های پایه و محتوایی','Core and content cards'),
    ('کارت‌های پیشرفته و ساختاری','Advanced and structural cards'),
  ];
  final List<RibbonGroupData> groups = <RibbonGroupData>[];
  for (int groupIndex = 0; groupIndex < 2; groupIndex++) {
    final List<(String,String,String)> entries = _amitarCardStyleOptions.skip(groupIndex * 25).take(25).toList(growable: false);
    groups.add(RibbonGroupData(
      titleFa: groupNames[groupIndex].$1, titleEn: groupNames[groupIndex].$2,
      commands: <RibbonCommand>[
        for (final (String styleId, String labelFa, String labelEn) in entries)
          RibbonCommand(icon: FluentIcons.card_ui_24_regular, cardPreview: styleId, iconOnly: true,
            labelFa: labelFa, labelEn: labelEn, onPressed: () => c.addCardElement(styleId)),
      ],
    ));
  }
  groups.add(RibbonGroupData(titleFa: 'اندازه و چیدمان', titleEn: 'Size and layout', commands: <RibbonCommand>[
    RibbonCommand(icon: FluentIcons.add_24_regular, labelFa: 'بزرگ‌تر', labelEn: 'Larger', enabled: c.canEditSelectedTypes(<String>{'card'}), onPressed: () => c.resizeSelectedElementBy(30, 20)),
    RibbonCommand(icon: FluentIcons.subtract_24_regular, labelFa: 'کوچک‌تر', labelEn: 'Smaller', enabled: c.canEditSelectedTypes(<String>{'card'}), onPressed: () => c.resizeSelectedElementBy(-30, -20)),
  ]));
  groups.add(_elementColorPaletteGroup(context, c));
  return RibbonPanel(isPersian: fa, touchMode: c.touchMode, groups: groups);
}
