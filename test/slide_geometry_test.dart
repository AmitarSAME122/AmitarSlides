import 'dart:math' as math;
import 'dart:convert';

import 'package:amitar_slides/amitar_slides.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('vertical up-down arrow inserts into the Persian starter slide', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.document = PresentationDocument.starter(isPersian: true);
    controller.selectedSlideIndex = 0;
    final int before = controller.currentSlide.elements.length;

    controller.addShapeElement('upDownArrow');

    expect(controller.currentSlide.elements, hasLength(before + 1));
    expect(controller.selectedElement?.shape, 'upDownArrow');
    expect(controller.selectedElement?.visible, isTrue);
  });

  test('new text, cards and tables inherit explicit RTL and start at the right edge on Persian slides', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.document = PresentationDocument.starter(isPersian: true);

    controller.addTextElement();
    final SlideElement text = controller.selectedElement!;
    expect(text.direction, 'rtl');
    expect(text.x, greaterThan(0));
    expect(text.x + text.width, closeTo(controller.document.width - 70, .001));

    controller.addShapeElement('rectangle');
    final SlideElement shape = controller.selectedElement!;
    expect(shape.x + shape.width, closeTo(controller.document.width - 70, .001));

    controller.addCardElement();
    final SlideElement card = controller.selectedElement!;
    expect(card.direction, 'rtl');
    expect(card.x + card.width, closeTo(controller.document.width - 70, .001));

    controller.addTableElement();
    final SlideElement table = controller.selectedElement!;
    expect(table.direction, 'rtl');
    expect(table.x + table.width, closeTo(controller.document.width - 70, .001));
  });

  test('new text, cards and tables inherit explicit LTR on English slides', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.document = PresentationDocument.starter(isPersian: false);

    controller.addTextElement();
    expect(controller.selectedElement!.direction, 'ltr');
    expect(controller.selectedElement!.x, 70);
    controller.addCardElement();
    expect(controller.selectedElement!.direction, 'ltr');
    expect(controller.selectedElement!.x, 70);
    controller.addTableElement();
    expect(controller.selectedElement!.direction, 'ltr');
    expect(controller.selectedElement!.x, 70);
  });

  test('changing slide aspect ratio keeps every element inside the new slide bounds', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);

    controller.currentSlide.elements
      ..clear()
      ..addAll(<SlideElement>[
        const SlideElement(id: 'near-right-bottom', type: 'shape', x: 1510, y: 845, width: 420, height: 280, shape: 'rectangle'),
        const SlideElement(id: 'oversized', type: 'card', x: -40, y: -25, width: 2200, height: 1400, shape: 'cloud'),
        const SlideElement(id: 'middle', type: 'text', x: 600, y: 360, width: 420, height: 120, text: 'Aspect ratio'),
      ]);

    for (final bool widescreen in <bool>[false, true, false, true]) {
      controller.setAspectRatio(widescreen);
      final double width = controller.document.width;
      final double height = controller.document.height;
      expect(width, widescreen ? 1600 : 1200);
      expect(height, 900);
      for (final SlideElement element in controller.currentSlide.elements) {
        expect(element.x, greaterThanOrEqualTo(0), reason: '${element.id} left edge');
        expect(element.y, greaterThanOrEqualTo(0), reason: '${element.id} top edge');
        expect(element.width, greaterThan(0), reason: '${element.id} width');
        expect(element.height, greaterThan(0), reason: '${element.id} height');
        expect(element.x + element.width, lessThanOrEqualTo(width + .001), reason: '${element.id} right edge');
        expect(element.y + element.height, lessThanOrEqualTo(height + .001), reason: '${element.id} bottom edge');
      }
    }
  });

  test('16:9 to 4:3 and back uses inverse canvas scaling without cumulative shrinkage', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.currentSlide.elements
      ..clear()
      ..addAll(<SlideElement>[
        const SlideElement(id: 'proportion', type: 'shape', x: 600, y: 320, width: 420, height: 120, fontSize: 28, shape: 'rectangle'),
        const SlideElement(id: 'rotated-edge', type: 'shape', x: 1510, y: 820, width: 220, height: 120, rotation: 38, shape: 'diamond'),
      ]);
    final SlideElement before = controller.currentSlide.elements.first;
    final Map<String, double> originalGeometry = <String, double>{
      'x': before.x,
      'y': before.y,
      'width': before.width,
      'height': before.height,
      'fontSize': before.fontSize,
    };

    controller.setAspectRatio(false);
    final SlideElement after = controller.currentSlide.elements.first;
    expect(controller.document.width, 1200);
    expect(controller.document.height, 900);
    expect(after.x, closeTo(originalGeometry['x']! * .75, .001));
    expect(after.width, closeTo(originalGeometry['width']! * .75, .001));
    expect(after.y, closeTo(originalGeometry['y']!, .001));
    expect(after.height, closeTo(originalGeometry['height']!, .001));
    expect(after.fontSize, originalGeometry['fontSize']);

    final SlideElement rotated = controller.currentSlide.elements.last;
    final double angle = rotated.rotation * math.pi / 180;
    final double boundsWidth = (rotated.width * math.cos(angle).abs()) + (rotated.height * math.sin(angle).abs());
    final double boundsHeight = (rotated.width * math.sin(angle).abs()) + (rotated.height * math.cos(angle).abs());
    final double centerX = rotated.x + rotated.width / 2;
    final double centerY = rotated.y + rotated.height / 2;
    expect(centerX - boundsWidth / 2, greaterThanOrEqualTo(-.001));
    expect(centerY - boundsHeight / 2, greaterThanOrEqualTo(-.001));
    expect(centerX + boundsWidth / 2, lessThanOrEqualTo(controller.document.width + .001));
    expect(centerY + boundsHeight / 2, lessThanOrEqualTo(controller.document.height + .001));

    controller.setAspectRatio(true);
    final SlideElement restored = controller.currentSlide.elements.first;
    expect(controller.document.width, 1600);
    expect(controller.document.height, 900);
    expect(restored.x, closeTo(originalGeometry['x']!, .001));
    expect(restored.y, closeTo(originalGeometry['y']!, .001));
    expect(restored.width, closeTo(originalGeometry['width']!, .001));
    expect(restored.height, closeTo(originalGeometry['height']!, .001));
    expect(restored.fontSize, originalGeometry['fontSize']);
  });

  testWidgets('the visible canvas expands and contracts with the selected document ratio',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.localeCode = 'en';
    await tester.binding.setSurfaceSize(const Size(1240, 940));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          // SlideCanvas reserves a two-pixel inset on desktop. A 1202×904
          // viewport leaves an exact 1200×902 usable area for both presets.
          child: SizedBox(
            width: 1202,
            height: 904,
            child: SlideCanvas(controller: controller),
          ),
        ),
      ),
    ));
    await tester.pump();

    Size canvasSize = tester.getSize(find.byKey(const ValueKey<String>('slide-canvas-content')));
    expect(canvasSize.width, closeTo(1200, .1));
    expect(canvasSize.height, closeTo(675, .1));

    controller.setAspectRatio(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    canvasSize = tester.getSize(find.byKey(const ValueKey<String>('slide-canvas-content')));
    expect(controller.document.width, 1200);
    expect(controller.document.height, 900);
    expect(canvasSize.width, closeTo(1200, .1));
    expect(canvasSize.height, closeTo(900, .1));

    controller.setAspectRatio(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    canvasSize = tester.getSize(find.byKey(const ValueKey<String>('slide-canvas-content')));
    expect(controller.document.width, 1600);
    expect(controller.document.height, 900);
    expect(canvasSize.width, closeTo(1200, .1));
    expect(canvasSize.height, closeTo(675, .1));
    expect(tester.takeException(), isNull);
  });

  test('aspect-ratio change participates in document undo and redo', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.currentSlide.elements
      ..clear()
      ..add(const SlideElement(
        id: 'ratio-history-probe',
        type: 'shape',
        x: 400,
        y: 240,
        width: 300,
        height: 100,
        shape: 'rectangle',
      ));

    controller.setAspectRatio(false);
    expect(controller.document.width, 1200);
    expect(controller.currentSlide.elements.first.width, 225);
    expect(controller.canUndo, isTrue);

    controller.undo();
    expect(controller.document.width, 1600);
    expect(controller.document.height, 900);
    expect(controller.currentSlide.elements.first.x, 400);
    expect(controller.currentSlide.elements.first.width, 300);

    controller.redo();
    expect(controller.document.width, 1200);
    expect(controller.document.height, 900);
    expect(controller.currentSlide.elements.first.x, 300);
    expect(controller.currentSlide.elements.first.width, 225);
  });

  test('ratio conversion updates all slides but leaves the immutable template catalog untouched', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);

    final String templateBefore = jsonEncode(
      controller.templates.map((TemplateDefinition item) => item.measuredLayouts).toList(),
    );
    for (final SlideModel slide in controller.document.slides) {
      slide.elements.add(SlideElement(
        id: 'ratio-probe-${slide.id}',
        type: 'shape',
        x: 600,
        y: 300,
        width: 200,
        height: 100,
        shape: 'rectangle',
      ));
    }
    final String originalBorderColor = controller.document.slides.first.canvasBorderColor;
    final double originalBorderWidth = controller.document.slides.first.canvasBorderWidth;

    controller.setAspectRatio(false);
    expect(controller.document.slides, isNotEmpty);
    for (final SlideModel slide in controller.document.slides) {
      final SlideElement probe = slide.elements.firstWhere(
        (SlideElement element) => element.id == 'ratio-probe-${slide.id}',
      );
      expect(probe.x, closeTo(450, .001));
      expect(probe.y, closeTo(300, .001));
      expect(probe.width, closeTo(150, .001));
      expect(probe.height, closeTo(100, .001));
    }
    expect(controller.document.slides.first.canvasBorderColor, originalBorderColor);
    expect(controller.document.slides.first.canvasBorderWidth, originalBorderWidth);
    expect(jsonEncode(controller.templates.map((TemplateDefinition item) => item.measuredLayouts).toList()), templateBefore);

    controller.setAspectRatio(true);
    for (final SlideModel slide in controller.document.slides) {
      final SlideElement probe = slide.elements.firstWhere(
        (SlideElement element) => element.id == 'ratio-probe-${slide.id}',
      );
      expect(probe.x, closeTo(600, .001));
      expect(probe.y, closeTo(300, .001));
      expect(probe.width, closeTo(200, .001));
      expect(probe.height, closeTo(100, .001));
    }
  });

  test('fifty card commands create distinct structural layouts with editable content and opacity', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);

    const List<String> styles = <String>[
      'classic', 'topAccent', 'sideStart', 'sideEnd', 'headerBand', 'footerBand',
      'splitPanel', 'quotePanel', 'badgeCorner', 'stepCard', 'metricCard', 'metricSplit',
      'iconBadge', 'iconPanel', 'outlineCard', 'doubleOutline', 'insetPanel', 'cornerRibbon',
      'titleRule', 'pillHeader', 'timelineCard', 'featureCard', 'compareCard', 'highlightCard',
      'minimalCard', 'softPanel', 'layeredCard', 'labelRail', 'bottomRule', 'stackedCard',
      'plainCard', 'roundedCard', 'letterCard', 'scrollCard', 'titleCard', 'sidebarCard',
      'twoColumnCard', 'twoRowCard', 'newspaperCard', 'ticketCard', 'tabbedCard', 'foldedCard',
      'frameCard', 'quoteLargeCard', 'timelineRailCard', 'statsGridCard', 'mediaCard',
      'noteCard', 'checklistCard', 'bannerCard',
    ];
    final Set<String> created = <String>{};
    for (final String style in styles) {
      controller.addCardElement(style);
      final SlideElement? card = controller.selectedElement;
      expect(card, isNotNull);
      expect(card!.type, 'card');
      expect(card.shape, style);
      expect(card.shape, isNot(anyOf('speechBubble', 'cloud', 'hexagon', 'chevron')));
      expect(card.text, contains('\n'), reason: 'A card must contain separately editable title and body text.');
      controller.updateSelected((SlideElement value) => value.copyWith(opacity: .42, text: 'Title $style\nBody $style'));
      expect(controller.selectedElement!.opacity, closeTo(.42, .0001));
      expect(controller.selectedElement!.text, 'Title $style\nBody $style');
      created.add(card.shape);
    }
    expect(created, hasLength(50));
  });


  test('all one hundred vector catalogue IDs can be inserted as slide elements', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    const List<String> shapes = <String>[
      'rectangle','roundedRectangle','circle','ellipse','triangle','diamond','pentagon','hexagon','heptagon','octagon',
      'decagon','dodecagon','star4','star','star6','star8','star12','star16','heart','teardrop',
      'arrow','leftArrow','upArrow','downArrow','leftRightArrow','upDownArrow','quadArrow','bentArrow','uTurnArrow','chevron',
      'speechBubble','callout','cloud','cloudCallout','parallelogram','trapezoid','cross','plus','rightAngle','line',
      'cube','cylinder','can','wave','doubleWave','arc','leftBrace','rightBrace','leftBracket','rightBracket',
      'rightTriangle','isoscelesTriangle','parallelogramWide','trapezoidWide','hexagonFlat','octagonFlat','pentagonFlat','diamondTall','kite','shield',
      'homePlate','notchedRectangle','snipRoundRectangle','frame','plaque','donut','pie','pieWedge','moon','sun',
      'lightningBolt','smileyFace','noSymbol','irregularSeal1','irregularSeal2','leftChevron','rightChevron','upChevron','downChevron','doubleChevron',
      'notchedRightArrow','stripedRightArrow','circularArrow','leftCircularArrow','leftRightRibbon','ribbon','notchedPentagon','downArrowCallout','upArrowCallout','rectCallout',
      'wedgeRectCallout','wedgeRoundRectCallout','wedgeEllipseCallout','leftRightCallout','bracketPair','bracePair','leftRightBracket','leftRightBrace','arcUp','arcDown',
    ];
    expect(shapes, hasLength(100));
    for (final String shape in shapes) {
      final int before = controller.currentSlide.elements.length;
      controller.addShapeElement(shape);
      expect(controller.currentSlide.elements, hasLength(before + 1), reason: 'Shape $shape was not inserted.');
      expect(controller.selectedElement?.shape, shape, reason: 'Shape $shape was not selected after insertion.');
    }
  });

  test('animation duration accepts both preset ranges and custom values', () {
    expect(normalizeAnimationDuration(null), 3.0);
    expect(normalizeAnimationDuration(.5), .5);
    expect(normalizeAnimationDuration(3), 3.0);
    expect(normalizeAnimationDuration(5), 5.0);
    expect(normalizeAnimationDuration(0), 0.0);
    expect(normalizeAnimationDuration(8), 8.0);
    expect(normalizeAnimationDuration(8.25), 8.25);
    expect(normalizeAnimationDuration(12.375), 12.375);
    expect(normalizeAnimationDuration(-1), 0.0);
    expect(normalizeAnimationDuration(5000), 3600.0);
    expect(amitarAnimationDurationPresets, hasLength(33));
    expect(amitarAnimationDurationPresets.first, 0.0);
    expect(amitarAnimationDurationPresets.last, 8.0);
    for (int index = 1; index < amitarAnimationDurationPresets.length; index++) {
      expect(amitarAnimationDurationPresets[index] - amitarAnimationDurationPresets[index - 1], .25);
    }
    expect(amitarInspectorAnimationDurationPresets, hasLength(33));
    expect(amitarInspectorAnimationDurationPresets.first, 0.0);
    expect(amitarInspectorAnimationDurationPresets.last, 8.0);
    for (int i = 1; i < amitarInspectorAnimationDurationPresets.length; i++) {
      expect(amitarInspectorAnimationDurationPresets[i] - amitarInspectorAnimationDurationPresets[i - 1], .25);
    }
  });

  testWidgets('canvas clips portrait and landscape slide ratios to its bounded viewport', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.currentSlide.elements
      ..clear()
      ..add(const SlideElement(id: 'canvas-edge', type: 'shape', x: 1500, y: 840, width: 90, height: 55, shape: 'roundedRectangle'));

    for (final bool widescreen in <bool>[false, true, false]) {
      controller.setAspectRatio(widescreen);
      await tester.binding.setSurfaceSize(const Size(380, 280));
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Column(
              children: <Widget>[
                const SizedBox(height: 32),
                Expanded(child: Center(child: SlideCanvas(controller: controller))),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });
  testWidgets('canvas grid remains visible in compact dock-sized view on dark and light slide backgrounds', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(480, 340));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    bool hasGridPainter() => find.byWidgetPredicate(
      (Widget widget) => widget is CustomPaint && widget.painter?.runtimeType.toString() == '_GridPainter',
    ).evaluate().isNotEmpty;

    expect(controller.showGrid, isFalse, reason: 'The canvas grid is off by default.');
    await controller.setShowGrid(true);
    controller.setCurrentBackground('#101A31');
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox.expand(
      child: SlideCanvas(controller: controller),
    ))));
    await tester.pumpAndSettle();
    expect(hasGridPainter(), isTrue, reason: 'The grid must render in the compact dock viewport on dark backgrounds.');

    controller.setCurrentBackground('#FFFFFF');
    await tester.pumpAndSettle();
    expect(hasGridPainter(), isTrue, reason: 'The grid must remain enabled on light backgrounds too.');

    await controller.setShowGrid(false);
    await tester.pumpAndSettle();
    expect(hasGridPainter(), isFalse, reason: 'The grid toggle must remove its overlay without changing the slide background.');
    expect(tester.takeException(), isNull);
  });

  testWidgets('View ribbon grid command repaints the canvas immediately', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.localeCode = 'en';
    await controller.setShowGrid(false);
    await tester.binding.setSurfaceSize(const Size(1500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Column(children: <Widget>[
      SizedBox(height: 180, child: Builder(builder: (BuildContext context) => buildViewTools(context, controller))),
      Expanded(child: SlideCanvas(controller: controller)),
    ]))));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('canvas-grid-overlay')), findsNothing);
    await tester.tap(find.byTooltip('Grid'));
    await tester.pump();
    expect(controller.showGrid, isTrue);
    expect(find.byKey(const ValueKey<String>('canvas-grid-overlay')), findsOneWidget);
    await tester.tap(find.byTooltip('Grid'));
    await tester.pump();
    expect(controller.showGrid, isFalse);
    expect(find.byKey(const ValueKey<String>('canvas-grid-overlay')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fullscreen canvas remains inside the viewport after repeated aspect-ratio changes', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(840, 620));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(home: CanvasFocusPage(controller: controller)));
    await tester.pumpAndSettle();

    for (final bool widescreen in <bool>[false, true, false, true]) {
      controller.setAspectRatio(widescreen);
      await tester.pumpAndSettle();
      final Finder canvas = find.byKey(const ValueKey<String>('fullscreen-slide-canvas'));
      expect(canvas, findsOneWidget);
      final Rect canvasRect = tester.getRect(canvas);
      final Finder slideContent = find.byKey(const ValueKey<String>('slide-canvas-content'));
      expect(slideContent, findsOneWidget);
      final Rect slideRect = tester.getRect(slideContent);
      expect((slideRect.center.dx - canvasRect.center.dx).abs(), lessThanOrEqualTo(1.5), reason: 'The slide must remain horizontally centered inside the complete canvas viewport.');
      expect((slideRect.center.dy - canvasRect.center.dy).abs(), lessThanOrEqualTo(1.5), reason: 'The slide must remain vertically centered inside the complete canvas viewport.');
      expect(canvasRect.left, greaterThanOrEqualTo(11.0));
      expect(canvasRect.top, greaterThanOrEqualTo(63.0));
      expect(canvasRect.right, lessThanOrEqualTo(829.0));
      expect(canvasRect.bottom, lessThanOrEqualTo(575.0));
      expect(tester.takeException(), isNull);
    }
  });

}
