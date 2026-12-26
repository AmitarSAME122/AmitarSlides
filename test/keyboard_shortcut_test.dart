import 'package:amitar_slides/amitar_slides.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Backspace edits focused text and never removes its slide element',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.createBlankPresentation();
    controller.addTextElement();
    final String elementId = controller.selectedElement!.id;

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(AmitarSlidesApp(controller: controller));
    await tester.pumpAndSettle();

    final Finder contentField = find.byKey(ValueKey<String>('element-content-$elementId'));
    expect(contentField, findsOneWidget);
    await tester.tap(contentField);
    await tester.enterText(contentField, 'EDIT');
    await tester.pump();
    expect(controller.selectedElement?.text, 'EDIT');

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();

    expect(controller.selectedElement, isNotNull);
    expect(controller.selectedElement!.id, elementId);
    expect(controller.selectedElement!.text, 'EDI');
    expect(controller.currentSlide.elements.any((SlideElement item) => item.id == elementId), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('focused text field keeps Ctrl+Z away from the document-level undo handler',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.createBlankPresentation();
    controller.addTextElement();
    final String elementId = controller.selectedElement!.id;

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(AmitarSlidesApp(controller: controller));
    await tester.pumpAndSettle();

    final Finder contentField = find.byKey(ValueKey<String>('element-content-$elementId'));
    await tester.tap(contentField);
    await tester.enterText(contentField, 'TEXT');
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    expect(controller.currentSlide.elements.any((SlideElement item) => item.id == elementId), isTrue,
        reason: 'Undo while editing text must not remove the selected object from the presentation.');
    expect(controller.selectedElement?.id, elementId);
    expect(tester.takeException(), isNull);
  });

  testWidgets('canvas navigation and zoom shortcuts work outside text controls',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.createBlankPresentation();
    controller.duplicateSlide();
    controller.selectSlide(0);
    controller.previewCanvasZoom(1.7);

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(AmitarSlidesApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(controller.selectedSlideIndex, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(controller.selectedSlideIndex, 0);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(controller.canvasZoom, closeTo(1, .01));
    expect(tester.takeException(), isNull);
  });

}
