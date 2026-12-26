import 'package:amitar_slides/amitar_slides.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();


  test('mobile dock widths rebalance only the viewport and preserve a usable center canvas', () {
    final ({double slides, double properties}) narrow = amitarMobileDockWidths(360);
    expect(narrow.slides, greaterThan(100));
    expect(narrow.properties, greaterThan(150));
    expect(360 - narrow.slides - narrow.properties, greaterThanOrEqualTo(88));

    final ({double slides, double properties}) standard = amitarMobileDockWidths(424.8);
    expect(standard.slides, greaterThan(115));
    expect(standard.properties, greaterThan(185));
    expect(424.8 - standard.slides - standard.properties, greaterThanOrEqualTo(104));
    expect(amitarMobileSlidePreviewScale(.5), closeTo(.54, 1e-9));
  });

  testWidgets('phone viewport gives wider side docks while preserving the logical slide size',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(AmitarSlidesApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 350));

    final Finder mobileDock = find.byKey(const ValueKey<String>('mobile-slide-dock-toggle'));
    final Finder slideSideDock = find.byKey(const ValueKey<String>('mobile-slides-side-dock'));
    final Finder slideThumbnails = find.byKey(const ValueKey<String>('slide-thumbnails-mobile'));
    final InteractiveViewer canvasViewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer).first);
    expect(canvasViewer.panEnabled, isTrue, reason: 'Touch dragging must pan the viewport when the pointer is not moving a selected object.');
    expect(canvasViewer.scaleEnabled, isTrue, reason: 'Two-finger touch gestures must zoom the canvas.');
    expect(canvasViewer.trackpadScrollCausesScale, isFalse, reason: 'Trackpad scroll must pan; pinch remains a native scale gesture.');
    final Finder canvas = find.byType(SlideCanvas);
    final Finder canvasContent = find.byKey(const ValueKey<String>('slide-canvas-content'));
    final Finder propertiesSideDock = find.byKey(const ValueKey<String>('mobile-properties-dock'));
    expect(mobileDock, findsOneWidget);
    expect(slideSideDock, findsOneWidget);
    expect(slideThumbnails, findsOneWidget);
    expect(propertiesSideDock, findsOneWidget);
    expect(find.byKey(const ValueKey<String>('inspector-dock-mobile')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('mobile-tab-strip')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('canvas-toolbar-inline')), findsOneWidget);
    expect(canvas, findsOneWidget);
    expect(canvasContent, findsOneWidget);
    final SlideThumbnails thumbnailWidget = tester.widget<SlideThumbnails>(slideThumbnails);
    expect(thumbnailWidget.horizontal, isFalse, reason: 'Mobile slide navigation must be a vertical side dock, not a top thumbnail strip.');
    expect(thumbnailWidget.compact, isTrue);
    final slideDockRect = tester.getRect(slideSideDock);
    final canvasRect = tester.getRect(canvas);
    final propertiesDockRect = tester.getRect(propertiesSideDock);
    expect(slideDockRect.center.dx, greaterThan(canvasRect.center.dx), reason: 'In Persian RTL, the slide thumbnails sidebar stays on the right side of the canvas.');
    expect(propertiesDockRect.center.dx, lessThan(canvasRect.center.dx), reason: 'The selected-slide properties sidebar stays on the opposite side of the canvas.');
    expect(find.byKey(const ValueKey<String>('canvas-zoom-out')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('canvas-zoom-in')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('canvas-fit')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('canvas-fullscreen')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('canvas-grid-toggle')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('canvas-add-slide')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('open-layer-properties-sheet')), findsNothing);
    final BuildContext mobileContext = tester.element(mobileDock);
    final Size logicalViewport = MediaQuery.sizeOf(mobileContext);
    expect(logicalViewport.width, closeTo(424.8, 1));
    expect(logicalViewport.height, closeTo(920.4, 1));
    expect(controller.document.width, 1600, reason: 'Responsive mobile layout must not resize the saved slide document.');
    expect(controller.document.height, 900, reason: 'Responsive mobile layout must not resize the saved slide document.');
    expect(slideDockRect.width, greaterThan(92), reason: 'The expanded mobile slide dock reserves a wider thumbnail rail.');
    expect(propertiesDockRect.width, greaterThan(165), reason: 'The expanded mobile properties dock reserves enough width for controls.');
    expect(canvasRect.width, lessThan(logicalViewport.width * .40), reason: 'The mobile canvas viewport is narrower while logical slide dimensions remain unchanged.');
    expect(tester.getSize(canvasContent).width, greaterThan(canvasRect.width), reason: 'The visible slide itself is slightly enlarged inside the narrower phone canvas viewport; only the viewport changes, never the saved slide geometry.');

    // Each dock collapses independently; the other sidebar and inline canvas
    // toolbar stay in place. The compact icon targets must fit the 36 px rails.
    await tester.tap(find.byKey(const ValueKey<String>('mobile-slide-dock-toggle')));
    await tester.pumpAndSettle();
    expect(tester.getSize(slideSideDock).width, closeTo(36, .1));
    expect(propertiesSideDock, findsOneWidget);
    expect(find.byKey(const ValueKey<String>('canvas-toolbar-inline')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('بازکردن پنل اسلایدها'));
    await tester.pumpAndSettle();
    expect(slideThumbnails, findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('inspector-dock-collapse-mobile')));
    await tester.pumpAndSettle();
    expect(tester.getSize(propertiesSideDock).width, closeTo(36, .1));
    expect(slideThumbnails, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('بازکردن پنل ویژگی‌ها'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('inspector-dock-mobile')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('application settings keep the original centered acrylic page on a phone', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(home: SettingsPage(controller: controller)));
    await tester.pumpAndSettle();
    final Finder settingsSurface = find.byKey(const ValueKey<String>('settings-dialog-surface'));
    expect(settingsSurface, findsOneWidget);
    expect(find.byKey(const ValueKey<String>('settings-side-panel')), findsNothing);
    expect(tester.getSize(settingsSurface).width, closeTo(324, 2));
    expect(find.text('زمان پیش‌فرض گذر اسلایدهای جدید'), findsOneWidget);
    expect(find.text('گذر اسلاید جاری'), findsNothing);
    expect(tester.takeException(), isNull);
  });


  testWidgets('landscape phone keeps the properties inspector as a side dock and canvas tools inline',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(780, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(AmitarSlidesApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byKey(const ValueKey<String>('mobile-slides-side-dock')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('slide-thumbnails-mobile')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('mobile-properties-dock')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('inspector-dock-mobile')), findsOneWidget);
    expect(tester.widget<SlideThumbnails>(find.byKey(const ValueKey<String>('slide-thumbnails-mobile'))).horizontal, isFalse);
    expect(find.byKey(const ValueKey<String>('mobile-tab-strip')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('canvas-toolbar-inline')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('canvas-grid-toggle')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('canvas-fullscreen')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('canvas-add-slide')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('open-layer-properties-sheet')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet viewport is not given the phone-only layout expansion',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(AmitarSlidesApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 350));

    final Finder collapseButton = find.byKey(const ValueKey<String>('slides-dock-collapse'));
    expect(collapseButton, findsOneWidget);
    final BuildContext tabletContext = tester.element(collapseButton);
    final Size logicalViewport = MediaQuery.sizeOf(tabletContext);
    expect(logicalViewport.width, closeTo(800, 1));
    expect(logicalViewport.height, closeTo(1000, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop ribbon can be collapsed and expanded without hiding the tab strip',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(AmitarSlidesApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('editor-ribbon-panel')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('ribbon-collapse-toggle')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('ribbon-collapse-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('editor-ribbon-panel')), findsNothing);
    expect(find.byKey(const ValueKey<String>('editor-ribbon-collapsed')), findsOneWidget);
    expect(find.text('خانه'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('ribbon-collapse-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('editor-ribbon-panel')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone ribbon can be collapsed and reopened from the persistent tab strip',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(AmitarSlidesApp(controller: controller));
    await tester.pumpAndSettle();
    final Finder toggle = find.byKey(const ValueKey<String>('ribbon-collapse-toggle'));
    expect(toggle, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('editor-ribbon-panel')), findsNothing);
    expect(toggle, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('editor-ribbon-panel')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
