import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:amitar_slides/amitar_slides.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Slide ribbon keeps color tools beside slide controls and grid/add actions work',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.localeCode = 'en';
    await controller.setShowGrid(false);
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final int before = controller.slideCount;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: <Widget>[
          SizedBox(height: 180, child: Builder(
            builder: (BuildContext context) => buildSlideTools(context, controller),
          )),
          Expanded(child: SlideCanvas(controller: controller)),
        ]),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Grid & alignment'), findsOneWidget);
    expect(find.text('Element colors'), findsOneWidget);
    expect(find.byTooltip('Text'), findsOneWidget);
    expect(find.byTooltip('Fill'), findsOneWidget);
    expect(find.byTooltip('Outline'), findsOneWidget);
    expect(find.byTooltip('Background'), findsOneWidget);

    await tester.tap(find.byTooltip('Show grid'));
    await tester.pump();
    expect(controller.showGrid, isTrue);
    expect(find.byKey(const ValueKey<String>('canvas-grid-overlay')), findsOneWidget);

    await tester.tap(find.byTooltip('Add'));
    await tester.pumpAndSettle();
    expect(controller.slideCount, before + 1);
    expect(tester.takeException(), isNull);
  });

testWidgets('slide colour controls remain available with either slide or element selected',
    (WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.localeCode = 'en';
  await tester.binding.setSurfaceSize(const Size(1500, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  Future<void> pumpSlideRibbon() async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: SizedBox(height: 180, child: Builder(
        builder: (BuildContext context) => buildSlideTools(context, controller),
      )),
    )));
    await tester.pumpAndSettle();
  }

  await pumpSlideRibbon();
  expect(find.text('Slide management'), findsOneWidget);
  expect(find.text('Element colors'), findsOneWidget);
  expect(find.byTooltip('Background'), findsOneWidget);

  controller.addTextElement();
  await pumpSlideRibbon();
  expect(controller.selectedElement, isNotNull);
  expect(find.text('Slide management'), findsOneWidget);
  expect(find.text('Element colors'), findsOneWidget);
  expect(find.byTooltip('Text'), findsOneWidget);
  expect(find.byTooltip('Fill'), findsOneWidget);
  expect(find.byTooltip('Outline'), findsOneWidget);
  expect(find.byTooltip('Background'), findsOneWidget);
  expect(tester.takeException(), isNull);
});


testWidgets('numeric ribbon edit action uses the selected Persian locale',
    (WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.localeCode = 'fa';
  controller.addTextElement();
  await tester.binding.setSurfaceSize(const Size(1500, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SizedBox(
        height: 180,
        child: Builder(
          builder: (BuildContext context) => buildTextTools(context, controller),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();

  expect(find.byTooltip('ویرایش مقدار'), findsOneWidget);
  expect(find.byTooltip('Edit value'), findsNothing);
  expect(tester.takeException(), isNull);
});

testWidgets('every ribbon tool tab builds without runtime layout or callback errors',
    (WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.localeCode = 'en';
  await tester.binding.setSurfaceSize(const Size(1500, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final List<Widget Function(BuildContext, AppController)> builders =
      <Widget Function(BuildContext, AppController)>[
    buildHomeTools,
    buildSlideTools,
    buildDesignTools,
    buildInsertTools,
    buildShapeTools,
    buildTextTools,
    buildImageTools,
    buildDataTools,
    buildCardTools,
    buildArrangeTools,
    buildAnimationTools,
    buildTransitionsTools,
    buildReviewTools,
    buildSlideshowTools,
    buildViewTools,
  ];

  for (final Widget Function(BuildContext, AppController) buildTools in builders) {
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: SizedBox(height: 180, child: Builder(
        builder: (BuildContext context) => buildTools(context, controller),
      )),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull,
        reason: 'A ribbon tool tab failed to build: ${buildTools.runtimeType}');
  }
});

testWidgets('the slide sidebar Add button inserts and selects a new slide',
    (WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.localeCode = 'en';
  await tester.binding.setSurfaceSize(const Size(1440, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(AmitarSlidesApp(controller: controller));
  await tester.pumpAndSettle();

  expect(find.byKey(const ValueKey<String>('slides-dock-add-slide')), findsOneWidget);
  final int before = controller.slideCount;
  final int previousIndex = controller.selectedSlideIndex;
  final String previousSlideId = controller.currentSlide.id;
  final String previousTemplateId = controller.currentSlide.templateId;
  final int previousTemplateIndex = controller.currentSlide.templateSlideIndex;
  await tester.tap(find.byKey(const ValueKey<String>('slides-dock-add-slide')));
  await tester.pumpAndSettle();

  expect(controller.slideCount, before + 1);
  expect(controller.selectedSlideIndex, previousIndex + 1);
  expect(controller.currentSlide.id, isNot(previousSlideId));
  if (previousTemplateId != 'blank') {
    expect(controller.currentSlide.templateId, previousTemplateId);
    expect(controller.currentSlide.templateSlideIndex,
        (previousTemplateIndex + 1) % controller.templateOutlines[controller.templates.firstWhere((TemplateDefinition template) => template.id == previousTemplateId).familyId]!.length);
  }
  expect(tester.takeException(), isNull);
  expect(find.byKey(const ValueKey<String>('slides-dock-add-slide')), findsOneWidget);
  expect(tester.takeException(), isNull);
});

test('applying a template deck preserves the active 4:3 document ratio', () async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.setAspectRatio(false);
  final TemplateDefinition template = controller.templates.firstWhere(
    (TemplateDefinition item) => item.languageCode == 'fa' || item.languageCode == 'both',
  );
  final String sourceTemplateId = template.id;

  await controller.applyTemplateDeck(template, isPersian: true);

  expect(controller.document.sourceTemplateId, sourceTemplateId);
  expect(controller.document.width, 1200);
  expect(controller.document.height, 900);
  expect(controller.document.slides, isNotEmpty);
  for (final SlideModel slide in controller.document.slides) {
    for (final SlideElement element in slide.elements) {
      expect(element.x, greaterThanOrEqualTo(0));
      expect(element.y, greaterThanOrEqualTo(0));
      expect(element.x + element.width, lessThanOrEqualTo(1200.001));
      expect(element.y + element.height, lessThanOrEqualTo(900.001));
    }
  }
});

test('new authored template slides inherit the current 4:3 document geometry', () async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.setAspectRatio(false);

  final int before = controller.slideCount;
  controller.insertSlideAfterSelection();
  expect(controller.document.width, 1200);
  expect(controller.document.height, 900);
  expect(controller.slideCount, before + 1);
  final SlideModel added = controller.currentSlide;
  expect(added.templateId, isNot('blank'));
  expect(added.elements, isNotEmpty);
  for (final SlideElement element in added.elements) {
    expect(element.x, greaterThanOrEqualTo(0));
    expect(element.y, greaterThanOrEqualTo(0));
    expect(element.x + element.width, lessThanOrEqualTo(1200.001));
    expect(element.y + element.height, lessThanOrEqualTo(900.001));
  }
});

test('adding after the final authored family layout wraps to the first real template layout', () async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);

  final int finalIndex = controller.document.slides.length - 1;
  controller.selectedSlideIndex = finalIndex;
  final SlideModel lastAuthoredSlide = controller.currentSlide;
  expect(lastAuthoredSlide.templateSlideIndex, greaterThanOrEqualTo(0));
  final String familyId = lastAuthoredSlide.templateId
      .replaceFirst(RegExp(r'-(fa|en)-(dark|light)$'), '')
      .replaceFirst(RegExp(r'-(dark|light)-(fa|en)$'), '');
  final int layoutCount = controller.templateOutlines[familyId]!.length;
  expect(lastAuthoredSlide.templateSlideIndex, layoutCount - 1);

  controller.insertSlideAfterSelection();

  expect(controller.slideCount, finalIndex + 2);
  expect(controller.selectedSlideIndex, finalIndex + 1);
  expect(controller.currentSlide.templateId, lastAuthoredSlide.templateId);
  expect(controller.currentSlide.templateSlideIndex, 0);
  expect(controller.currentSlide.elements, isNotEmpty);
});

testWidgets('Home and Slide ribbon lifecycle commands add, duplicate and delete real slides',
    (WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.localeCode = 'en';
  await tester.binding.setSurfaceSize(const Size(1500, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  Future<void> pumpTools(Widget Function(BuildContext, AppController) builder) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: SizedBox(height: 190, child: Builder(
        builder: (BuildContext context) => builder(context, controller),
      )),
    )));
    await tester.pumpAndSettle();
  }

  await pumpTools(buildHomeTools);
  final int initialCount = controller.slideCount;
  await tester.tap(find.byTooltip('New slide'));
  await tester.pumpAndSettle();
  expect(controller.slideCount, initialCount + 1);
  expect(controller.selectedSlideIndex, 1);
  final String insertedId = controller.currentSlide.id;

  await pumpTools(buildSlideTools);
  await tester.tap(find.byTooltip('Duplicate'));
  await tester.pumpAndSettle();
  expect(controller.slideCount, initialCount + 2);
  expect(controller.selectedSlideIndex, 2);
  final String duplicateId = controller.currentSlide.id;
  expect(duplicateId, isNot(insertedId));

  await tester.tap(find.byTooltip('Delete'));
  await tester.pumpAndSettle();
  expect(controller.slideCount, initialCount + 1);
  expect(controller.document.slides.any((SlideModel slide) => slide.id == duplicateId), isFalse);
  expect(controller.selectedSlideIndex, 2);
  expect(tester.takeException(), isNull);
});

testWidgets('slide sidebar action menu duplicates and deletes the selected slide',
    (WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.localeCode = 'en';
  await tester.binding.setSurfaceSize(const Size(1440, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(AmitarSlidesApp(controller: controller));
  await tester.pumpAndSettle();
  expect(controller.document.slides.length, greaterThan(1));
  final int before = controller.slideCount;
  final String sourceId = controller.currentSlide.id;
  final String nextSlideId = controller.document.slides[1].id;

  await tester.tap(find.byKey(const ValueKey<String>('slides-dock-slide-actions')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Duplicate slide').last);
  await tester.pumpAndSettle();

  expect(controller.slideCount, before + 1);
  expect(controller.selectedSlideIndex, 1);
  expect(controller.currentSlide.id, isNot(sourceId));
  expect(
    controller.currentSlide.elements.map((SlideElement element) => element.text).toList(),
    controller.document.slides.first.elements.map((SlideElement element) => element.text).toList(),
  );

  final String duplicateId = controller.currentSlide.id;
  await tester.tap(find.byKey(const ValueKey<String>('slides-dock-slide-actions')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Delete slide').last);
  await tester.pumpAndSettle();

  expect(controller.slideCount, before);
  expect(controller.currentSlide.id, nextSlideId);
  expect(controller.document.slides.any((SlideModel slide) => slide.id == duplicateId), isFalse);
  expect(tester.takeException(), isNull);
});

test(
  'native template decks support insert, duplicate, delete and reorder operations',
  () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.localeCode = 'en';

    expect(controller.templates, isNotEmpty);
    final TemplateDefinition template = controller.templates.first;
    final List<TemplateSlideOutline>? outline =
        controller.templateOutlines[template.familyId];
    expect(outline, isNotNull);
    expect(outline, isNotEmpty);

    // TemplateDefinition.createDeck intentionally generates a fixed-length
    // authored slide list. PresentationDocument must take ownership of a
    // growable copy so editor lifecycle commands can mutate it safely.
    final PresentationDocument nativeDeck = template.createDeck(
      'native-fixed-list-regression',
      isPersian: false,
      outline: outline!,
    );
    final int initialCount = nativeDeck.slides.length;
    expect(initialCount, greaterThan(1));

    controller.document = nativeDeck;
    controller.selectedSlideIndex = 0;
    controller.selectedElementId = null;

    controller.addSlideFromUi();
    expect(controller.slideCount, initialCount + 1);
    expect(controller.selectedSlideIndex, 1);
    final String insertedId = controller.currentSlide.id;

    controller.duplicateSlide();
    expect(controller.slideCount, initialCount + 2);
    expect(controller.selectedSlideIndex, 2);
    final String duplicatedId = controller.currentSlide.id;
    expect(duplicatedId, isNot(insertedId));

    controller.deleteSlide();
    expect(controller.slideCount, initialCount + 1);
    expect(
      controller.document.slides.any(
        (SlideModel slide) => slide.id == duplicatedId,
      ),
      isFalse,
    );
    expect(controller.selectedSlideIndex, 2);

    final String slideBeforeReorder = controller.currentSlide.id;
    controller.moveSlide(-1);
    expect(controller.selectedSlideIndex, 1);
    expect(controller.document.slides[1].id, slideBeforeReorder);
    expect(
      controller.document.slides.any(
        (SlideModel slide) => slide.id == insertedId,
      ),
      isTrue,
    );
    expect(
      controller.document.slides.map((SlideModel slide) => slide.id).toSet().length,
      controller.slideCount,
    );
  },
);

test('slide insertion, duplication, deletion and undo/redo are atomic document mutations', () async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.document = PresentationDocument(
    id: 'ops-deck',
    title: 'Operations',
    locale: 'en',
    slides: <SlideModel>[
      SlideModel(id: 'ops-slide-1', title: 'One', background: '#FFFFFF', templateId: 'blank'),
      SlideModel(id: 'ops-slide-2', title: 'Two', background: '#FFFFFF', templateId: 'blank'),
    ],
  );
  controller.selectedSlideIndex = 0;

  controller.addSlideFromUi();
  expect(controller.slideCount, 3);
  expect(controller.selectedSlideIndex, 1);
  final String insertedId = controller.currentSlide.id;
  expect(controller.document.slides.map((SlideModel slide) => slide.id),
      <String>['ops-slide-1', insertedId, 'ops-slide-2']);

  controller.duplicateSlide();
  expect(controller.slideCount, 4);
  expect(controller.selectedSlideIndex, 2);
  final String duplicatedId = controller.currentSlide.id;
  expect(duplicatedId, isNot(insertedId));
  expect(controller.currentSlide.elements.length,
      controller.document.slides[1].elements.length);

  controller.deleteSlide();
  expect(controller.slideCount, 3);
  expect(controller.document.slides.any((SlideModel slide) => slide.id == duplicatedId), isFalse);
  expect(controller.selectedSlideIndex, 2);

  controller.undo();
  expect(controller.slideCount, 4);
  expect(controller.selectedSlideIndex, 2);
  expect(controller.currentSlide.id, duplicatedId);
  expect(controller.document.slides.any((SlideModel slide) => slide.id == duplicatedId), isTrue);
  controller.redo();
  expect(controller.slideCount, 3);
  expect(controller.selectedSlideIndex, 2);
  expect(controller.document.slides.any((SlideModel slide) => slide.id == duplicatedId), isFalse);
});

test('duplicate slides retain semantic template element IDs and page-number refresh', () async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.document = PresentationDocument(
    id: 'semantic-copy-deck',
    title: 'Semantic copy',
    locale: 'en',
    slides: <SlideModel>[
      SlideModel(
        id: 'semantic-source-slide',
        title: 'Source',
        background: '#FFFFFF',
        templateId: 'amitar_slides_intro-en-light',
        elements: <SlideElement>[
          const SlideElement(
            id: 'semantic-source-native-layout-title',
            type: 'text',
            x: 100,
            y: 80,
            width: 900,
            height: 80,
            text: 'Source title',
          ),
          const SlideElement(
            id: 'semantic-source-page-number',
            type: 'text',
            x: 1450,
            y: 850,
            width: 100,
            height: 24,
            text: '1 / 2',
          ),
        ],
      ),
      SlideModel(
        id: 'semantic-next-slide',
        title: 'Next',
        background: '#FFFFFF',
        templateId: 'blank',
      ),
    ],
  );
  controller.selectedSlideIndex = 0;

  controller.duplicateSlide();

  final SlideModel duplicate = controller.currentSlide;
  expect(duplicate.id, isNot('semantic-source-slide'));
  final SlideElement title = duplicate.elements.firstWhere(
    (SlideElement element) => element.id.endsWith('-title'),
  );
  final SlideElement pageNumber = duplicate.elements.firstWhere(
    (SlideElement element) => element.id.endsWith('-page-number'),
  );
  expect(title.id, contains('-native-layout-'));
  expect(title.text, 'Source title');
  expect(pageNumber.text, contains('2'));
  expect(
    duplicate.elements.map((SlideElement element) => element.id).toSet().length,
    duplicate.elements.length,
  );
  expect(
    duplicate.elements.map((SlideElement element) => element.id).toSet().intersection(
      controller.document.slides.first.elements.map((SlideElement element) => element.id).toSet(),
    ),
    isEmpty,
  );
});

test('deleting the final remaining slide is rejected without corrupting the document', () async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  final SlideModel onlySlide = SlideModel(
    id: 'only-slide',
    title: 'Only slide',
    background: '#FFFFFF',
    templateId: 'blank',
  );
  controller.document = PresentationDocument(
    id: 'one-slide-deck',
    title: 'One slide',
    locale: 'en',
    slides: <SlideModel>[onlySlide],
  );
  controller.selectedSlideIndex = 0;

  controller.deleteSlide();

  expect(controller.slideCount, 1);
  expect(controller.currentSlide.id, 'only-slide');
  expect(controller.canDeleteSelectedSlide, isFalse);
  expect(controller.lastMessage, contains('at least one slide'));
});

testWidgets('insert ribbon commands create editable text, shape, card, table and chart elements',
    (WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.localeCode = 'en';
  await tester.binding.setSurfaceSize(const Size(1500, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SizedBox(height: 180, child: Builder(
        builder: (BuildContext context) => buildInsertTools(context, controller),
      )),
    ),
  ));
  await tester.pumpAndSettle();

  final int before = controller.currentSlide.elements.length;
  for (final String label in <String>['Text box', 'Shape', 'Card', 'Table', 'Column chart']) {
    await tester.tap(find.byTooltip(label));
    await tester.pumpAndSettle();
  }

  expect(controller.currentSlide.elements.length, before + 5);
  expect(controller.currentSlide.elements.map((SlideElement element) => element.type),
      containsAll(<String>['text', 'shape', 'card', 'table', 'chart']));
  expect(tester.takeException(), isNull);
});

testWidgets('arrange, animation, transitions, card, data and view tools mutate the document',
    (WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.localeCode = 'en';
  await tester.binding.setSurfaceSize(const Size(1500, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  controller.addTextElement();
  final String textId = controller.selectedElement!.id;
  final double originalX = controller.selectedElement!.x;
  await tester.pumpWidget(MaterialApp(home: Scaffold(
    body: SizedBox(height: 180, child: Builder(
      builder: (BuildContext context) => buildArrangeTools(context, controller),
    )),
  )));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Left'));
  await tester.pumpAndSettle();
  expect(controller.currentSlide.elements.singleWhere((SlideElement e) => e.id == textId).x, 30);
  expect(controller.selectedElement!.x, isNot(originalX));

  await tester.pumpWidget(MaterialApp(home: Scaffold(
    body: SizedBox(height: 180, child: Builder(
      builder: (BuildContext context) => buildAnimationTools(context, controller),
    )),
  )));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Fade'));
  await tester.pumpAndSettle();
  expect(controller.selectedElement!.animation, 'fade');

  await tester.pumpWidget(MaterialApp(home: Scaffold(
    body: SizedBox(height: 180, child: Builder(
      builder: (BuildContext context) => buildTransitionsTools(context, controller),
    )),
  )));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Dissolve'));
  await tester.pumpAndSettle();
  expect(controller.currentSlide.transition, 'dissolve');

  controller.addCardElement();
  final double cardWidth = controller.selectedElement!.width;
  await tester.pumpWidget(MaterialApp(home: Scaffold(
    body: SizedBox(height: 180, child: Builder(
      builder: (BuildContext context) => buildCardTools(context, controller),
    )),
  )));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Larger'));
  await tester.pumpAndSettle();
  expect(controller.selectedElement!.type, 'card');
  expect(controller.selectedElement!.width, cardWidth + 30);

  controller.addChartElement('column');
  final String originalChartData = controller.selectedElement!.text;
  await tester.pumpWidget(MaterialApp(home: Scaffold(
    body: SizedBox(height: 180, child: Builder(
      builder: (BuildContext context) => buildDataTools(context, controller),
    )),
  )));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Add data'));
  await tester.pumpAndSettle();
  expect(controller.selectedElement!.type, 'chart');
  expect(controller.selectedElement!.text, isNot(originalChartData));
  expect(controller.selectedElement!.text.split('\n').length, originalChartData.split('\n').length + 1);

  final double zoomBefore = controller.canvasZoom;
  await tester.pumpWidget(MaterialApp(home: Scaffold(
    body: SizedBox(height: 180, child: Builder(
      builder: (BuildContext context) => buildViewTools(context, controller),
    )),
  )));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Zoom in'));
  await tester.pumpAndSettle();
  expect(controller.canvasZoom, greaterThan(zoomBefore));
  expect(tester.takeException(), isNull);
});

testWidgets('numeric ribbon tools commit changes to the selected document element',
    (WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppController controller = await AppController.create();
  addTearDown(controller.dispose);
  controller.localeCode = 'en';
  await tester.binding.setSurfaceSize(const Size(1500, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  controller.addTextElement();
  final String textId = controller.selectedElement!.id;
  await tester.pumpWidget(MaterialApp(home: Scaffold(
    body: SizedBox(height: 180, child: Builder(
      builder: (BuildContext context) => buildTextTools(context, controller),
    )),
  )));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Edit value'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey<String>('ribbon-numeric-editor-input')), '48');
  await tester.tap(find.byKey(const ValueKey<String>('ribbon-numeric-editor-apply')));
  await tester.pumpAndSettle();
  expect(controller.currentSlide.elements.singleWhere((SlideElement e) => e.id == textId).fontSize, 48);

  const SlideElement image = SlideElement(
    id: 'numeric-test-image', type: 'image', x: 100, y: 100, width: 240, height: 160,
    imageData: '', borderWidth: 0, opacity: 1,
  );
  controller.currentSlide.elements.add(image);
  controller.selectElement(image.id);
  await tester.pumpWidget(MaterialApp(home: Scaffold(
    body: SizedBox(height: 180, child: Builder(
      builder: (BuildContext context) => buildImageTools(context, controller),
    )),
  )));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Edit value').first);
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey<String>('ribbon-numeric-editor-input')), '5');
  await tester.tap(find.byKey(const ValueKey<String>('ribbon-numeric-editor-apply')));
  await tester.pumpAndSettle();
  expect(controller.selectedElement!.borderWidth, 5);

  await tester.tap(find.byTooltip('Edit value').last);
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey<String>('ribbon-numeric-editor-input')), '65');
  await tester.tap(find.byKey(const ValueKey<String>('ribbon-numeric-editor-apply')));
  await tester.pumpAndSettle();
  expect(controller.selectedElement!.opacity, closeTo(.65, .001));

  const SlideElement shape = SlideElement(
    id: 'numeric-test-shape', type: 'shape', shape: 'rectangle', x: 400, y: 100,
    width: 200, height: 120, borderWidth: 1,
  );
  controller.currentSlide.elements.add(shape);
  controller.selectElement(shape.id);
  await tester.pumpWidget(MaterialApp(home: Scaffold(
    body: SizedBox(height: 180, child: Builder(
      builder: (BuildContext context) => buildShapeTools(context, controller),
    )),
  )));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Edit value'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey<String>('ribbon-numeric-editor-input')), '7');
  await tester.tap(find.byKey(const ValueKey<String>('ribbon-numeric-editor-apply')));
  await tester.pumpAndSettle();
  expect(controller.selectedElement!.borderWidth, 7);
  expect(tester.takeException(), isNull);
});

}
