part of '../amitar_slides.dart';

Future<void> _promptSaveTemplate(BuildContext context, AppController controller) async {
  final bool fa = controller.localeCode == 'fa';
  final TextEditingController nameController = TextEditingController(
    text: controller.document.title.trim().isEmpty
        ? (fa ? 'قالب شخصی من' : 'My custom template')
        : controller.document.title.trim(),
  );
  final String? name = await showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) => AlertDialog(
      title: Text(fa ? 'ذخیره به‌عنوان قالب جدید' : 'Save as a new template'),
      content: TextField(
        controller: nameController,
        autofocus: true,
        maxLength: 100,
        decoration: InputDecoration(labelText: fa ? 'نام قالب' : 'Template name'),
        onSubmitted: (String value) => Navigator.of(dialogContext).pop(value),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(fa ? 'انصراف' : 'Cancel'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(dialogContext).pop(nameController.text),
          icon: const Icon(Icons.bookmark_add_outlined),
          label: Text(fa ? 'ذخیرهٔ قالب جدید' : 'Save new template'),
        ),
      ],
    ),
  );
  final String enteredName = nameController.text;
  nameController.dispose();
  if (name != null && enteredName.trim().isNotEmpty) {
    await controller.saveCurrentAsTemplate(name.trim());
  }
}

Future<void> _showSavedTemplateLibrary(BuildContext context, AppController controller) async {
  await showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) => AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        final bool fa = controller.localeCode == 'fa';
        final List<SavedTemplate> templates = List<SavedTemplate>.of(controller.savedTemplates);
        return AlertDialog(
          title: Text(fa ? 'قالب‌های شخصی من' : 'My custom templates'),
          content: SizedBox(
            width: 540,
            child: templates.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    child: Text(fa
                        ? 'قالب شخصی ذخیره‌شده‌ای وجود ندارد. یک ارائه را ویرایش کنید و «ذخیره به‌عنوان قالب جدید» را بزنید.'
                        : 'No personal templates yet. Edit a presentation and choose “Save as a new template”.'),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: templates.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (BuildContext context, int index) {
                      final SavedTemplate template = templates[index];
                      final Object? rawSlides = template.document['slides'];
                      final int slideCount = rawSlides is List ? rawSlides.length : 0;
                      return ListTile(
                        leading: const Icon(Icons.dashboard_customize_outlined),
                        title: Text(template.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(fa ? '$slideCount اسلاید · مستقل از قالب‌های اصلی' : '$slideCount slides · separate from built-ins'),
                        onTap: () {
                          Navigator.of(dialogContext).pop();
                          unawaited(controller.applySavedTemplate(template));
                        },
                        trailing: Wrap(
                          spacing: 0,
                          children: <Widget>[
                            IconButton(
                              tooltip: fa ? 'خروجی فایل AMTemplate' : 'Export AMTemplate file',
                              onPressed: () => unawaited(controller.exportSavedTemplate(template)),
                              icon: const Icon(Icons.file_upload_outlined),
                            ),
                            IconButton(
                              tooltip: fa ? 'حذف قالب شخصی' : 'Delete personal template',
                              onPressed: () => unawaited(controller.deleteSavedTemplate(template.id)),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(fa ? 'بستن' : 'Close'),
            ),
          ],
        );
      },
    ),
  );
}

Widget buildHomeTools(BuildContext context, AppController c) => RibbonPanel(isPersian: c.localeCode == 'fa', touchMode: c.touchMode, groups: <RibbonGroupData>[
  RibbonGroupData(titleFa: 'فایل و پروژه', titleEn: 'File and project', commands: <RibbonCommand>[
    RibbonCommand(icon: FluentIcons.document_add_24_regular, labelFa: 'ارائهٔ خالی', labelEn: 'Blank deck', onPressed: c.createBlankPresentation),
    RibbonCommand(icon: FluentIcons.open_24_regular, labelFa: 'بازکردن', labelEn: 'Open', onPressed: c.openProject),
    RibbonCommand(icon: FluentIcons.save_24_regular, labelFa: 'ذخیرهٔ پروژه', labelEn: 'Save project', onPressed: c.saveProject),
    RibbonCommand(icon: FluentIcons.document_arrow_down_24_regular, labelFa: 'ذخیره به‌عنوان قالب', labelEn: 'Save as template', onPressed: () => unawaited(_promptSaveTemplate(context, c))),
    RibbonCommand(icon: FluentIcons.folder_open_24_regular, labelFa: 'قالب‌های شخصی', labelEn: 'My templates', onPressed: () => unawaited(_showSavedTemplateLibrary(context, c))),
    RibbonCommand(icon: FluentIcons.arrow_import_24_regular, labelFa: 'واردکردن AMTemplate', labelEn: 'Import AMTemplate', onPressed: c.importTemplatePackage),
  ]),
  RibbonGroupData(titleFa: 'اسلاید', titleEn: 'Slides', commands: <RibbonCommand>[
    RibbonCommand(icon: FluentIcons.add_24_regular, labelFa: 'اسلاید جدید', labelEn: 'New slide', onPressed: c.addSlideFromUi),
    RibbonCommand(icon: FluentIcons.slide_add_24_regular, labelFa: 'تکثیر', labelEn: 'Duplicate', onPressed: c.duplicateSlide),
    RibbonCommand(icon: FluentIcons.slide_grid_24_regular, labelFa: 'حذف', labelEn: 'Delete', enabled: c.canDeleteSelectedSlide, onPressed: c.deleteSlide),
  ]),
  _elementColorPaletteGroup(context, c),
  RibbonGroupData(titleFa: 'تاریخچه', titleEn: 'History', commands: <RibbonCommand>[
    RibbonCommand(icon: FluentIcons.arrow_undo_24_regular, labelFa: 'واگرد', labelEn: 'Undo', onPressed: c.undo, enabled: c.canUndo),
    RibbonCommand(icon: FluentIcons.arrow_redo_24_regular, labelFa: 'ازنو', labelEn: 'Redo', onPressed: c.redo, enabled: c.canRedo),
  ]),
  RibbonGroupData(titleFa: 'خروجی و چاپ', titleEn: 'Export and print', commands: <RibbonCommand>[
    RibbonCommand(icon: Icons.slideshow_rounded, labelFa: 'پاورپوینت', labelEn: 'PowerPoint', onPressed: () => unawaited(c.exportPowerPoint(context))),
    RibbonCommand(icon: Icons.picture_as_pdf_outlined, labelFa: 'PDF', labelEn: 'PDF', onPressed: () => unawaited(c.exportPdf(context))),
    RibbonCommand(icon: Icons.code_rounded, labelFa: 'HTML', labelEn: 'HTML', onPressed: () => unawaited(c.exportHtml(context))),
    RibbonCommand(icon: Icons.print_outlined, labelFa: 'چاپ', labelEn: 'Print', onPressed: () => unawaited(c.printPresentation(context))),
  ]),
]);
