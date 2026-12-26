part of '../amitar_slides.dart';
Widget buildSlideshowTools(BuildContext context, AppController c) => RibbonPanel(isPersian: c.localeCode == 'fa', touchMode: c.touchMode, groups: <RibbonGroupData>[
  RibbonGroupData(titleFa: 'نمایش', titleEn: 'Present', commands: <RibbonCommand>[
    RibbonCommand(icon: FluentIcons.slide_grid_24_regular, labelFa: 'از ابتدا', labelEn: 'From start', onPressed: () => showDialog<void>(context: context, barrierColor: Colors.black87, builder: (_) => PresentationScreen(controller: c, initialIndex: 0))),
    RibbonCommand(icon: FluentIcons.slide_grid_24_regular, labelFa: 'از این اسلاید', labelEn: 'From current', onPressed: () => showDialog<void>(context: context, barrierColor: Colors.black87, builder: (_) => PresentationScreen(controller: c, initialIndex: c.selectedSlideIndex))),
  ]),
  RibbonGroupData(titleFa: 'خروجی', titleEn: 'Export', commands: <RibbonCommand>[
    RibbonCommand(icon: FluentIcons.arrow_export_24_regular, labelFa: 'HTML', labelEn: 'HTML', onPressed: () { unawaited(c.exportHtml(context)); }),
    RibbonCommand(icon: FluentIcons.arrow_export_24_regular, labelFa: 'PDF', labelEn: 'PDF', onPressed: () { unawaited(c.exportPdf(context)); }),
    RibbonCommand(icon: FluentIcons.document_24_regular, labelFa: 'پاورپوینت', labelEn: 'PowerPoint', onPressed: () { unawaited(c.exportPowerPoint(context)); }),
    RibbonCommand(icon: FluentIcons.open_24_regular, labelFa: 'چاپ', labelEn: 'Print', onPressed: () { unawaited(c.printPresentation(context)); }),
  ]),
]);
