part of '../amitar_slides.dart';

Widget buildViewTools(BuildContext context, AppController c) => RibbonPanel(
  isPersian: c.localeCode == 'fa',
  touchMode: c.touchMode,
  groups: <RibbonGroupData>[
    RibbonGroupData(titleFa: 'بزرگ‌نمایی', titleEn: 'Zoom', commands: <RibbonCommand>[
      RibbonCommand(icon: Icons.remove_rounded, labelFa: 'کوچک‌نمایی', labelEn: 'Zoom out', enabled: c.canvasZoom > .5, onPressed: () => c.setCanvasZoom(c.canvasZoom - .1)),
      RibbonCommand(icon: Icons.add_rounded, labelFa: 'بزرگ‌نمایی', labelEn: 'Zoom in', enabled: c.canvasZoom < 3, onPressed: () => c.setCanvasZoom(c.canvasZoom + .1)),
      RibbonCommand(icon: Icons.fit_screen_rounded, labelFa: 'تناسب با بوم', labelEn: 'Fit canvas', selected: (c.canvasZoom - 1).abs() < .01, onPressed: () => c.setCanvasZoom(1)),
    ]),
    RibbonGroupData(titleFa: 'راهنمای بوم', titleEn: 'Canvas guides', commands: <RibbonCommand>[
      RibbonCommand(icon: Icons.grid_on_rounded, labelFa: 'شبکه', labelEn: 'Grid', selected: c.showGrid, onPressed: c.toggleGridFromUi),
      RibbonCommand(icon: Icons.center_focus_strong_rounded, labelFa: 'چفت‌شدن', labelEn: 'Snap to grid', selected: c.snapToGrid, onPressed: c.toggleSnapToGridFromUi),
      RibbonCommand(icon: Icons.layers_outlined, labelFa: 'لایه‌ها', labelEn: 'Layers', selected: c.layersPanelExpanded, onPressed: () => c.setLayersPanelExpanded(!c.layersPanelExpanded)),
    ]),
    RibbonGroupData(titleFa: 'میانبرهای دید', titleEn: 'View presets', commands: <RibbonCommand>[
      for (final double percent in <double>[.5, .75, 1, 1.25, 1.5, 2])
        RibbonCommand(icon: Icons.zoom_in_map_rounded, labelFa: '${(percent * 100).round()}٪', labelEn: '${(percent * 100).round()}%', selected: (c.canvasZoom - percent).abs() < .01, onPressed: () => c.setCanvasZoom(percent)),
      RibbonCommand(icon: Icons.fullscreen_rounded, labelFa: 'تمام‌صفحهٔ بوم', labelEn: 'Canvas fullscreen', onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => CanvasFocusPage(controller: c)))),
    ]),
  ],
);
