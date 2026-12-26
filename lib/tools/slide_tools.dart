part of '../amitar_slides.dart';
Widget buildSlideTools(BuildContext context, AppController c) => RibbonPanel(
  isPersian: c.localeCode == 'fa',
  touchMode: c.touchMode,
  groups: <RibbonGroupData>[
    RibbonGroupData(titleFa: 'مدیریت اسلاید', titleEn: 'Slide management', commands: <RibbonCommand>[
      RibbonCommand(icon: FluentIcons.slide_add_24_regular, labelFa: 'افزودن', labelEn: 'Add', onPressed: c.addSlideFromUi),
      RibbonCommand(icon: FluentIcons.slide_add_24_regular, labelFa: 'تکثیر', labelEn: 'Duplicate', onPressed: c.duplicateSlide),
      RibbonCommand(icon: FluentIcons.slide_grid_24_regular, labelFa: 'حذف', labelEn: 'Delete', enabled: c.canDeleteSelectedSlide, onPressed: c.deleteSlide),
      RibbonCommand(icon: FluentIcons.slide_grid_24_regular, labelFa: 'پنهان/نمایان', labelEn: 'Hide / Show', onPressed: c.toggleCurrentSlideHidden),
    ]),
    RibbonGroupData(titleFa: 'ترتیب', titleEn: 'Order', commands: <RibbonCommand>[
      RibbonCommand(icon: FluentIcons.arrow_undo_24_regular, labelFa: 'بالا', labelEn: 'Move up', enabled: c.selectedSlideIndex > 0, onPressed: () => c.moveSlide(-1)),
      RibbonCommand(icon: FluentIcons.arrow_redo_24_regular, labelFa: 'پایین', labelEn: 'Move down', enabled: c.selectedSlideIndex < c.document.slides.length - 1, onPressed: () => c.moveSlide(1)),
    ]),
    RibbonGroupData(titleFa: 'شبکه و ترازبندی', titleEn: 'Grid & alignment', commands: <RibbonCommand>[
      RibbonCommand(icon: c.showGrid ? FluentIcons.grid_24_regular : FluentIcons.grid_24_regular, labelFa: c.showGrid ? 'خاموش‌کردن شبکه' : 'نمایش شبکه', labelEn: c.showGrid ? 'Hide grid' : 'Show grid', selected: c.showGrid, onPressed: c.toggleGridFromUi),
      RibbonCommand(icon: FluentIcons.grid_24_regular, labelFa: c.snapToGrid ? 'لغو چسبش به شبکه' : 'چسبش به شبکه', labelEn: c.snapToGrid ? 'Disable snap to grid' : 'Snap to grid', selected: c.snapToGrid, onPressed: c.toggleSnapToGridFromUi),
    ]),
    // Slide selection adds slide-specific commands; the regular colour palette
    // remains available beside them rather than being replaced.
    _elementColorPaletteGroup(context, c),
  ],
);
