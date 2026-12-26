part of '../amitar_slides.dart';
Widget buildDesignTools(BuildContext context, AppController c) => RibbonPanel(
  isPersian: c.localeCode == 'fa',
  touchMode: c.touchMode,
  groups: <RibbonGroupData>[
    RibbonGroupData(titleFa: 'قالب', titleEn: 'Templates', commands: <RibbonCommand>[
      RibbonCommand(
        icon: FluentIcons.design_ideas_24_regular,
        labelFa: 'گالری قالب‌ها',
        labelEn: 'Template gallery',
        onPressed: () => _showTemplateGallery(context, c),
      ),
      RibbonCommand(icon: FluentIcons.slide_grid_24_regular, labelFa: 'قالب بعدی', labelEn: 'Next template', onPressed: c.applyNextTemplate),
      RibbonCommand(icon: FluentIcons.slide_grid_24_regular, labelFa: '۱۶:۹', labelEn: '16:9', onPressed: () => c.setAspectRatio(true)),
      RibbonCommand(icon: FluentIcons.slide_grid_24_regular, labelFa: '۴:۳', labelEn: '4:3', onPressed: () => c.setAspectRatio(false)),
      RibbonCommand(icon: Icons.dark_mode_outlined, labelFa: 'تم بعدی', labelEn: 'Next theme', onPressed: c.cyclePalette),
    ]),
    _elementColorPaletteGroup(context, c),
  ],
);

void _showTemplateGallery(BuildContext context, AppController controller) {
  showDialog<void>(context: context, builder: (_) => _TemplateGalleryDialog(controller: controller));
}

class _TemplateGalleryDialog extends StatefulWidget {
  const _TemplateGalleryDialog({required this.controller});
  final AppController controller;

  @override
  State<_TemplateGalleryDialog> createState() => _TemplateGalleryDialogState();
}

class _TemplateGalleryDialogState extends State<_TemplateGalleryDialog> {
  String _query = '';
  String _category = 'all';
  String _contentLanguage = 'all';
  String _themeVariant = 'all';
  String? _selectedFamilyId;

  @override
  void initState() {
    super.initState();
    if (widget.controller.templates.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted && widget.controller.templates.isEmpty) {
          unawaited(widget.controller.reloadNativeTemplates());
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (BuildContext context, Widget? child) => _buildGallery(context),
  );

  void _clearFilters() => setState(() {
    _query = '';
    _category = 'all';
    _contentLanguage = 'all';
    _themeVariant = 'all';
    _selectedFamilyId = null;
  });

  List<TemplateDefinition> _filteredVariants(List<TemplateDefinition> variants) {
    final List<TemplateDefinition> languageMatches = _contentLanguage == 'all'
        ? variants
        : variants.where((TemplateDefinition value) => value.languageCode.toLowerCase() == _contentLanguage).toList();
    return _themeVariant == 'all'
        ? languageMatches
        : languageMatches.where((TemplateDefinition value) =>
            value.variant.toLowerCase() == _themeVariant || value.dark == (_themeVariant == 'dark')).toList();
  }

  Widget _metric(BuildContext context, IconData icon, String value, String label) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .58),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .45)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
        Icon(icon, size: 17, color: scheme.primary),
        const SizedBox(width: 7),
        Text(value, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900, color: scheme.primary)),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
      ]),
    );
  }

  Widget _buildGallery(BuildContext context) {
    final AppController controller = widget.controller;
    final bool fa = controller.localeCode == 'fa';
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Map<String, List<TemplateDefinition>> familyVariants = <String, List<TemplateDefinition>>{};
    for (final TemplateDefinition template in controller.templates) {
      (familyVariants[template.familyId] ??= <TemplateDefinition>[]).add(template);
    }
    final List<String> categories = familyVariants.values
        .map((List<TemplateDefinition> entries) => entries.first.categoryEn)
        .where((String value) => value.trim().isNotEmpty)
        .toSet().toList()..sort();
    final String normalizedQuery = _query.trim().toLowerCase();
    final Map<String, List<TemplateDefinition>> visibleFamilies = <String, List<TemplateDefinition>>{};
    for (final MapEntry<String, List<TemplateDefinition>> entry in familyVariants.entries) {
      final List<TemplateDefinition> variants = entry.value;
      if (variants.isEmpty) continue;
      final TemplateDefinition sample = variants.first;
      final bool categoryMatches = _category == 'all' || sample.categoryEn == _category || sample.categoryFa == _category;
      final String searchable = variants.map((TemplateDefinition template) =>
        '${template.nameFa} ${template.nameEn} ${template.descriptionFa} ${template.descriptionEn} ${template.categoryFa} ${template.categoryEn}'
      ).join(' ').toLowerCase();
      if (!categoryMatches || (normalizedQuery.isNotEmpty && !searchable.contains(normalizedQuery))) continue;
      final List<TemplateDefinition> filtered = _filteredVariants(variants);
      if (filtered.isNotEmpty) visibleFamilies[entry.key] = filtered;
    }
    final List<SavedTemplate> personalMatches = controller.savedTemplates.where((SavedTemplate item) =>
      normalizedQuery.isEmpty || item.name.toLowerCase().contains(normalizedQuery)
    ).toList(growable: false);
    final bool personalVisible = controller.savedTemplates.isNotEmpty &&
        (_category == 'all' || _category == '__personal__') && personalMatches.isNotEmpty &&
        (_contentLanguage == 'all' && _themeVariant == 'all');
    final int totalFamilies = familyVariants.length + (controller.savedTemplates.isNotEmpty ? 1 : 0);
    final int totalTemplates = controller.templates.length + controller.savedTemplates.length;
    final bool personalSelected = _selectedFamilyId == '__personal__';
    final List<TemplateDefinition> selectedVariants = _selectedFamilyId == null || personalSelected
        ? const <TemplateDefinition>[]
        : (visibleFamilies[_selectedFamilyId] ?? const <TemplateDefinition>[]);
    final bool selectedFamilyStillVisible = _selectedFamilyId == null || personalSelected || visibleFamilies.containsKey(_selectedFamilyId);
    if (!selectedFamilyStillVisible && _selectedFamilyId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedFamilyId != null && !visibleFamilies.containsKey(_selectedFamilyId)) {
          setState(() => _selectedFamilyId = null);
        }
      });
    }

    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: AcrylicBackdrop(
        blur: 22,
        child: Material(
          color: scheme.surface.withValues(alpha: .88),
          child: SizedBox(
            width: math.min(1080.0, MediaQuery.sizeOf(context).width * .95).toDouble(),
            height: math.min(790.0, MediaQuery.sizeOf(context).height * .92).toDouble(),
            child: Column(children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 15, 14, 12),
                child: Row(children: <Widget>[
                  Icon(FluentIcons.design_ideas_24_regular, color: scheme.primary, size: 25),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                    Text(fa ? 'گالری قالب‌ها' : 'Template gallery', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                    Text(fa ? 'خانواده‌ها را مرور کنید و سپس گونهٔ زبانی و پوسته را انتخاب کنید.' : 'Browse families, then choose a language and theme variant.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ])),
                  _metric(context, Icons.folder_special_outlined, totalFamilies.toString(), fa ? 'خانواده' : 'families'),
                  const SizedBox(width: 7),
                  _metric(context, FluentIcons.slide_grid_24_regular, totalTemplates.toString(), fa ? 'قالب' : 'templates'),
                  const SizedBox(width: 7),
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(FluentIcons.dismiss_24_regular)),
                ]),
              ),
              const Divider(height: 1),
              Padding(padding: const EdgeInsets.all(13), child: LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
                final Widget search = TextField(
                  decoration: InputDecoration(prefixIcon: const Icon(FluentIcons.search_24_regular), hintText: fa ? 'جست‌وجوی خانواده یا قالب...' : 'Search families or templates...', isDense: true),
                  onChanged: (String value) => setState(() { _query = value; _selectedFamilyId = null; }),
                );
                final Widget category = DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: InputDecoration(labelText: fa ? 'دسته‌بندی' : 'Category', isDense: true),
                  items: <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(value: 'all', child: Text(fa ? 'همهٔ دسته‌ها' : 'All categories')),
                    ...categories.map((String value) {
                      final TemplateDefinition sample = controller.templates.firstWhere((TemplateDefinition template) => template.categoryEn == value);
                      return DropdownMenuItem<String>(value: value, child: Text(fa ? sample.categoryFa : sample.categoryEn));
                    }),
                    if (controller.savedTemplates.isNotEmpty)
                      DropdownMenuItem<String>(value: '__personal__', child: Text(fa ? 'قالب‌های شخصی' : 'Personal templates')),
                  ],
                  onChanged: (String? value) => setState(() { _category = value ?? 'all'; _selectedFamilyId = null; }),
                );
                final Widget language = DropdownButtonFormField<String>(
                  initialValue: _contentLanguage,
                  decoration: InputDecoration(labelText: fa ? 'زبان محتوا' : 'Content language', isDense: true),
                  items: <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(value: 'all', child: Text(fa ? 'همهٔ زبان‌ها' : 'All languages')),
                    DropdownMenuItem<String>(value: 'fa', child: Text(fa ? 'فارسی · راست‌چین' : 'Persian · RTL')),
                    DropdownMenuItem<String>(value: 'en', child: Text(fa ? 'انگلیسی · چپ‌چین' : 'English · LTR')),
                  ],
                  onChanged: (String? value) => setState(() { _contentLanguage = value ?? 'all'; _selectedFamilyId = null; }),
                );
                final Widget theme = DropdownButtonFormField<String>(
                  initialValue: _themeVariant,
                  decoration: InputDecoration(labelText: fa ? 'پوسته' : 'Theme', isDense: true),
                  items: <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(value: 'all', child: Text(fa ? 'روشن و تیره' : 'Light and dark')),
                    DropdownMenuItem<String>(value: 'light', child: Text(fa ? 'روشن' : 'Light')),
                    DropdownMenuItem<String>(value: 'dark', child: Text(fa ? 'تیره' : 'Dark')),
                  ],
                  onChanged: (String? value) => setState(() { _themeVariant = value ?? 'all'; _selectedFamilyId = null; }),
                );
                if (constraints.maxWidth < 760) {
                  return Column(children: <Widget>[search, const SizedBox(height: 9), category, const SizedBox(height: 9), language, const SizedBox(height: 9), theme]);
                }
                return Column(children: <Widget>[
                  Row(children: <Widget>[Expanded(flex: 3, child: search), const SizedBox(width: 9), Expanded(flex: 2, child: category)]),
                  const SizedBox(height: 9),
                  Row(children: <Widget>[Expanded(child: language), const SizedBox(width: 9), Expanded(child: theme)]),
                ]);
              })),
              if (_selectedFamilyId != null) Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 14, 7),
                child: Row(children: <Widget>[
                  IconButton.filledTonal(onPressed: () => setState(() => _selectedFamilyId = null), icon: const Icon(FluentIcons.arrow_left_24_regular), tooltip: fa ? 'بازگشت به خانواده‌ها' : 'Back to families'),
                  const SizedBox(width: 8),
                  Expanded(child: Text(
                    personalSelected ? (fa ? 'قالب‌های شخصی' : 'Personal templates') : (selectedVariants.isEmpty ? '' : (fa ? selectedVariants.first.nameFa : selectedVariants.first.nameEn)),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
                  )),
                  Text(personalSelected
                    ? '${personalMatches.length} ${fa ? 'قالب' : 'templates'}'
                    : '${selectedVariants.length} ${fa ? 'گونهٔ قابل انتخاب' : 'selectable variants'}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                ]),
              ),
              Expanded(child: controller.templates.isEmpty && controller.savedTemplates.isEmpty
                ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                    Icon(FluentIcons.warning_24_regular, size: 38, color: scheme.error),
                    const SizedBox(height: 12),
                    Text(fa ? 'کاتالوگ قالب‌ها خالی است' : 'The template catalogue is empty', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    FilledButton.icon(onPressed: () => unawaited(controller.reloadNativeTemplates()), icon: const Icon(FluentIcons.arrow_sync_24_regular), label: Text(fa ? 'بارگذاری دوباره' : 'Reload templates')),
                    if ((controller.lastErrorDetails ?? '').isNotEmpty) ...<Widget>[const SizedBox(height: 10), SelectableText(controller.lastErrorDetails!, textDirection: TextDirection.ltr)],
                  ]))
                : _selectedFamilyId == null
                  ? (visibleFamilies.isEmpty && !personalVisible
                      ? _emptyGallery(context, fa)
                      : GridView.builder(
                          key: const ValueKey<String>('template-family-gallery'),
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                          itemCount: visibleFamilies.length + (personalVisible ? 1 : 0),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: MediaQuery.sizeOf(context).width >= 1000 ? 3 : 2,
                            crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.06,
                          ),
                          itemBuilder: (BuildContext context, int index) {
                            if (personalVisible && index == visibleFamilies.length) {
                              return _personalFamilyTile(context, controller, personalMatches, fa, scheme);
                            }
                            final String familyId = visibleFamilies.keys.elementAt(index);
                            final List<TemplateDefinition> variants = visibleFamilies[familyId]!;
                            final TemplateDefinition sample = variants.first;
                            final bool selected = variants.any((TemplateDefinition item) => item.id == controller.currentSlide.templateId);
                            return Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(17),
                                onTap: () => setState(() => _selectedFamilyId = familyId),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerLow.withValues(alpha: .75),
                                    borderRadius: BorderRadius.circular(17),
                                    border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant.withValues(alpha: .8), width: selected ? 2 : 1),
                                  ),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                                    Row(children: <Widget>[
                                      Expanded(child: Text(fa ? sample.nameFa : sample.nameEn, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900))),
                                      const SizedBox(width: 5),
                                      _TemplateTag(text: '${variants.length} ${fa ? 'قالب' : 'variants'}', color: scheme.primary),
                                    ]),
                                    const SizedBox(height: 4),
                                    Text(fa ? sample.categoryFa : sample.categoryEn, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                                    const SizedBox(height: 9),
                                    Expanded(child: GridView.builder(
                                      physics: const NeverScrollableScrollPhysics(),
                                      padding: EdgeInsets.zero,
                                      itemCount: variants.length,
                                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 7, mainAxisSpacing: 7, childAspectRatio: 1.55),
                                      itemBuilder: (BuildContext context, int variantIndex) {
                                        final TemplateDefinition variant = variants[variantIndex];
                                        return ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: Stack(fit: StackFit.expand, children: <Widget>[
                                            ColoredBox(color: _templateColor(variant.background), child: FittedBox(fit: BoxFit.cover, child: SizedBox(width: 160, height: 90, child: _SafeTemplatePreview(controller: controller, template: variant, isPersian: variant.resolvePersian(fa), label: fa ? variant.nameFa : variant.nameEn)))),
                                            Align(alignment: AlignmentDirectional.bottomEnd, child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                              decoration: BoxDecoration(color: scheme.surface.withValues(alpha: .9), borderRadius: const BorderRadiusDirectional.only(topStart: Radius.circular(7))),
                                              child: Text('${variant.displayLanguageFa == 'فارسی' || variant.languageCode == 'fa' ? (fa ? 'فا' : 'FA') : (fa ? 'EN' : 'EN')} · ${variant.dark ? (fa ? 'تیره' : 'Dark') : (fa ? 'روشن' : 'Light')}', style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 8, fontWeight: FontWeight.w800)),
                                            )),
                                          ]),
                                        );
                                      },
                                    )),
                                    const SizedBox(height: 6),
                                    Row(children: <Widget>[
                                      Text(fa ? 'مشاهدهٔ گونه‌ها' : 'View variants', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w900)),
                                      const Spacer(),
                                      Icon(Icons.arrow_forward_rounded, size: 16, color: scheme.primary),
                                    ]),
                                  ]),
                                ),
                              ),
                            );
                          },
                        ))
                  : personalSelected
                    ? (personalMatches.isEmpty ? _emptyGallery(context, fa) : GridView.builder(
                        key: const ValueKey<String>('personal-template-gallery'),
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        itemCount: personalMatches.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: MediaQuery.sizeOf(context).width >= 1000 ? 3 : 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.25),
                        itemBuilder: (BuildContext context, int index) {
                          final SavedTemplate template = personalMatches[index];
                          return _PersonalTemplateCard(
                            template: template,
                            title: template.name,
                            isPersian: fa,
                            onTap: () { unawaited(controller.applySavedTemplate(template)); Navigator.of(context).pop(); },
                          );
                        },
                      ))
                    : (selectedVariants.isEmpty ? _emptyGallery(context, fa) : GridView.builder(
                        key: ValueKey<String>('template-variants-$_selectedFamilyId'),
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        itemCount: selectedVariants.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: MediaQuery.sizeOf(context).width >= 1000 ? 3 : 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.18),
                        itemBuilder: (BuildContext context, int index) {
                          final TemplateDefinition template = selectedVariants[index];
                          final bool selected = template.id == controller.currentSlide.templateId;
                          final Color bg = _templateColor(template.background);
                          final Color textColor = _templateColor(template.textColor);
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () { unawaited(controller.applyTemplateDeck(template, isPersian: template.languageCode == 'fa')); Navigator.of(context).pop(); },
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant.withValues(alpha: .8), width: selected ? 2.5 : 1)),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                                  Row(children: <Widget>[
                                    Expanded(child: Text(fa ? template.nameFa : template.nameEn, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: textColor, fontWeight: FontWeight.w900, fontSize: 13))),
                                    _TemplateTag(text: template.dark ? (fa ? 'تیره' : 'Dark') : (fa ? 'روشن' : 'Light'), color: _templateColor(template.accent)),
                                    const SizedBox(width: 4),
                                    _TemplateTag(text: template.languageCode == 'fa' ? 'FA' : 'EN', color: scheme.primary),
                                  ]),
                                  const SizedBox(height: 8),
                                  Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(9), child: _SafeTemplatePreview(controller: controller, template: template, isPersian: template.resolvePersian(fa), label: fa ? template.nameFa : template.nameEn))),
                                  const SizedBox(height: 8),
                                  Text(fa ? 'اعمال این قالب' : 'Apply this template', style: TextStyle(color: textColor, fontSize: 11, fontWeight: FontWeight.w800)),
                                ]),
                              ),
                            ),
                          );
                        },
                      )),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(15, 6, 15, 11), child: Row(children: <Widget>[
                Text(
                  fa
                    ? '${visibleFamilies.length} خانوادهٔ فیلترشده · ${visibleFamilies.values.fold<int>(0, (int sum, List<TemplateDefinition> values) => sum + values.length)} گونهٔ بومی · ${personalMatches.length} قالب شخصی مطابق فیلتر'
                    : '${visibleFamilies.length} filtered families · ${visibleFamilies.values.fold<int>(0, (int sum, List<TemplateDefinition> values) => sum + values.length)} native variants · ${personalMatches.length} matching personal templates',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const Spacer(),
                TextButton(onPressed: _clearFilters, child: Text(fa ? 'پاک‌کردن فیلترها' : 'Clear filters')),
                TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(fa ? 'بستن' : 'Close')),
              ])),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _emptyGallery(BuildContext context, bool fa) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
      Icon(Icons.filter_alt_off_rounded, size: 34, color: scheme.onSurfaceVariant),
      const SizedBox(height: 9),
      Text(fa ? 'قالبی با این فیلترها پیدا نشد.' : 'No templates match these filters.'),
      const SizedBox(height: 8),
      TextButton(onPressed: _clearFilters, child: Text(fa ? 'پاک‌کردن فیلترها' : 'Clear filters')),
    ]));
  }

  Widget _personalFamilyTile(BuildContext context, AppController controller, List<SavedTemplate> templates, bool fa, ColorScheme scheme) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () => setState(() => _selectedFamilyId = '__personal__'),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: scheme.secondaryContainer.withValues(alpha: .35), borderRadius: BorderRadius.circular(17), border: Border.all(color: scheme.secondary.withValues(alpha: .45))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Row(children: <Widget>[
              Expanded(child: Text(fa ? 'قالب‌های شخصی' : 'Personal templates', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900))),
              _TemplateTag(text: '${templates.length}', color: scheme.secondary),
            ]),
            const SizedBox(height: 4),
            Text(fa ? 'قالب‌های ذخیره یا واردشده توسط شما' : 'Templates saved or imported by you', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 10),
            Expanded(child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(), padding: EdgeInsets.zero,
              itemCount: math.min(templates.length, 4).toInt(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 7, mainAxisSpacing: 7, childAspectRatio: 1.55),
              itemBuilder: (BuildContext context, int index) => _PersonalTemplatePreview(template: templates[index], title: templates[index].name),
            )),
            const SizedBox(height: 6),
            Text(fa ? 'مشاهدهٔ قالب‌های شخصی' : 'View personal templates', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w900)),
          ]),
        ),
      ),
    );
  }
}

class _PersonalTemplateCard extends StatelessWidget {
  const _PersonalTemplateCard({required this.template, required this.title, required this.isPersian, required this.onTap});
  final SavedTemplate template;
  final String title;
  final bool isPersian;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: scheme.surfaceContainerLow, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant.withValues(alpha: .7))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Expanded(child: _PersonalTemplatePreview(template: template, title: title)),
            const SizedBox(height: 8),
            Text(isPersian ? 'اعمال این قالب' : 'Apply this template', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.primary)),
          ]),
        ),
      ),
    );
  }
}

class _PersonalTemplatePreview extends StatelessWidget {
  const _PersonalTemplatePreview({required this.template, required this.title});
  final SavedTemplate template;
  final String title;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    try {
      final PresentationDocument document = PresentationDocument.fromJson(template.document);
      if (document.slides.isEmpty) throw const FormatException('Template has no slides.');
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: document.width,
              height: document.height,
              child: SlideThumbnail(slide: document.slides.first, slideWidth: document.width, slideHeight: document.height),
            ),
          ),
        ),
      );
    } catch (_) {
      return Container(
        decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
        child: Center(child: Text(title, maxLines: 2, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall)),
      );
    }
  }
}

class _SafeTemplatePreview extends StatelessWidget {
  const _SafeTemplatePreview({
    required this.controller,
    required this.template,
    required this.isPersian,
    required this.label,
  });

  final AppController controller;
  final TemplateDefinition template;
  final bool isPersian;
  final String label;

  @override
  Widget build(BuildContext context) {
    try {
      return SlideThumbnail(
        key: ValueKey<String>('template-preview-${template.id}'),
        slide: controller.createTemplatePreview(template, isPersian: isPersian),
        slideWidth: controller.document.width,
        slideHeight: controller.document.height,
      );
    } catch (error) {
      final ColorScheme scheme = Theme.of(context).colorScheme;
      return ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
              Icon(Icons.dashboard_customize_outlined, color: scheme.primary, size: 28),
              const SizedBox(height: 7),
              Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Preview fallback', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
            ]),
          ),
        ),
      );
    }
  }
}

class _TemplateTag extends StatelessWidget {
  const _TemplateTag({required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 105),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
    child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w800)),
  );
}

Color _templateColor(String value) {
  try {
    final String normalized = value.replaceFirst('#', '');
    return Color(int.parse(normalized.length == 6 ? 'FF$normalized' : normalized, radix: 16));
  } catch (_) {
    return Colors.transparent;
  }
}
