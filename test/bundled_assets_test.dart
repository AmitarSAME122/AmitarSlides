import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const List<String> bundledFonts = <String>[
    'NotoSans-Regular.ttf',
    'NotoSans-Bold.ttf',
    'NotoSansArabic-Regular.ttf',
    'NotoSansArabic-Bold.ttf',
    'NotoNaskhArabic-Regular.ttf',
    'NotoNaskhArabic-Bold.ttf',
    'NotoSerif-Regular.ttf',
    'NotoSerif-Bold.ttf',
    'NotoSansMono-Regular.ttf',
    'NotoSansMono-Bold.ttf',
  ];

  test('all application font files are bundled as valid TrueType assets', () async {
    for (final String fileName in bundledFonts) {
      final ByteData data = await rootBundle.load('assets/fonts/$fileName');
      final Uint8List bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      expect(bytes.length, greaterThan(12), reason: fileName);
      expect(
        bytes.sublist(0, 4),
        anyOf(
          equals(<int>[0x00, 0x01, 0x00, 0x00]),
          equals(<int>[0x4F, 0x54, 0x54, 0x4F]),
        ),
        reason: fileName,
      );
    }
  });

  test('font redistribution license is available with Flutter assets', () async {
    final ByteData data = await rootBundle.load('assets/fonts/OFL-1.1.txt');
    final String license = String.fromCharCodes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    expect(license, contains('SIL OPEN FONT LICENSE Version 1.1'));
    expect(license, contains('PERMISSION & CONDITIONS'));
  });

  test('original app logo keeps its transparent PNG background', () async {
    final ByteData data = await rootBundle.load('assets/brand/AmitarSlides.png');
    final Uint8List bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    try {
      final ui.FrameInfo frame = await codec.getNextFrame();
      try {
        final ByteData? rgba = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
        expect(rgba, isNotNull);
        expect(rgba!.getUint8(3), 0, reason: 'The top-left logo pixel must remain transparent.');
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  });
}
