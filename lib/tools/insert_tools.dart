part of '../amitar_slides.dart';

Widget buildInsertTools(BuildContext context, AppController c) {
  final bool fa = c.localeCode == 'fa';
  final List<RibbonGroupData> groups = <RibbonGroupData>[
    RibbonGroupData(titleFa: 'عناصر پایه', titleEn: 'Basic elements', commands: <RibbonCommand>[
      RibbonCommand(icon: FluentIcons.text_t_24_regular, labelFa: 'کادر متن', labelEn: 'Text box', onPressed: c.addTextElement),
      RibbonCommand(icon: FluentIcons.image_24_regular, labelFa: 'تصویر', labelEn: 'Image', onPressed: () { c.insertImage(); }),
      RibbonCommand(icon: FluentIcons.shapes_24_regular, labelFa: 'شکل', labelEn: 'Shape', onPressed: () => c.addShapeElement()),
    ]),
    RibbonGroupData(titleFa: 'اجزای ساختاری', titleEn: 'Structured components', commands: <RibbonCommand>[
      RibbonCommand(icon: FluentIcons.card_ui_24_regular, labelFa: 'کارت', labelEn: 'Card', onPressed: c.addCardElement),
      RibbonCommand(icon: FluentIcons.table_insert_row_24_regular, labelFa: 'جدول', labelEn: 'Table', onPressed: c.addTableElement),
      RibbonCommand(icon: FluentIcons.add_24_regular, labelFa: 'نماد ستاره', labelEn: 'Star symbol', onPressed: c.addSymbolElement),
    ]),
    RibbonGroupData(titleFa: 'نمودارها', titleEn: 'Charts', commands: <RibbonCommand>[
      RibbonCommand(icon: Icons.insert_chart_outlined, labelFa: 'نمودار ستونی', labelEn: 'Column chart', onPressed: () => c.addChartElement('column')),
      RibbonCommand(icon: Icons.bar_chart, labelFa: 'نمودار میله‌ای', labelEn: 'Bar chart', onPressed: () => c.addChartElement('bar')),
      RibbonCommand(icon: Icons.show_chart, labelFa: 'نمودار خطی', labelEn: 'Line chart', onPressed: () => c.addChartElement('line')),
    ]),
  ];

  final SlideElement? selected = c.selectedElement;
  if (selected != null && !selected.locked && selected.type == 'table') {
    groups.add(RibbonGroupData(
      titleFa: 'ویرایش جدول انتخاب‌شده',
      titleEn: 'Selected table',
      commands: <RibbonCommand>[
        RibbonCommand(icon: FluentIcons.table_insert_row_24_regular, labelFa: 'ردیف +', labelEn: 'Add row', onPressed: c.addTableRow),
        RibbonCommand(icon: FluentIcons.table_delete_row_24_regular, labelFa: 'ردیف −', labelEn: 'Remove row', onPressed: c.removeTableRow),
        RibbonCommand(icon: FluentIcons.table_insert_column_24_regular, labelFa: 'ستون +', labelEn: 'Add column', onPressed: c.addTableColumn),
        RibbonCommand(icon: FluentIcons.table_delete_column_24_regular, labelFa: 'ستون −', labelEn: 'Remove column', onPressed: c.removeTableColumn),
      ],
    ));
  } else if (selected != null && !selected.locked && selected.type == 'chart') {
    groups.add(RibbonGroupData(
      titleFa: 'داده‌های نمودار انتخاب‌شده',
      titleEn: 'Selected chart data',
      commands: <RibbonCommand>[
        RibbonCommand(icon: Icons.add_chart, labelFa: 'افزودن داده', labelEn: 'Add data point', onPressed: c.addChartDataPoint),
        RibbonCommand(icon: Icons.remove_circle_outline, labelFa: 'حذف داده', labelEn: 'Remove data point', onPressed: c.removeChartDataPoint),
        RibbonCommand(icon: Icons.bar_chart, labelFa: 'میله‌ای', labelEn: 'Bar', onPressed: () => c.updateSelected((SlideElement e) => e.copyWith(shape: 'bar'))),
        RibbonCommand(icon: Icons.show_chart, labelFa: 'خطی', labelEn: 'Line', onPressed: () => c.updateSelected((SlideElement e) => e.copyWith(shape: 'line'))),
        RibbonCommand(icon: Icons.insert_chart_outlined, labelFa: 'ستونی', labelEn: 'Column', onPressed: () => c.updateSelected((SlideElement e) => e.copyWith(shape: 'column'))),
      ],
    ));
  }

  groups.add(_elementColorPaletteGroup(context, c));
  return RibbonPanel(isPersian: fa, touchMode: c.touchMode, groups: groups);
}
