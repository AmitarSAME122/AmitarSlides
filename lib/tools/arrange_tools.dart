part of '../amitar_slides.dart';
Widget buildArrangeTools(BuildContext context, AppController c) => RibbonPanel(isPersian: c.localeCode == 'fa', touchMode: c.touchMode, groups: <RibbonGroupData>[
  RibbonGroupData(titleFa: 'تراز افقی', titleEn: 'Horizontal align', commands: <RibbonCommand>[
    RibbonCommand(icon: FluentIcons.align_left_24_regular, labelFa: 'چپ', labelEn: 'Left', enabled: c.hasEditableSelection, onPressed: () => c.alignSelected('left')),
    RibbonCommand(icon: FluentIcons.align_center_horizontal_24_regular, labelFa: 'وسط', labelEn: 'Center', enabled: c.hasEditableSelection, onPressed: () => c.alignSelected('center')),
    RibbonCommand(icon: FluentIcons.align_right_24_regular, labelFa: 'راست', labelEn: 'Right', enabled: c.hasEditableSelection, onPressed: () => c.alignSelected('right')),
  ]),
  RibbonGroupData(titleFa: 'تراز عمودی', titleEn: 'Vertical align', commands: <RibbonCommand>[
    RibbonCommand(icon: FluentIcons.align_top_24_regular, labelFa: 'بالا', labelEn: 'Top', enabled: c.hasEditableSelection, onPressed: () => c.alignSelected('top')),
    RibbonCommand(icon: FluentIcons.align_center_vertical_24_regular, labelFa: 'میانه', labelEn: 'Middle', enabled: c.hasEditableSelection, onPressed: () => c.alignSelected('middle')),
    RibbonCommand(icon: FluentIcons.align_bottom_24_regular, labelFa: 'پایین', labelEn: 'Bottom', enabled: c.hasEditableSelection, onPressed: () => c.alignSelected('bottom')),
  ]),
  RibbonGroupData(titleFa: 'ترتیب لایه', titleEn: 'Layer order', commands: <RibbonCommand>[
    RibbonCommand(icon: FluentIcons.arrow_up_24_regular, labelFa: 'جلوتر', labelEn: 'Bring forward', enabled: c.hasEditableSelection, onPressed: c.bringSelectedForward),
    RibbonCommand(icon: FluentIcons.arrow_down_24_regular, labelFa: 'عقب‌تر', labelEn: 'Send backward', enabled: c.hasEditableSelection, onPressed: c.sendSelectedBackward),
    RibbonCommand(icon: FluentIcons.arrow_up_24_regular, labelFa: 'جلوی همه', labelEn: 'Bring to front', enabled: c.hasEditableSelection, onPressed: c.bringSelectedToFront),
    RibbonCommand(icon: FluentIcons.arrow_down_24_regular, labelFa: 'پشت همه', labelEn: 'Send to back', enabled: c.hasEditableSelection, onPressed: c.sendSelectedToBack),
  ]),
  RibbonGroupData(titleFa: 'شیء', titleEn: 'Object', commands: <RibbonCommand>[
    RibbonCommand(icon: FluentIcons.copy_24_regular, labelFa: 'تکثیر', labelEn: 'Duplicate', enabled: c.hasEditableSelection, onPressed: c.duplicateSelected),
    RibbonCommand(icon: FluentIcons.lock_closed_24_regular, labelFa: c.selectedElement?.locked == true ? 'بازکردن قفل' : 'قفل', labelEn: c.selectedElement?.locked == true ? 'Unlock' : 'Lock', enabled: c.selectedElement != null, onPressed: c.toggleSelectedLock),
    RibbonCommand(icon: FluentIcons.delete_24_regular, labelFa: 'حذف', labelEn: 'Delete', enabled: c.hasEditableSelection, onPressed: c.removeSelected),
  ]),
]);
