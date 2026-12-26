import 'package:amitar_slides/amitar_slides.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every element type is selectable from the collapsible two-column side dock, including hidden and locked layers',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);

    final SlideModel slide = controller.currentSlide;
    slide.elements
      ..clear()
      ..addAll(<SlideElement>[
        const SlideElement(id: 'layer-text', type: 'text', x: 30, y: 30, width: 220, height: 60, text: 'Text object'),
        const SlideElement(id: 'layer-image', type: 'image', x: 60, y: 70, width: 220, height: 120),
        const SlideElement(id: 'layer-shape', type: 'shape', x: 90, y: 110, width: 220, height: 120, shape: 'star'),
        const SlideElement(id: 'layer-card', type: 'card', x: 120, y: 150, width: 220, height: 120, text: 'Card object'),
        const SlideElement(id: 'layer-table', type: 'table', x: 150, y: 190, width: 220, height: 120, text: 'A | B\n1 | 2'),
        const SlideElement(id: 'layer-icon', type: 'icon', x: 180, y: 230, width: 100, height: 100, text: '✦', visible: false, locked: true),
      ]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 860,
            child: Column(
              children: <Widget>[
                SlideLayersPanel(controller: controller),
                Expanded(child: SlideInspector(controller: controller)),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('slide-layers-grid')), findsOneWidget);
    final GridView layerGrid = tester.widget<GridView>(find.byKey(const ValueKey<String>('slide-layers-grid')));
    final SliverGridDelegateWithFixedCrossAxisCount layerDelegate = layerGrid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(layerDelegate.crossAxisCount, 2, reason: 'the layer dock must use two columns.');

    for (final SlideElement expected in slide.elements.toList()) {
      final Finder layer = find.byKey(ValueKey<String>('layer-${expected.id}'));
      expect(layer, findsOneWidget, reason: '${expected.type} must appear in the layer list.');
      await tester.ensureVisible(layer);
      await tester.tap(layer);
      await tester.pumpAndSettle();
      expect(controller.selectedElementId, expected.id);
      expect(controller.selectedElement?.type, expected.type);
      if (controller.selectedElement?.locked ?? false) {
        controller.setElementLocked(expected.id, false);
        await tester.pumpAndSettle();
        expect(controller.selectedElement?.locked, isFalse);
      }

      controller.updateSelected((SlideElement current) => current.copyWith(opacity: .72));
      expect(controller.selectedElement?.opacity, closeTo(.72, .0001));
      if (expected.type == 'icon') {
        final Finder iconContent = find.byKey(const ValueKey<String>('element-content-layer-icon'));
        expect(iconContent, findsOneWidget, reason: 'icon glyphs must expose an editable content field.');
        await tester.enterText(iconContent, '✧');
        await tester.pumpAndSettle();
        expect(controller.selectedElement?.text, '✧');
      }
    }
    await tester.tap(find.byKey(const ValueKey<String>('layers-panel-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('slide-layers-grid')), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('layers-panel-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('slide-layers-grid')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('inspector shows slide background and transition controls when no element is selected', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.selectElement(null);

    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SizedBox(width: 420, height: 900, child: SlideInspector(controller: controller))),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('slide-properties-inspector-list')), findsOneWidget);
    expect(find.text('پس‌زمینه و رنگ اسلاید'), findsOneWidget);
    expect(find.byKey(ValueKey<String>('inspector-slide-transition-${controller.currentSlide.id}-${controller.currentSlide.transition}')), findsOneWidget);
    expect(find.byKey(ValueKey<String>('inspector-slide-transition-duration-${controller.currentSlide.id}-${controller.currentSlide.transitionDuration}')), findsOneWidget);
    expect(find.text('نمایش و مدیریت اسلاید'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selected element timing uses one custom duration field without preset chips', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.currentSlide.elements.add(const SlideElement(
      id: 'inspector-duration-target', type: 'shape', x: 20, y: 20, width: 120, height: 90,
    ));
    controller.selectElement('inspector-duration-target');

    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SizedBox(width: 420, height: 900, child: SlideInspector(controller: controller))),
    ));
    await tester.pumpAndSettle();

    final Finder durationField = find.byKey(const ValueKey<String>('inspector-element-animation-duration-inspector-duration-target-3.0'));
    expect(durationField, findsOneWidget);
    expect(find.text('زمان اجرا (ثانیه)'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);
    await tester.enterText(durationField, '2.75');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(controller.selectedElement!.animationDuration, closeTo(2.75, .0001));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap selects a canvas object and a later drag moves the selected object', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.currentSlide.elements
      ..clear()
      ..add(const SlideElement(id: 'direct-selection-target', type: 'shape', x: 120, y: 100, width: 360, height: 220, shape: 'roundedRectangle', fill: '#397DEB'));
    controller.selectElement(null);
    await tester.binding.setSurfaceSize(const Size(1000, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox.expand(child: SlideCanvas(controller: controller)))));
    await tester.pumpAndSettle();
    final Finder target = find.byKey(const ValueKey<String>('direct-selection-target'));
    expect(target, findsOneWidget);
    await tester.tap(target, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(controller.selectedElementId, 'direct-selection-target', reason: 'A completed tap selects the object.');

    final double originalX = controller.selectedElement!.x;
    final TestGesture gesture = await tester.startGesture(tester.getCenter(target), kind: PointerDeviceKind.mouse);
    await gesture.moveBy(const Offset(28, 16));
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.selectedElementId, 'direct-selection-target');
    expect(controller.selectedElement!.x, isNot(originalX), reason: 'Dragging an already selected object moves the object rather than the canvas.');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the resize handle inside the object bounds responds to touch dragging', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.currentSlide.elements
      ..clear()
      ..add(const SlideElement(id: 'resize-hit-target', type: 'shape', x: 180, y: 120, width: 360, height: 220, shape: 'rectangle'));
    controller.selectElement('resize-hit-target');
    await tester.binding.setSurfaceSize(const Size(1000, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox.expand(child: SlideCanvas(controller: controller)))));
    await tester.pumpAndSettle();

    final Finder handle = find.byKey(const ValueKey<String>('element-resize-resize-hit-target'));
    expect(handle, findsOneWidget);
    final double originalWidth = controller.selectedElement!.width;
    final double originalHeight = controller.selectedElement!.height;
    final TestGesture gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump();
    await gesture.moveBy(const Offset(35, 28));
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(controller.selectedElement!.width, greaterThan(originalWidth));
    expect(controller.selectedElement!.height, greaterThan(originalHeight));
    expect(tester.takeException(), isNull);
  });

  testWidgets('repeated taps select objects and subsequent drags move only the selected object', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.currentSlide.elements
      ..clear()
      ..addAll(<SlideElement>[
        const SlideElement(id: 'repeat-a', type: 'shape', x: 80, y: 100, width: 260, height: 150, shape: 'rectangle', fill: '#397DEB'),
        const SlideElement(id: 'repeat-b', type: 'shape', x: 470, y: 100, width: 260, height: 150, shape: 'ellipse', fill: '#4D9870'),
        const SlideElement(id: 'repeat-c', type: 'shape', x: 860, y: 100, width: 260, height: 150, shape: 'diamond', fill: '#D85D91'),
      ]);
    controller.selectElement(null);
    await tester.binding.setSurfaceSize(const Size(1200, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox.expand(child: SlideCanvas(controller: controller)))));
    await tester.pumpAndSettle();

    for (final String id in <String>['repeat-a', 'repeat-b', 'repeat-c', 'repeat-a', 'repeat-c', 'repeat-b']) {
      final Finder target = find.byKey(ValueKey<String>(id));
      expect(target, findsOneWidget);
      await tester.tap(target, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(controller.selectedElementId, id, reason: 'A completed click must select the object under the pointer.');
      final Offset before = tester.getCenter(target);
      final TestGesture gesture = await tester.startGesture(before, kind: PointerDeviceKind.mouse);
      await gesture.moveBy(const Offset(10, 6));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.selectedElementId, id, reason: 'Selection must survive the subsequent object drag.');
      expect(tester.getCenter(target).dx, greaterThan(before.dx + 1), reason: 'The selected object should have moved.');
    }
    expect(tester.takeException(), isNull);
  });

  test('newly inserted elements are immediately selected and remain editable', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);

    final List<void Function()> insertions = <void Function()>[
      controller.addTextElement,
      () => controller.addShapeElement('diamond'),
      controller.addCardElement,
      controller.addTableElement,
      controller.addSymbolElement,
    ];

    for (final void Function() insert in insertions) {
      insert();
      final SlideElement? selected = controller.selectedElement;
      expect(selected, isNotNull);
      final String selectedId = selected!.id;
      final String previousText = selected.text;
      controller.updateSelected((SlideElement element) => element.copyWith(text: 'Edited $previousText', rotation: 12));
      expect(controller.selectedElementId, selectedId);
      expect(controller.selectedElement?.text, 'Edited $previousText');
      expect(controller.selectedElement?.rotation, 12);
    }
  });

  testWidgets('mouse clicks select each canvas element repeatedly without falling through to the slide background', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.currentSlide.elements
      ..clear()
      ..addAll(<SlideElement>[
        const SlideElement(id: 'mouse-target-a', type: 'shape', x: 80, y: 90, width: 300, height: 170, shape: 'rectangle', fill: '#397DEB'),
        const SlideElement(id: 'mouse-target-b', type: 'shape', x: 520, y: 90, width: 300, height: 170, shape: 'ellipse', fill: '#4D9870'),
      ]);
    await tester.binding.setSurfaceSize(const Size(1000, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox.expand(child: SlideCanvas(controller: controller)))));
    await tester.pumpAndSettle();

    for (final String id in <String>['mouse-target-a', 'mouse-target-b', 'mouse-target-a', 'mouse-target-b', 'mouse-target-a']) {
      await tester.tap(find.byKey(ValueKey<String>(id)), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(controller.selectedElementId, id, reason: 'Mouse tap must select $id and must not bubble to the background canvas.');
    }
    expect(tester.takeException(), isNull);
  });



  testWidgets('primary drag over an unselected element pans the zoomed canvas without moving or selecting the element', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.currentSlide.elements
      ..clear()
      ..add(const SlideElement(
        id: 'pan-through-unselected', type: 'shape', x: 180, y: 180,
        width: 420, height: 260, shape: 'roundedRectangle', fill: '#397DEB',
      ));
    controller.previewCanvasZoom(1.65);
    await tester.binding.setSurfaceSize(const Size(1000, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox.expand(child: SlideCanvas(controller: controller)))));
    await tester.pumpAndSettle();

    final Finder target = find.byKey(const ValueKey<String>('pan-through-unselected'));
    final Offset start = tester.getCenter(target);
    final InteractiveViewer viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer).first);
    final before = viewer.transformationController!.value.clone();
    final TestGesture drag = await tester.startGesture(start, kind: PointerDeviceKind.mouse);
    await drag.moveBy(const Offset(72, 48));
    await tester.pumpAndSettle();
    await drag.up();
    await tester.pumpAndSettle();

    expect(controller.selectedElementId, isNull, reason: 'A pan gesture must not select the object under the cursor.');
    expect(controller.currentSlide.elements.single.x, 180, reason: 'Panning the viewport must not move slide elements.');
    final after = viewer.transformationController!.value;
    final beforeTranslation = before.getTranslation();
    final afterTranslation = after.getTranslation();
    expect((afterTranslation.x - beforeTranslation.x).abs() + (afterTranslation.y - beforeTranslation.y).abs(),
      greaterThan(1), reason: 'The zoomed viewport must move when dragging over an unselected element.');
    expect(tester.takeException(), isNull);
  });


  testWidgets('middle mouse drag pans the zoomed canvas even when an object is selected', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.currentSlide.elements
      ..clear()
      ..add(const SlideElement(
        id: 'middle-pan-selected-target', type: 'shape', x: 210, y: 190,
        width: 380, height: 240, shape: 'roundedRectangle', fill: '#397DEB',
      ));
    controller.selectElement('middle-pan-selected-target');
    controller.previewCanvasZoom(1.7);
    await tester.binding.setSurfaceSize(const Size(1000, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox.expand(child: SlideCanvas(controller: controller)))));
    await tester.pumpAndSettle();

    final Finder target = find.byKey(const ValueKey<String>('middle-pan-selected-target'));
    final InteractiveViewer viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer).first);
    final Matrix4 before = viewer.transformationController!.value.clone();
    final TestGesture pan = await tester.startGesture(
      tester.getCenter(target), kind: PointerDeviceKind.mouse, buttons: kMiddleMouseButton,
    );
    await pan.moveBy(const Offset(-74, 56));
    await tester.pumpAndSettle();
    await pan.up();
    await tester.pumpAndSettle();

    final Matrix4 after = viewer.transformationController!.value;
    final double translationDelta =
        (after.storage[12] - before.storage[12]).abs() +
        (after.storage[13] - before.storage[13]).abs();
    expect(translationDelta, greaterThan(1));
    expect(controller.selectedElementId, 'middle-pan-selected-target');
    expect(controller.selectedElement!.x, 210, reason: 'Middle mouse must pan the viewport, not move the selected slide object.');
    expect(controller.selectedElement!.y, 190);
    expect(tester.takeException(), isNull);
  });

  testWidgets('zoomed slide canvas supports two-dimensional panning', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(900, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    controller.previewCanvasZoom(1.8);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox.expand(child: SlideCanvas(controller: controller)))));
    await tester.pumpAndSettle();
    final InteractiveViewer viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer).first);
    expect(viewer.panEnabled, isTrue);
    expect(viewer.scaleEnabled, isTrue);
    expect(viewer.boundaryMargin.horizontal, greaterThan(0));
    expect(viewer.boundaryMargin.vertical, greaterThan(0));
    expect(tester.getSize(find.byType(InteractiveViewer).first).width, closeTo(900, 1));
    expect(tester.getSize(find.byType(InteractiveViewer).first).height, closeTo(650, 1));
    final Offset viewportTopLeft = tester.getTopLeft(find.byType(InteractiveViewer).first);
    final TestGesture panGesture = await tester.startGesture(viewportTopLeft + const Offset(8, 8));
    await panGesture.moveBy(const Offset(55, 42));
    await tester.pumpAndSettle();
    await panGesture.up();
    await tester.pumpAndSettle();
    final translation = viewer.transformationController?.value.getTranslation();
    expect((translation?.x.abs() ?? 0) + (translation?.y.abs() ?? 0), greaterThan(0),
      reason: 'Panning must start from the full viewer viewport, including letterboxed margins.');
    expect(tester.takeException(), isNull);
  });



  test('shape and card insertions are visible, centered and topmost on every starter slide', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    final int slideCount = controller.document.slides.length;
    expect(slideCount, greaterThan(1));

    for (int slideIndex = 0; slideIndex < slideCount; slideIndex++) {
      controller.selectSlide(slideIndex);
      final SlideModel slide = controller.currentSlide;
      final int previousElementCount = slide.elements.length;
      controller.addShapeElement('diamond');
      final SlideElement shape = controller.selectedElement!;
      expect(shape.type, 'shape');
      expect(shape.visible, isTrue);
      expect(shape.locked, isFalse);
      expect(shape.zIndex, previousElementCount, reason: 'New shape must be the topmost compacted layer on slide ${slideIndex + 1}.');
      expect(slide.elements.map((SlideElement item) => item.zIndex).toSet(), hasLength(slide.elements.length),
          reason: 'All layer indices must be unique after insertion.');
      expect(shape.x, closeTo((controller.document.width - shape.width) / 2, .001));
      expect(shape.y, closeTo((controller.document.height - shape.height) / 2, .001));
      controller.removeSelected();

      final int previousCardElementCount = slide.elements.length;
      controller.addCardElement('letterCard');
      final SlideElement card = controller.selectedElement!;
      expect(card.type, 'card');
      expect(card.shape, 'letterCard');
      expect(card.visible, isTrue);
      expect(card.zIndex, previousCardElementCount, reason: 'New card must be the topmost compacted layer on slide ${slideIndex + 1}.');
      expect(card.x, closeTo((controller.document.width - card.width) / 2, .001));
      expect(card.y, closeTo((controller.document.height - card.height) / 2, .001));
      controller.removeSelected();
    }
  });

  testWidgets('shape and card ribbon selections render above existing layers on every slide', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.selectSlide(controller.document.slides.length - 1);
    final int initialCount = controller.currentSlide.elements.length;
    await tester.binding.setSurfaceSize(const Size(1500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: <Widget>[
          SizedBox(height: 170, child: Builder(builder: (BuildContext context) => buildShapeTools(context, controller))),
          Expanded(child: SlideCanvas(controller: controller)),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    final Finder rectangle = find.byTooltip('مستطیل');
    expect(rectangle, findsOneWidget);
    await tester.tap(rectangle);
    await tester.pumpAndSettle();
    final SlideElement shape = controller.selectedElement!;
    expect(controller.currentSlide.elements, hasLength(initialCount + 1));
    expect(shape.type, 'shape');
    expect(shape.shape, 'rectangle');
    expect(shape.zIndex, controller.currentSlide.elements.map((SlideElement element) => element.zIndex).reduce((int current, int next) => current > next ? current : next));
    final Finder shapeView = find.byKey(ValueKey<String>(shape.id));
    expect(shapeView, findsOneWidget, reason: 'Inserted shape must be rendered on top of existing slide objects.');
    final Finder shapePainter = find.descendant(of: shapeView, matching: find.byWidgetPredicate((Widget widget) => widget is CustomPaint && widget.painter != null));
    expect(shapePainter, findsOneWidget, reason: 'The inserted vector must have a live painter, not only a model entry.');
    expect(tester.getSize(shapePainter).width, greaterThan(0));
    expect(tester.getSize(shapePainter).height, greaterThan(0));
    final Rect canvasRect = tester.getRect(find.byType(SlideCanvas));
    expect(tester.getRect(shapeView).overlaps(canvasRect), isTrue,
        reason: 'The newly inserted shape bounds must intersect the actual visible canvas.');

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: <Widget>[
          SizedBox(height: 170, child: Builder(builder: (BuildContext context) => buildCardTools(context, controller))),
          Expanded(child: SlideCanvas(controller: controller)),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    final Finder classicCard = find.byTooltip('کلاسیک');
    expect(classicCard, findsOneWidget);
    await tester.tap(classicCard);
    await tester.pumpAndSettle();
    final SlideElement card = controller.selectedElement!;
    expect(controller.currentSlide.elements, hasLength(initialCount + 2));
    expect(card.type, 'card');
    expect(card.shape, 'classic');
    expect(card.zIndex, greaterThan(shape.zIndex));
    final Finder cardView = find.byKey(ValueKey<String>(card.id));
    expect(cardView, findsOneWidget, reason: 'Inserted card must be rendered on top of existing slide objects.');
    final Finder cardPainter = find.descendant(of: cardView, matching: find.byWidgetPredicate((Widget widget) => widget is CustomPaint && widget.painter != null));
    expect(cardPainter, findsOneWidget, reason: 'The inserted card must have a live surface painter.');
    expect(tester.getSize(cardPainter).width, greaterThan(0));
    expect(tester.getSize(cardPainter).height, greaterThan(0));
    expect(tester.getRect(cardView).overlaps(tester.getRect(find.byType(SlideCanvas))), isTrue,
        reason: 'The newly inserted card bounds must intersect the actual visible canvas.');
    expect(tester.takeException(), isNull);
  });



  testWidgets('Insert ribbon adds text, shapes, cards, tables and symbols to the live canvas', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.localeCode = 'en';
    await tester.binding.setSurfaceSize(const Size(1500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Column(children: <Widget>[
      SizedBox(height: 180, child: Builder(builder: (BuildContext context) => buildInsertTools(context, controller))),
      Expanded(child: SlideCanvas(controller: controller)),
    ]))));
    await tester.pumpAndSettle();

    for (final (String tool, String type) in <(String, String)>[
      ('Text box', 'text'),
      ('Shape', 'shape'),
      ('Card', 'card'),
      ('Table', 'table'),
      ('Column chart', 'chart'),
      ('Bar chart', 'chart'),
      ('Line chart', 'chart'),
      ('Star symbol', 'text'),
    ]) {
      final int before = controller.currentSlide.elements.length;
      await tester.tap(find.byTooltip(tool));
      await tester.pumpAndSettle();
      expect(controller.currentSlide.elements, hasLength(before + 1), reason: '$tool must add exactly one element.');
      final SlideElement inserted = controller.selectedElement!;
      expect(inserted.type, type);
      expect(inserted.visible, isTrue);
      expect(inserted.locked, isFalse);
      expect(find.byKey(ValueKey<String>(inserted.id)), findsOneWidget,
          reason: '$tool must be painted by the active SlideCanvas, not only stored in the model.');
      expect(tester.getSize(find.byKey(ValueKey<String>(inserted.id))).isEmpty, isFalse);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('mouse clicks on shape and card ribbon cells insert visible canvas objects', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.selectSlide(0);
    await tester.binding.setSurfaceSize(const Size(1500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Future<void> clickWithMouse(Finder target) async {
      expect(target, findsOneWidget);
      final Offset position = tester.getCenter(target);
      final TestGesture mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: position);
      await mouse.moveTo(position);
      await tester.pump();
      await mouse.down(position);
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      await mouse.removePointer();
    }

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: <Widget>[
          SizedBox(height: 170, child: Builder(builder: (BuildContext context) => buildShapeTools(context, controller))),
          Expanded(child: SlideCanvas(controller: controller)),
        ]),
      ),
    ));
    await tester.pumpAndSettle();

    final int beforeShape = controller.currentSlide.elements.length;
    await clickWithMouse(find.byTooltip('مستطیل'));
    expect(controller.currentSlide.elements, hasLength(beforeShape + 1));
    final SlideElement shape = controller.selectedElement!;
    expect(shape.type, 'shape');
    expect(shape.visible, isTrue);
    expect(find.byKey(ValueKey<String>(shape.id)), findsOneWidget);
    expect(tester.getSize(find.byKey(ValueKey<String>(shape.id))).isEmpty, isFalse);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: <Widget>[
          SizedBox(height: 170, child: Builder(builder: (BuildContext context) => buildCardTools(context, controller))),
          Expanded(child: SlideCanvas(controller: controller)),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    final int beforeCard = controller.currentSlide.elements.length;
    await clickWithMouse(find.byTooltip('کلاسیک'));
    expect(controller.currentSlide.elements, hasLength(beforeCard + 1));
    final SlideElement card = controller.selectedElement!;
    expect(card.type, 'card');
    expect(card.visible, isTrue);
    expect(find.byKey(ValueKey<String>(card.id)), findsOneWidget);
    expect(tester.getSize(find.byKey(ValueKey<String>(card.id))).isEmpty, isFalse);

    // The second 25-card palette exposes entries 9..25 through More. Exercise
    // the real mouse route and verify that the chosen overflow card becomes a
    // visible canvas object rather than only changing ribbon state.
    final Finder advancedPalette = find.byKey(const ValueKey<String>('ribbon-group-کارت‌های پیشرفته و ساختاری'));
    expect(advancedPalette, findsOneWidget);
    await clickWithMouse(find.descendant(of: advancedPalette, matching: find.byTooltip('بیشتر')));
    await tester.pumpAndSettle();
    final Finder overflowCard = find.text('کارت روزنامه‌ای');
    expect(overflowCard, findsOneWidget);
    await clickWithMouse(overflowCard);
    final SlideElement advancedCard = controller.selectedElement!;
    expect(advancedCard.type, 'card');
    expect(advancedCard.shape, 'newspaperCard');
    expect(advancedCard.visible, isTrue);
    expect(find.byKey(ValueKey<String>(advancedCard.id)), findsOneWidget);
    expect(tester.getSize(find.byKey(ValueKey<String>(advancedCard.id))).isEmpty, isFalse);
    expect(tester.takeException(), isNull);
  });


}
