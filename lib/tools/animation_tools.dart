part of '../amitar_slides.dart';

Future<void> _showCustomAnimationDurationDialog(BuildContext context, AppController controller) async {
  final bool fa = controller.localeCode == 'fa';
  final String? targetElementId = controller.selectedElementId;
  final TextEditingController input = TextEditingController(
    text: _formatAnimationSeconds(controller.selectedElement?.animationDuration ?? 3.0),
  );
  String? validationMessage;
  final double? result = await showDialog<double>(
    context: context,
    builder: (BuildContext dialogContext) => StatefulBuilder(
      builder: (BuildContext dialogContext, StateSetter setDialogState) => AlertDialog(
        title: Text(fa ? 'زمان دلخواه انیمیشن' : 'Custom animation duration'),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(fa
                ? 'پیش‌تنظیم‌های نوار ابزار از ۰ تا ۸ ثانیه با گام ۰٫۲۵ هستند. این ورودی مقدار دلخواه تا ۳۶۰۰ ثانیه را می‌پذیرد.'
                : 'Ribbon presets range from 0 to 8 seconds in 0.25-second steps. This field accepts any custom value up to 3600 seconds.'),
            const SizedBox(height: 14),
            TextField(
              controller: input,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: fa ? 'مدت‌زمان (ثانیه)' : 'Duration (seconds)',
                hintText: 'e.g. 12.375',
                errorText: validationMessage,
                suffixText: fa ? 'ثانیه' : 's',
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) {
                final double? parsed = double.tryParse(input.text.trim().replaceAll(',', '.'));
                if (parsed == null || !parsed.isFinite || parsed < 0 || parsed > 3600) {
                  setDialogState(() => validationMessage = fa
                      ? 'عدد معتبر بین صفر تا ۳۶۰۰ وارد کنید.'
                      : 'Enter a finite value between 0 and 3600.');
                } else {
                  Navigator.of(dialogContext).pop(parsed);
                }
              },
            ),
            const SizedBox(height: 8),
            Text(fa ? 'مقدارهای خارج از محدودهٔ پیش‌تنظیم‌ها نیز پشتیبانی می‌شوند.' : 'Values outside the preset range are supported.',
              style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(color: Theme.of(dialogContext).colorScheme.onSurfaceVariant)),
          ]),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(fa ? 'انصراف' : 'Cancel')),
          FilledButton.icon(
            onPressed: () {
              final double? parsed = double.tryParse(input.text.trim().replaceAll(',', '.'));
              if (parsed == null || !parsed.isFinite || parsed < 0 || parsed > 3600) {
                setDialogState(() => validationMessage = fa
                    ? 'عدد معتبر بین صفر تا ۳۶۰۰ وارد کنید.'
                    : 'Enter a finite value between 0 and 3600.');
                return;
              }
              Navigator.of(dialogContext).pop(parsed);
            },
            icon: const Icon(Icons.check_rounded),
            label: Text(fa ? 'اعمال' : 'Apply'),
          ),
        ],
      ),
    ),
  );
  input.dispose();
  if (result != null && targetElementId != null && controller.selectedElementId == targetElementId && controller.hasEditableSelection) {
    controller.setSelectedAnimationDuration(result);
  } else if (result != null && context.mounted) {
    controller.reportMessage(
      fa ? 'عنصر انتخاب‌شده تغییر کرده است؛ زمان اعمال نشد.' : 'The selected object changed; the duration was not applied.',
    );
  }
}


Widget buildAnimationTools(BuildContext context, AppController c) => RibbonPanel(
  isPersian: c.localeCode == 'fa',
  touchMode: c.touchMode,
  groups: <RibbonGroupData>[
    RibbonGroupData(titleFa: 'ورود و نمایش عنصر', titleEn: 'Object entrance', commands: <RibbonCommand>[
      RibbonCommand(icon: Icons.not_interested_rounded, labelFa: 'بدون', labelEn: 'None', selected: c.selectedElement?.animation == 'none', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('none')),
      RibbonCommand(icon: Icons.opacity_rounded, labelFa: 'محو', labelEn: 'Fade', selected: c.selectedElement?.animation == 'fade', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('fade')),
      RibbonCommand(icon: Icons.swipe_rounded, labelFa: 'لغزش', labelEn: 'Slide', selected: c.selectedElement?.animation == 'slide', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('slide')),
      RibbonCommand(icon: Icons.zoom_in_rounded, labelFa: 'زوم', labelEn: 'Zoom', selected: c.selectedElement?.animation == 'zoom', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('zoom')),
      RibbonCommand(icon: Icons.blur_on_rounded, labelFa: 'محو تدریجی', labelEn: 'Blur', selected: c.selectedElement?.animation == 'blur', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('blur')),
      RibbonCommand(icon: Icons.south_rounded, labelFa: 'سقوط', labelEn: 'Drop', selected: c.selectedElement?.animation == 'drop', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('drop')),
    ]),
    RibbonGroupData(titleFa: 'مدت انیمیشن (ثانیه)', titleEn: 'Animation duration (seconds)', commands: <RibbonCommand>[
      RibbonCommand(
        icon: Icons.edit_outlined,
        labelFa: 'زمان دلخواه',
        labelEn: 'Custom duration',
        samplePreview: '✎',
        sampleFontSize: 14,
        iconOnly: true,
        enabled: c.hasEditableSelection,
        onPressed: () => unawaited(_showCustomAnimationDurationDialog(context, c)),
      ),
      for (final double seconds in amitarAnimationDurationPresets)
        RibbonCommand(
          icon: Icons.timer_outlined,
          labelFa: '${_formatAnimationSeconds(seconds)} ثانیه',
          labelEn: '${_formatAnimationSeconds(seconds)} seconds',
          samplePreview: _formatAnimationSeconds(seconds),
          sampleFontSize: 12.5,
          iconOnly: true,
          selected: ((c.selectedElement?.animationDuration ?? 3.0) - seconds).abs() < .001,
          enabled: c.hasEditableSelection,
          onPressed: () => c.setSelectedAnimationDuration(seconds),
        ),
    ]),
    RibbonGroupData(titleFa: 'حرکت و جلوه', titleEn: 'Motion and effects', commands: <RibbonCommand>[
      RibbonCommand(icon: Icons.favorite_rounded, labelFa: 'تپش', labelEn: 'Pulse', selected: c.selectedElement?.animation == 'pulse', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('pulse')),
      RibbonCommand(icon: Icons.rotate_right_rounded, labelFa: 'چرخش', labelEn: 'Rotate', selected: c.selectedElement?.animation == 'rotate', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('rotate')),
      RibbonCommand(icon: Icons.sports_handball_rounded, labelFa: 'جهش', labelEn: 'Bounce', selected: c.selectedElement?.animation == 'bounce', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('bounce')),
      RibbonCommand(icon: Icons.wb_sunny_rounded, labelFa: 'درخشش', labelEn: 'Glow', selected: c.selectedElement?.animation == 'glow', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('glow')),
      RibbonCommand(icon: Icons.air_rounded, labelFa: 'شناور', labelEn: 'Float', selected: c.selectedElement?.animation == 'float', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('float')),
      RibbonCommand(icon: Icons.auto_awesome_rounded, labelFa: 'الاستیک', labelEn: 'Elastic', selected: c.selectedElement?.animation == 'elastic', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('elastic')),
      RibbonCommand(icon: Icons.west_rounded, labelFa: 'پاک‌شونده', labelEn: 'Wipe', selected: c.selectedElement?.animation == 'wipe', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('wipe')),
      RibbonCommand(icon: Icons.text_fields_rounded, labelFa: 'تایپ‌شونده', labelEn: 'Typewriter', selected: c.selectedElement?.animation == 'typewriter', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('typewriter')),
      RibbonCommand(icon: Icons.swap_horiz_rounded, labelFa: 'تاب‌خوردن', labelEn: 'Swing', selected: c.selectedElement?.animation == 'swing', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('swing')),
      RibbonCommand(icon: Icons.flip_rounded, labelFa: 'وارونگی', labelEn: 'Flip', selected: c.selectedElement?.animation == 'flip', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('flip')),
      RibbonCommand(icon: Icons.open_in_full_rounded, labelFa: 'جهش نرم', labelEn: 'Pop', selected: c.selectedElement?.animation == 'pop', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('pop')),
      RibbonCommand(icon: Icons.unfold_more_rounded, labelFa: 'کشیده‌شدن', labelEn: 'Stretch', selected: c.selectedElement?.animation == 'stretch', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('stretch')),
      RibbonCommand(icon: Icons.circle_outlined, labelFa: 'آشکارشدن', labelEn: 'Reveal', selected: c.selectedElement?.animation == 'reveal', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('reveal')),
      RibbonCommand(icon: Icons.directions_run_rounded, labelFa: 'رانش', labelEn: 'Drift', selected: c.selectedElement?.animation == 'drift', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('drift')),
      RibbonCommand(icon: Icons.waves_rounded, labelFa: 'موج', labelEn: 'Wave', selected: c.selectedElement?.animation == 'wave', enabled: c.hasEditableSelection, onPressed: () => c.setSelectedAnimation('wave')),
    ]),
  ],
);
