part of '../amitar_slides.dart';

Widget buildTransitionsTools(BuildContext context, AppController c) {
  RibbonCommand command(String value, String fa, String en, IconData icon) => RibbonCommand(
    icon: icon,
    labelFa: fa,
    labelEn: en,
    selected: c.currentSlide.transition == value,
    onPressed: () => c.setCurrentTransition(value),
  );
  return RibbonPanel(
    isPersian: c.localeCode == 'fa',
    touchMode: c.touchMode,
    groups: <RibbonGroupData>[
      RibbonGroupData(titleFa: 'گذرهای پایه', titleEn: 'Classic transitions', commands: <RibbonCommand>[
        command('none', 'بدون', 'None', Icons.not_interested_rounded),
        command('fade', 'محو', 'Fade', Icons.opacity_rounded),
        command('slide', 'لغزش', 'Slide', Icons.swipe_rounded),
        command('push', 'هل‌دادن', 'Push', Icons.arrow_forward_rounded),
        command('zoom', 'بزرگ‌نمایی', 'Zoom', Icons.zoom_in_rounded),
        command('dissolve', 'حل‌شدن', 'Dissolve', Icons.blur_on_rounded),
      ]),
      RibbonGroupData(titleFa: 'گذرهای هندسی', titleEn: 'Geometric transitions', commands: <RibbonCommand>[
        command('flip', 'وارونه', 'Flip', Icons.flip_rounded),
        command('cube', 'مکعبی', 'Cube', Icons.view_in_ar_rounded),
        command('wipe', 'پاک‌کننده', 'Wipe', Icons.west_rounded),
        command('reveal', 'آشکارسازی', 'Reveal', Icons.circle_outlined),
        command('cover', 'پوشش', 'Cover', Icons.crop_square_rounded),
        command('uncover', 'برداشتن پوشش', 'Uncover', Icons.layers_clear_rounded),
        command('split', 'شکافتن', 'Split', Icons.call_split_rounded),
      ]),
      RibbonGroupData(titleFa: 'گذرهای پویا', titleEn: 'Dynamic transitions', commands: <RibbonCommand>[
        command('rotate', 'چرخشی', 'Rotate', Icons.rotate_right_rounded),
        command('blur', 'محو حرکتی', 'Blur', Icons.blur_on_rounded),
        command('flash', 'فلاش', 'Flash', Icons.flash_on_rounded),
        command('glide', 'سرخوردن', 'Glide', Icons.air_rounded),
        command('drop', 'سقوط', 'Drop', Icons.south_rounded),
        command('swirl', 'مارپیچ', 'Swirl', Icons.refresh_rounded),
        command('curtain', 'پرده‌ای', 'Curtain', Icons.vertical_split_rounded),
        command('checker', 'شطرنجی', 'Checker', Icons.grid_4x4_rounded),
      ]),
      RibbonGroupData(titleFa: 'زمان‌بندی گذر', titleEn: 'Transition timing', commands: <RibbonCommand>[
        RibbonCommand(icon: Icons.hourglass_bottom_rounded, labelFa: 'آهسته', labelEn: 'Slow', selected: (c.currentSlide.transitionDuration - 2.0).abs() < .08, onPressed: () => c.setCurrentTransitionDuration(2.0)),
        RibbonCommand(icon: Icons.timer_outlined, labelFa: 'معمولی', labelEn: 'Normal', selected: (c.currentSlide.transitionDuration - .9).abs() < .08, onPressed: () => c.setCurrentTransitionDuration(.9)),
        RibbonCommand(icon: Icons.speed_rounded, labelFa: 'سریع', labelEn: 'Fast', selected: (c.currentSlide.transitionDuration - .45).abs() < .08, onPressed: () => c.setCurrentTransitionDuration(.45)),
        RibbonCommand(icon: Icons.movie_filter_rounded, labelFa: 'سینمایی', labelEn: 'Cinematic', selected: (c.currentSlide.transitionDuration - 2.8).abs() < .08, onPressed: () => c.setCurrentTransitionDuration(2.8)),
      ]),
    ],
  );
}
