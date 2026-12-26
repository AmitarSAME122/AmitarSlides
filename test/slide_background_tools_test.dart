import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:amitar_slides/amitar_slides.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('legacy template backplates migrate into the background layer', () {
    const SlideElement legacyBackplate = SlideElement(
      id: 'legacy-slide-native-layout-slide-background-layer-0',
      type: 'shape',
      x: 0,
      y: 0,
      width: 1600,
      height: 900,
      fill: '#00000000',
      fillGradient: 'linear-gradient(135deg, #123456, #654321)',
    );
    final SlideModel original = SlideModel(
      id: 'legacy-slide',
      title: 'Legacy',
      background: '#FFFFFF',
      elements: <SlideElement>[legacyBackplate],
    );
    final Map<String, Object?> legacyJson = original.toJson();
    final List<Object?> rawElements = legacyJson['elements']! as List<Object?>;
    (rawElements.single! as Map<String, Object?>).remove('isBackgroundLayer');

    final SlideModel restored = SlideModel.fromJson(legacyJson);

    expect(restored.elements.single.isBackgroundLayer, isTrue);
    expect(restored.elements.single.fillGradient, contains('linear-gradient'));
  });

  test('slide background, border and radius changes persist in project JSON', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);

    const SlideElement fullBleedTemplateLayer = SlideElement(
      id: 'test-native-layout-slide-background-layer-0',
      type: 'shape',
      x: 0,
      y: 0,
      width: 1600,
      height: 900,
      fill: '#00000000',
      fillGradient: 'linear-gradient(135deg, #123456, #654321)',
      isBackgroundLayer: true,
    );
    const SlideElement decorativeWash = SlideElement(
      id: 'test-native-layout-slide-wash',
      type: 'shape',
      x: 0,
      y: 0,
      width: 1600,
      height: 900,
      fill: '#223344',
      isBackgroundLayer: true,
    );
    const SlideElement translucentWash = SlideElement(
      id: 'test-translucent-native-layout-slide-wash',
      type: 'shape',
      x: 0,
      y: 0,
      width: 1600,
      height: 900,
      fill: '#223344',
      opacity: .14,
      isBackgroundLayer: true,
    );
    const SlideElement solidTemplateBackplate = SlideElement(
      id: 'test-native-layout-slide-background-layer-solid',
      type: 'shape',
      x: 0,
      y: 0,
      width: 1600,
      height: 900,
      fill: '#AA00AA',
      isBackgroundLayer: true,
    );
    controller.currentSlide.elements
      ..add(fullBleedTemplateLayer)
      ..add(solidTemplateBackplate)
      ..add(decorativeWash)
      ..add(translucentWash);
    controller.currentSlide.backgroundImageData = 'AQID';

    controller.setCurrentBackground('#123ABC');
    controller.setCurrentSlideBorderColor('#D04A66');
    controller.setCurrentSlideBorderWidth(6);
    controller.setCurrentSlideRadius(22);

    expect(controller.currentSlide.background, '#123ABC');
    final SlideElement changedBackplate = controller.currentSlide.elements
        .singleWhere((SlideElement element) => element.id == fullBleedTemplateLayer.id);
    expect(changedBackplate.fill, '#123ABC');
    expect(changedBackplate.fillGradient, isEmpty);
    expect(changedBackplate.isBackgroundLayer, isTrue);
    expect(controller.currentSlide.elements
        .singleWhere((SlideElement element) => element.id == solidTemplateBackplate.id).fill, '#123ABC');
    expect(controller.currentSlide.elements
        .singleWhere((SlideElement element) => element.id == decorativeWash.id).fill, '#123ABC');
    expect(controller.currentSlide.elements
        .singleWhere((SlideElement element) => element.id == translucentWash.id).fill, '#223344');
    expect(controller.currentSlide.backgroundImageData, isEmpty);

    final PresentationDocument restored = PresentationDocument.fromJson(controller.document.toJson());
    final SlideModel restoredSlide = restored.slides[controller.selectedSlideIndex];
    expect(restoredSlide.canvasBorderColor, '#D04A66');
    expect(restoredSlide.canvasBorderWidth, 6);
    expect(restoredSlide.canvasRadius, 22);
    expect(restoredSlide.background, '#123ABC');
  });


  test('slide-frame styling survives applying a template and adding its next slide', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);

    controller.setCurrentSlideBorderColor('#D04A66');
    controller.setCurrentSlideBorderWidth(6);
    await controller.applyTemplate(controller.templates.first);

    expect(controller.currentSlide.canvasBorderColor, '#D04A66');
    expect(controller.currentSlide.canvasBorderWidth, 6);

    controller.addSlideFromUi();
    expect(controller.slideCount, greaterThan(1));
    expect(controller.currentSlide.canvasBorderColor, '#D04A66');
    expect(controller.currentSlide.canvasBorderWidth, 6);
  });

  testWidgets('editor grid is painted above template backplates and below editable content',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await controller.setShowGrid(true);
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const String backgroundId = 'regression-background-layer';
    const String foregroundId = 'regression-foreground-layer';
    controller.currentSlide.elements
      ..add(const SlideElement(
        id: backgroundId,
        type: 'shape',
        x: 20,
        y: 20,
        width: 140,
        height: 80,
        fill: '#DDEEFF',
        isBackgroundLayer: true,
      ))
      ..add(const SlideElement(
        id: foregroundId,
        type: 'shape',
        x: 180,
        y: 20,
        width: 140,
        height: 80,
        fill: '#EEDDEE',
      ));

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 900,
          height: 506,
          child: SlideCanvas(controller: controller),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final Stack layerStack = tester.widget<Stack>(find.byKey(
      const ValueKey<String>('slide-layer-stack'),
    ));
    int childIndex(String key) => layerStack.children.indexWhere(
      (Widget child) => child.key == ValueKey<String>(key),
    );
    final int backgroundIndex = childIndex(backgroundId);
    final int gridIndex = childIndex('canvas-grid-overlay');
    final int foregroundIndex = childIndex(foregroundId);

    expect(backgroundIndex, greaterThanOrEqualTo(0));
    expect(gridIndex, greaterThan(backgroundIndex));
    expect(foregroundIndex, greaterThan(gridIndex));
    expect(tester.takeException(), isNull);
  });

  test('bringing a template backplate forward promotes it into the foreground layer', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    const SlideElement backplate = SlideElement(
      id: 'editable-backplate',
      type: 'shape',
      x: 0,
      y: 0,
      width: 1600,
      height: 900,
      fill: '#223344',
      isBackgroundLayer: true,
    );
    controller.currentSlide.elements.add(backplate);

    controller.moveElementLayer(backplate.id, 100000);

    final SlideElement promoted = controller.currentSlide.elements
        .singleWhere((SlideElement element) => element.id == backplate.id);
    expect(promoted.isBackgroundLayer, isFalse);
    expect(promoted.zIndex, greaterThan(backplate.zIndex));
  });
}
