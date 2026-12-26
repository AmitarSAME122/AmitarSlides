part of '../amitar_slides.dart';

Future<void> _editSelectedDataRows(BuildContext context, AppController controller) async {
  final SlideElement? selected = controller.selectedElement;
  if (selected == null || selected.locked ||
      (selected.type != 'table' && selected.type != 'chart')) {
    return;
  }
  final bool fa = controller.localeCode == 'fa';
  final TextEditingController dataController = TextEditingController(text: selected.text);
  final String? edited = await showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) => AlertDialog(
      title: Text(fa
          ? (selected.type == 'table' ? 'ویرایش داده‌های جدول' : 'ویرایش داده‌های نمودار')
          : (selected.type == 'table' ? 'Edit table data' : 'Edit chart data')),
      content: SizedBox(
        width: 620,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              fa
                  ? 'هر ردیف را در یک خط بنویسید و خانه‌ها را با | یا کلید Tab جدا کنید. ترتیب ستون‌ها در خروجی حفظ می‌شود.'
                  : 'Use one row per line and separate cells with | or Tab. Column order is preserved in exports.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: dataController,
              autofocus: true,
              minLines: 5,
              maxLines: 12,
              maxLength: 16000,
              keyboardType: TextInputType.multiline,
              textDirection: fa ? TextDirection.rtl : TextDirection.ltr,
              textAlign: TextAlign.start,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                alignLabelWithHint: true,
                hintText: fa
                    ? 'عنوان اول | عنوان دوم\nردیف اول | مقدار اول\nردیف دوم | مقدار دوم'
                    : 'First column | Second column\nFirst row | First value\nSecond row | Second value',
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(fa ? 'انصراف' : 'Cancel'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(dialogContext).pop(dataController.text),
          icon: const Icon(Icons.check_rounded),
          label: Text(fa ? 'اعمال داده‌ها' : 'Apply data'),
        ),
      ],
    ),
  );
  final String nextValue = dataController.text;
  dataController.dispose();
  if (edited != null && controller.selectedElement?.id == selected.id) {
    controller.replaceSelectedDelimitedData(nextValue);
  }
}

/// Dedicated, contextual data-design workspace. Each palette inserts an
/// editable object or applies a reversible visual preset to the selection.
Widget buildDataTools(BuildContext context, AppController c) {
  final bool fa = c.localeCode == 'fa';
  final SlideElement? selected = c.selectedElement;
  final bool canStyleChart = selected != null && !selected.locked && selected.type == 'chart';
  final bool canStyleTable = selected != null && !selected.locked && selected.type == 'table';

  void styleSelection({required String fill, required String border, required String text}) {
    if (selected == null || selected.locked ||
        (selected.type != 'chart' && selected.type != 'table')) {
      return;
    }
    c.updateSelected((SlideElement element) => element.copyWith(
      fill: fill,
      borderColor: border,
      textColor: text,
      borderWidth: 1.25,
    ), recordHistory: true);
  }

  final List<RibbonGroupData> groups = <RibbonGroupData>[
    RibbonGroupData(titleFa: 'پالت چارت‌ها', titleEn: 'Chart palette', commands: <RibbonCommand>[
      RibbonCommand(icon: Icons.insert_chart_outlined, labelFa: 'ستونی', labelEn: 'Column', onPressed: () => c.addChartElement('column')),
      RibbonCommand(icon: Icons.bar_chart_rounded, labelFa: 'میله‌ای', labelEn: 'Bar', onPressed: () => c.addChartElement('bar')),
      RibbonCommand(icon: Icons.add_chart_rounded, labelFa: 'دادهٔ +', labelEn: 'Add data', enabled: canStyleChart, onPressed: c.addChartDataPoint),
      RibbonCommand(icon: Icons.edit_note_rounded, labelFa: 'ویرایش داده‌ها', labelEn: 'Edit data', enabled: canStyleChart, onPressed: () => unawaited(_editSelectedDataRows(context, c))),
      RibbonCommand(icon: Icons.remove_circle_outline, labelFa: 'دادهٔ −', labelEn: 'Remove data', enabled: canStyleChart, onPressed: c.removeChartDataPoint),
      RibbonCommand(icon: Icons.color_lens_outlined, labelFa: 'آبی', labelEn: 'Azure', enabled: canStyleChart, previewColor: const Color(0xFF397DEB), isColorSwatch: true, onPressed: () => styleSelection(fill: '#E8F1FF', border: '#397DEB', text: '#17365D')),
      RibbonCommand(icon: Icons.color_lens_outlined, labelFa: 'سبزآبی', labelEn: 'Teal', enabled: canStyleChart, previewColor: const Color(0xFF0F9D91), isColorSwatch: true, onPressed: () => styleSelection(fill: '#E4F6F2', border: '#0F9D91', text: '#123E3B')),
    ]),
    RibbonGroupData(titleFa: 'پالت جدول‌ها', titleEn: 'Table palette', commands: <RibbonCommand>[
      RibbonCommand(icon: FluentIcons.table_24_regular, labelFa: 'جدول جدید', labelEn: 'New table', onPressed: c.addTableElement),
      RibbonCommand(icon: Icons.edit_note_rounded, labelFa: 'ویرایش داده‌ها', labelEn: 'Edit data', enabled: canStyleTable, onPressed: () => unawaited(_editSelectedDataRows(context, c))),
      RibbonCommand(icon: FluentIcons.table_insert_row_24_regular, labelFa: 'ردیف +', labelEn: 'Add row', enabled: canStyleTable, onPressed: c.addTableRow),
      RibbonCommand(icon: FluentIcons.table_delete_row_24_regular, labelFa: 'ردیف −', labelEn: 'Remove row', enabled: canStyleTable, onPressed: c.removeTableRow),
      RibbonCommand(icon: FluentIcons.table_insert_column_24_regular, labelFa: 'ستون +', labelEn: 'Add column', enabled: canStyleTable, onPressed: c.addTableColumn),
      RibbonCommand(icon: FluentIcons.table_delete_column_24_regular, labelFa: 'ستون −', labelEn: 'Remove column', enabled: canStyleTable, onPressed: c.removeTableColumn),
      RibbonCommand(icon: Icons.table_chart_outlined, labelFa: 'آبی رسمی', labelEn: 'Executive blue', enabled: canStyleTable, previewColor: const Color(0xFF315C9B), isColorSwatch: true, onPressed: () => styleSelection(fill: '#EAF1FA', border: '#315C9B', text: '#183653')),
      RibbonCommand(icon: Icons.table_chart_outlined, labelFa: 'سبزآبی', labelEn: 'Teal', enabled: canStyleTable, previewColor: const Color(0xFF16877D), isColorSwatch: true, onPressed: () => styleSelection(fill: '#E8F5F1', border: '#16877D', text: '#173F3B')),
      RibbonCommand(icon: Icons.table_chart_outlined, labelFa: 'بنفش', labelEn: 'Violet', enabled: canStyleTable, previewColor: const Color(0xFF7754B8), isColorSwatch: true, onPressed: () => styleSelection(fill: '#F1ECFA', border: '#7754B8', text: '#39285E')),
    ]),
    RibbonGroupData(titleFa: 'پالت نمودارها و روند', titleEn: 'Graph palette', commands: <RibbonCommand>[
      RibbonCommand(icon: Icons.show_chart_rounded, labelFa: 'نمودار خطی', labelEn: 'Line graph', onPressed: () => c.addChartElement('line')),
      RibbonCommand(icon: Icons.edit_note_rounded, labelFa: 'ویرایش داده‌ها', labelEn: 'Edit graph data', enabled: canStyleChart, onPressed: () => unawaited(_editSelectedDataRows(context, c))),
      RibbonCommand(icon: Icons.trending_up_rounded, labelFa: 'تبدیل به خطی', labelEn: 'Set line graph', enabled: canStyleChart, onPressed: () => c.updateSelected((SlideElement element) => element.copyWith(shape: 'line'), recordHistory: true)),
      RibbonCommand(icon: Icons.stacked_line_chart_rounded, labelFa: 'تبدیل به ستونی', labelEn: 'Set column chart', enabled: canStyleChart, onPressed: () => c.updateSelected((SlideElement element) => element.copyWith(shape: 'column'), recordHistory: true)),
      RibbonCommand(icon: Icons.bar_chart_rounded, labelFa: 'تبدیل به میله‌ای', labelEn: 'Set bar chart', enabled: canStyleChart, onPressed: () => c.updateSelected((SlideElement element) => element.copyWith(shape: 'bar'), recordHistory: true)),
      RibbonCommand(icon: Icons.multiline_chart_rounded, labelFa: 'بنفش', labelEn: 'Violet', enabled: canStyleChart, previewColor: const Color(0xFF8A5AD6), isColorSwatch: true, onPressed: () => styleSelection(fill: '#F1EAFE', border: '#8A5AD6', text: '#38245F')),
      RibbonCommand(icon: Icons.multiline_chart_rounded, labelFa: 'نارنجی', labelEn: 'Amber', enabled: canStyleChart, previewColor: const Color(0xFFE18A2D), isColorSwatch: true, onPressed: () => styleSelection(fill: '#FFF3E3', border: '#D17B1F', text: '#563710')),
    ]),
  ];

  groups.add(_elementColorPaletteGroup(context, c));
  return RibbonPanel(isPersian: fa, touchMode: c.touchMode, groups: groups);
}
