part of '../amitar_slides.dart';

Widget buildReviewTools(BuildContext context, AppController c) => RibbonPanel(
  isPersian: c.localeCode == 'fa',
  touchMode: c.touchMode,
  groups: <RibbonGroupData>[
    RibbonGroupData(titleFa: 'بازبینی ارائه', titleEn: 'Presentation review', commands: <RibbonCommand>[
      RibbonCommand(icon: Icons.fact_check_rounded, labelFa: 'بررسی سند', labelEn: 'Inspect deck', onPressed: () => _showPresentationAudit(context, c)),
      RibbonCommand(icon: Icons.visibility_outlined, labelFa: 'اسلایدهای پنهان', labelEn: 'Hidden slides', onPressed: () => _showHiddenSlides(context, c)),
    ]),
    RibbonGroupData(titleFa: 'سلامت سند', titleEn: 'Document health', commands: <RibbonCommand>[
      RibbonCommand(icon: Icons.image_search_rounded, labelFa: 'بررسی تصاویر', labelEn: 'Check images', onPressed: () => _showPresentationAudit(context, c, scope: 'images')),
      RibbonCommand(icon: Icons.rule_rounded, labelFa: 'بررسی محتوا', labelEn: 'Check content', onPressed: () => _showPresentationAudit(context, c, scope: 'content')),
    ]),
  ],
);

void _showPresentationAudit(BuildContext context, AppController c, {String? scope}) {
  final List<String> findings = c.auditPresentation(scope: scope);
  final bool fa = c.localeCode == 'fa';
  final String reportTitle = scope == 'images'
      ? (fa ? 'گزارش بررسی تصاویر' : 'Image review report')
      : scope == 'content'
          ? (fa ? 'گزارش بررسی محتوا' : 'Content review report')
          : (fa ? 'گزارش بازبینی ارائه' : 'Presentation review report');
  showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) => AlertDialog(
      title: Row(children: <Widget>[const Icon(Icons.fact_check_rounded), const SizedBox(width: 10), Expanded(child: Text(reportTitle))]),
      content: SizedBox(width: math.max(240.0, math.min(520.0, MediaQuery.sizeOf(context).width - 48)), child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: findings.isEmpty
          ? Text(fa ? 'مورد آشکار و مهمی در ساختار اسلایدها پیدا نشد. پیش‌نمایش و خروجی نهایی را نیز بررسی کنید.' : 'No obvious structural issues were found. Review the preview and final exports as well.')
          : ListView.separated(
              shrinkWrap: true,
              itemCount: findings.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (BuildContext context, int index) => ListTile(
                dense: true,
                leading: Icon(Icons.info_outline_rounded, color: Theme.of(context).colorScheme.primary),
                title: Text(findings[index], style: Theme.of(context).textTheme.bodyMedium),
              ),
            ),
      )),
      actions: <Widget>[TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(fa ? 'بستن' : 'Close'))],
    ),
  );
}

void _showHiddenSlides(BuildContext context, AppController c) {
  final List<int> indices = <int>[];
  for (int i = 0; i < c.document.slides.length; i++) {
    if (c.document.slides[i].hidden) indices.add(i);
  }
  final bool fa = c.localeCode == 'fa';
  showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) => AlertDialog(
      title: Text(fa ? 'اسلایدهای پنهان' : 'Hidden slides'),
      content: SizedBox(width: math.max(240.0, math.min(440.0, MediaQuery.sizeOf(context).width - 48)), child: indices.isEmpty
        ? Text(fa ? 'اسلاید پنهانی وجود ندارد.' : 'There are no hidden slides.')
        : ListView.builder(shrinkWrap: true, itemCount: indices.length, itemBuilder: (BuildContext context, int index) {
            final int slideIndex = indices[index];
            final SlideModel slide = c.document.slides[slideIndex];
            return ListTile(
              leading: const Icon(Icons.visibility_off_outlined),
              title: Text(slide.title.isEmpty ? (fa ? 'اسلاید بدون عنوان' : 'Untitled slide') : slide.title),
              subtitle: Text(fa ? 'اسلاید ${slideIndex + 1}' : 'Slide ${slideIndex + 1}'),
              onTap: () { c.selectSlide(slideIndex); c.toggleCurrentSlideHidden(); Navigator.pop(dialogContext); },
            );
          })),
      actions: <Widget>[TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(fa ? 'بستن' : 'Close'))],
    ),
  );
}
