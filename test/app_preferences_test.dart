import 'package:amitar_slides/amitar_slides.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('interaction, canvas and appearance preferences persist and restore', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    final String initialSlidePalette = controller.document.paletteId;
    expect(controller.showGrid, isFalse, reason: 'New installations must start with the canvas grid hidden.');
    expect(controller.ribbonExpanded, isTrue);
    await controller.setPalette('rose');
    expect(controller.paletteId, 'rose');
    expect(controller.document.paletteId, initialSlidePalette, reason: 'Application chrome palette must not restyle the slide document.');
    await controller.setLayersPanelExpanded(false);
    await controller.setInterfaceDensity('touch');
    await controller.setShowShortcutHints(false);
    await controller.setHapticsEnabled(false);
    await controller.setGlassEffectsEnabled(false);
    await controller.setHighContrast(true);
    await controller.setCanvasZoom(2.25);
    await controller.setDefaultTransitionDuration(1.5);
    controller.dispose();

    final AppController restored = await AppController.create();
    addTearDown(restored.dispose);
    expect(restored.interfaceDensity, 'touch');
    expect(restored.touchMode, isTrue);
    expect(restored.showShortcutHints, isFalse);
    expect(restored.hapticsEnabled, isFalse);
    expect(restored.glassEffectsEnabled, isFalse);
    expect(restored.highContrast, isTrue);
    expect(restored.canvasZoom, 2.25);
    expect(restored.defaultTransitionDuration, 1.5);
    expect(restored.paletteId, 'rose');
    expect(restored.layersPanelExpanded, isFalse);
    expect(restored.document.paletteId, isNot('rose'), reason: 'Restoring app theme must not overwrite the presentation palette.');
  });

  test('canvas grid defaults off and ribbon expansion preference persists', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{'amitar.showGrid': true});
    final AppController controller = await AppController.create();
    expect(controller.showGrid, isFalse, reason: 'The old always-on grid default must not migrate into the new default.');
    expect(controller.ribbonExpanded, isTrue);

    await controller.setShowGrid(true);
    await controller.setRibbonExpanded(false);
    controller.dispose();

    final AppController restored = await AppController.create();
    addTearDown(restored.dispose);
    expect(restored.showGrid, isTrue, reason: 'An explicit user choice must persist.');
    expect(restored.ribbonExpanded, isFalse, reason: 'The collapsed ribbon state must persist.');
    await restored.resetPreferences();
    expect(restored.showGrid, isFalse);
    expect(restored.ribbonExpanded, isTrue);
  });

  test('switching interface language never changes document language or new-slide content locale', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    expect(controller.document.locale, 'fa');
    await controller.toggleLocale();
    expect(controller.localeCode, 'en');
    expect(controller.document.locale, 'fa');
    await controller.addSlide();
    expect(controller.currentSlide.title, startsWith('اسلاید'));
    controller.addTextElement();
    expect(controller.selectedElement?.text, 'متن جدید');
    expect(controller.selectedElement?.fontFamily, 'AmitarArabic');
  });

  test('canvas zoom is bounded and density values are validated', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);

    await controller.setCanvasZoom(9);
    expect(controller.canvasZoom, 3.0);
    await controller.setCanvasZoom(-2);
    expect(controller.canvasZoom, .5);
    await controller.setInterfaceDensity('unknown');
    expect(controller.interfaceDensity, 'comfortable');
  });

  test('new slides inherit the persisted default transition duration and reset restores the default', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await controller.setDefaultTransitionDuration(2.4);
    expect(controller.defaultTransitionDuration, 2.5, reason: 'New-slide defaults use half-second steps.');
    final int slideCountBeforeAdd = controller.slideCount;
    await controller.addSlide();
    expect(controller.slideCount, slideCountBeforeAdd + 1, reason: 'Add Slide must always insert a slide even if the current template layout is unavailable.');
    expect(controller.currentSlide.transitionDuration, 2.5);
    await controller.setDefaultTransitionDuration(9);
    expect(controller.defaultTransitionDuration, 5.0, reason: 'The setting is bounded to five seconds.');
    await controller.resetPreferences();
    expect(controller.defaultTransitionDuration, 3.0);
  });

  test('new-slide transition duration uses 0.5-second steps from 0.5 to 5 with a 3-second default', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    expect(controller.defaultTransitionDuration, 3.0);
    for (int step = 1; step <= 10; step++) {
      final double seconds = step * 0.5;
      await controller.setDefaultTransitionDuration(seconds);
      expect(controller.defaultTransitionDuration, seconds);
    }
    await controller.setDefaultTransitionDuration(0.74);
    expect(controller.defaultTransitionDuration, 0.5);
    await controller.setDefaultTransitionDuration(4.76);
    expect(controller.defaultTransitionDuration, 5.0);
    await controller.setDefaultTransitionDuration(-4);
    expect(controller.defaultTransitionDuration, 0.5);
  });

  test('invalid saved transition preset falls back to the safe default', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{'amitar.defaultTransitionDurationMs': 1377});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    expect(controller.defaultTransitionDuration, 3.0);
  });

  test('presentation review filters image and content findings independently', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.localeCode = 'en';
    controller.currentSlide.elements
      ..clear()
      ..addAll(<SlideElement>[
        const SlideElement(id: 'missing-image', type: 'image', x: 10, y: 10, width: 100, height: 100),
        const SlideElement(id: 'empty-copy', type: 'text', x: 150, y: 10, width: 200, height: 70, text: ''),
      ]);
    expect(controller.auditPresentation(scope: 'images').join(' '), contains('image'));
    expect(controller.auditPresentation(scope: 'images').join(' '), isNot(contains('empty text')));
    expect(controller.auditPresentation(scope: 'content').join(' '), contains('empty text'));
    expect(controller.auditPresentation(scope: 'content').join(' '), isNot(contains('no embedded image')));
  });

  test('theme density and acrylic settings are applied to app theme', () {
    final ThemeData compact = AppTheme.build(
      'rose',
      Brightness.dark,
      isPersian: true,
      interfaceDensity: 'compact',
      glassEnabled: false,
      highContrast: true,
    );
    expect(compact.visualDensity, VisualDensity.compact);
    final AppVisualPreferences? visual = compact.extension<AppVisualPreferences>();
    expect(visual?.glassEnabled, isFalse);
    expect(visual?.highContrast, isTrue);
    expect(compact.textTheme.bodyMedium?.fontFamily, 'AmitarArabic');
  });
}
