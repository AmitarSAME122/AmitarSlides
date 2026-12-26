import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:amitar_slides/amitar_slides.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('WYSIWYG capture follows Persian document RTL even when editor UI is English', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.localeCode = 'en';
    controller.document.locale = 'fa';
    controller.document.slides
      ..clear()
      ..add(SlideModel(id: 'rtl-capture', title: 'RTL', background: '#FFFFFF', elements: <SlideElement>[
        const SlideElement(id: 'neutral-bidi', type: 'text', x: 120, y: 120, width: 900, height: 220,
          text: '123 (456) · [789]', alignment: 'center', direction: 'auto', fontSize: 88, fontFamily: 'Tahoma'),
        const SlideElement(id: 'neutral-table', type: 'table', x: 110, y: 380, width: 1200, height: 320,
          text: '123|456|789\n10|20|30', alignment: 'center', direction: 'auto', fontSize: 42, fontFamily: 'Tahoma',
          fill: '#FFFFFFFF', borderColor: '#FF64748B', borderWidth: 1),
      ]));
    controller.selectedSlideIndex = 0;
    await tester.binding.setSurfaceSize(const Size(1600, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox.expand(child: SlideCanvas(controller: controller)))));
    await tester.pumpAndSettle();
    final BuildContext captureContext = tester.element(find.byType(SlideCanvas).first);
    final List<Uint8List> persianSnapshot = await RenderedSlideCaptureService.capture(captureContext, controller);
    controller.document.locale = 'en';
    final List<Uint8List> englishSnapshot = await RenderedSlideCaptureService.capture(captureContext, controller);
    expect(persianSnapshot, hasLength(1));
    expect(englishSnapshot, hasLength(1));
    expect(base64Encode(persianSnapshot.single), isNot(base64Encode(englishSnapshot.single)), reason: 'Neutral-only text must inherit the document base direction, not the editor UI language.');
    expect(tester.takeException(), isNull);
  });

  testWidgets('WYSIWYG export capture contains fully opaque slide pixels', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.document.slides
      ..clear()
      ..add(SlideModel(id: 'capture-test-slide', title: 'Capture test', background: '#FF0000'));
    controller.selectedSlideIndex = 0;
    controller.selectElement(null);

    await tester.binding.setSurfaceSize(const Size(1600, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox.expand(child: SlideCanvas(controller: controller)),
      ),
    ));
    await tester.pumpAndSettle();

    final BuildContext captureContext = tester.element(find.byType(SlideCanvas).first);
    final List<Uint8List> snapshots = await RenderedSlideCaptureService.capture(captureContext, controller);
    expect(snapshots, hasLength(1));

    final ui.Codec codec = await ui.instantiateImageCodec(snapshots.single);
    try {
      final ui.FrameInfo frame = await codec.getNextFrame();
      try {
        final ByteData? raw = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
        expect(raw, isNotNull);
        final int x = frame.image.width ~/ 2;
        final int y = frame.image.height ~/ 2;
        final int offset = ((y * frame.image.width) + x) * 4;
        expect(raw!.getUint8(offset), greaterThanOrEqualTo(240), reason: 'The captured center must preserve the red slide background.');
        expect(raw.getUint8(offset + 1), lessThanOrEqualTo(20));
        expect(raw.getUint8(offset + 2), lessThanOrEqualTo(20));
        expect(raw.getUint8(offset + 3), greaterThanOrEqualTo(240), reason: 'The snapshot must not be faded by a hidden opacity wrapper.');
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
    expect(tester.takeException(), isNull);
  });
  test('a valid white PNG is rejected when the slide model contains visible elements', () async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final ui.Canvas canvas = ui.Canvas(recorder);
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, 160, 90),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(160, 90);
    final ByteData? encoded = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    expect(encoded, isNotNull);

    final SlideModel slide = SlideModel(
      id: 'blank-capture-regression',
      title: 'Blank capture regression',
      background: '#FFFFFF',
      elements: <SlideElement>[
        const SlideElement(
          id: 'expected-visible-shape',
          type: 'shape',
          x: 30,
          y: 20,
          width: 60,
          height: 45,
          shape: 'rectangle',
          fill: '#397DEB',
        ),
      ],
    );
    await expectLater(
      RenderedSlideCaptureService.validateRenderedContent(
        encoded!.buffer.asUint8List(),
        slide,
        160,
        90,
        1,
      ),
      throwsA(isA<StateError>()),
    );
  });

  testWidgets('WYSIWYG capture preserves inserted vector and card pixels on a white slide', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.document.slides
      ..clear()
      ..add(SlideModel(id: 'visible-content-capture', title: 'Visible content', background: '#FFFFFF'));
    controller.selectedSlideIndex = 0;
    controller.addShapeElement('rectangle');
    final String shapeId = controller.selectedElement!.id;
    controller.addCardElement('classic');
    final String cardId = controller.selectedElement!.id;
    await tester.binding.setSurfaceSize(const Size(1600, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox.expand(
      child: SlideCanvas(controller: controller),
    ))));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey<String>(shapeId)), findsOneWidget);
    expect(find.byKey(ValueKey<String>(cardId)), findsOneWidget);

    final BuildContext captureContext = tester.element(find.byType(SlideCanvas).first);
    final List<Uint8List> snapshots = await RenderedSlideCaptureService.capture(captureContext, controller);
    expect(snapshots, hasLength(1));
    final ui.Codec codec = await ui.instantiateImageCodec(snapshots.single);
    try {
      final ui.FrameInfo frame = await codec.getNextFrame();
      try {
        final ByteData raw = (await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        int nonWhiteSamples = 0;
        for (int y = 0; y < frame.image.height; y += 12) {
          for (int x = 0; x < frame.image.width; x += 12) {
            final int offset = (y * frame.image.width + x) * 4;
            if (raw.getUint8(offset) < 238 || raw.getUint8(offset + 1) < 238 || raw.getUint8(offset + 2) < 238) {
              nonWhiteSamples++;
            }
          }
        }
        expect(nonWhiteSamples, greaterThan(20), reason: 'Captured pixels must include the actual shape/card painting, not only the white slide background.');
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
    expect(tester.takeException(), isNull);
  });

  test('content slides with edge decorations do not fail the solid-background perimeter heuristic', () async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final ui.Canvas canvas = ui.Canvas(recorder);
    const int width = 160;
    const int height = 90;
    canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 160.0, 90.0),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF));
    // Simulate shadows/bleed from decorations at the slide perimeter. These
    // pixels may be outside an element's logical rectangle, so fixed edge
    // probes must not reject an otherwise valid content-bearing capture.
    final ui.Paint accent = ui.Paint()..color = const ui.Color(0xFF397DEB);
    for (final ui.Offset point in <ui.Offset>[
      const ui.Offset(3, 2), const ui.Offset(80, 2), const ui.Offset(156, 2),
      const ui.Offset(3, 45), const ui.Offset(156, 45), const ui.Offset(3, 87),
    ]) {
      canvas.drawCircle(point, 2.5, accent);
    }
    canvas.drawRect(const ui.Rect.fromLTWH(55, 28, 50, 34), accent);
    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(width, height);
    final ByteData? encoded = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    expect(encoded, isNotNull);

    final SlideModel slide = SlideModel(
      id: 'edge-decoration-slide', title: 'Edge decoration', background: '#FFFFFF',
      elements: <SlideElement>[
        const SlideElement(id: 'center-shape', type: 'shape', x: 55, y: 28, width: 50, height: 34, fill: '#397DEB'),
      ],
    );
    await expectLater(
      RenderedSlideCaptureService.validateRenderedContent(
        encoded!.buffer.asUint8List(), slide, width.toDouble(), height.toDouble(), 1,
      ),
      completes,
    );
  });

}
