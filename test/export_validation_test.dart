import 'dart:convert';
import 'dart:typed_data';

import 'package:amitar_slides/amitar_slides.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('export payload validation', () {
    final ProjectFileService files = ProjectFileService();

    test('rejects empty export payloads', () {
      expect(
        () => files.saveBytes(fileName: 'empty', extension: 'pdf', bytes: Uint8List(0)),
        throwsFormatException,
      );
    });

    test('rejects malformed HTML before opening the file picker', () {
      expect(
        () => files.saveBytes(fileName: 'bad', extension: 'html', bytes: Uint8List.fromList(utf8.encode('<html>incomplete'))),
        throwsFormatException,
      );
    });

    test('rejects non-PDF data before opening the file picker', () {
      expect(
        () => files.saveBytes(fileName: 'bad', extension: 'pdf', bytes: Uint8List.fromList(List<int>.filled(600, 0))),
        throwsFormatException,
      );
    });

    test('rejects non-ZIP PowerPoint data before opening the file picker', () {
      expect(
        () => files.saveBytes(fileName: 'bad', extension: 'pptx', bytes: Uint8List.fromList(List<int>.filled(1200, 0))),
        throwsFormatException,
      );
    });

    test('rejects unknown export extensions', () {
      expect(
        () => files.saveBytes(fileName: 'bad', extension: 'bin', bytes: Uint8List.fromList(<int>[1, 2, 3])),
        throwsFormatException,
      );
    });
  });
}
