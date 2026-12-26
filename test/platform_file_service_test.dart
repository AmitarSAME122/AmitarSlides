import 'dart:async';
import 'dart:typed_data';

import 'package:amitar_slides/amitar_slides.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Cross-platform image file service', () {
    test('distinguishes a completed provider download request from a native cancellation', () {
      final Uri request = ProjectFileService.providerDownloadRequested('A Persian deck.pdf');
      expect(ProjectFileService.isProviderDownload(request), isTrue);
      expect(request.scheme, 'amitar-download');
      expect(ProjectFileService.isProviderDownload(null), isFalse);
      expect(ProjectFileService.isProviderDownload(Uri.file('/tmp/deck.pdf')), isFalse);
      expect(ProjectFileService.isCancelledSaveResult(null, nativeSaveDialog: true), isTrue);
      expect(ProjectFileService.isCancelledSaveResult(null, nativeSaveDialog: false), isFalse,
          reason: 'A web/mobile provider may complete a download without returning a local path.');
      expect(ProjectFileService.isCancelledSaveResult(request, nativeSaveDialog: true), isFalse);
    });

    test('converts Windows file URIs into native save paths', () {
      expect(
        ProjectFileService.normalizeSaveLocationPath(
          'file:///C:/Users/Amit/Exports/My%20Deck.html',
          windows: true,
        ),
        r'C:\Users\Amit\Exports\My Deck.html',
      );
    });

    test('converts POSIX file URIs into native save paths', () {
      expect(
        ProjectFileService.normalizeSaveLocationPath(
          'file:///home/amitar/exports/My%20Deck.html',
          windows: false,
        ),
        '/home/amitar/exports/My Deck.html',
      );
    });

    test('leaves ordinary native paths untouched and rejects empty save locations', () {
      expect(
        ProjectFileService.normalizeSaveLocationPath(r'D:\Exports\Deck.html', windows: true),
        r'D:\Exports\Deck.html',
      );
      expect(
        () => ProjectFileService.normalizeSaveLocationPath('  ', windows: true),
        throwsFormatException,
      );
    });

    test('normalizes the extension from the selected filename', () {
      final PickedImageData image = ProjectFileService.validateImageData(
        name: 'Brand.PNG',
        extension: null,
        bytes: Uint8List.fromList(<int>[137, 80, 78, 71]),
        maxBytes: 1024,
      );

      expect(image.name, 'Brand.PNG');
      expect(image.extension, 'png');
      expect(image.bytes, hasLength(4));
    });

    test('falls back to filename extension when picker metadata is empty', () {
      final PickedImageData image = ProjectFileService.validateImageData(
        name: 'asset.webp',
        extension: '  ',
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        maxBytes: 1024,
      );
      expect(image.extension, 'webp');
    });

    test('accepts the image formats supported by the editor', () {
      for (final String extension in <String>['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp']) {
        final PickedImageData image = ProjectFileService.validateImageData(
          name: 'image.$extension',
          extension: extension,
          bytes: Uint8List.fromList(<int>[1, 2, 3]),
          maxBytes: 1024,
        );
        expect(image.extension, extension);
      }
    });

    test('rejects unsupported image extensions', () {
      expect(
        () => ProjectFileService.validateImageData(
          name: 'document.pdf',
          extension: 'pdf',
          bytes: Uint8List.fromList(<int>[1, 2, 3]),
          maxBytes: 1024,
        ),
        throwsFormatException,
      );
    });

    test('rejects empty or oversized image bytes', () {
      expect(
        () => ProjectFileService.validateImageData(
          name: 'empty.png',
          extension: 'png',
          bytes: Uint8List(0),
          maxBytes: 1024,
        ),
        throwsFormatException,
      );
      expect(
        () => ProjectFileService.validateImageData(
          name: 'large.png',
          extension: 'png',
          bytes: Uint8List(1025),
          maxBytes: 1024,
        ),
        throwsFormatException,
      );
    });

    test('reads an image stream without exceeding the configured memory cap', () async {
      final Uint8List bytes = await ProjectFileService.readBoundedStream(
        Stream<Uint8List>.fromIterable(<Uint8List>[
          Uint8List.fromList(<int>[1, 2]),
          Uint8List.fromList(<int>[3, 4]),
        ]),
        maxBytes: 4,
      );
      expect(bytes, <int>[1, 2, 3, 4]);
      await expectLater(
        ProjectFileService.readBoundedStream(
          Stream<Uint8List>.fromIterable(<Uint8List>[
            Uint8List.fromList(<int>[1, 2, 3]),
            Uint8List.fromList(<int>[4, 5]),
          ]),
          maxBytes: 4,
        ),
        throwsFormatException,
      );
    });

    test('rejects an invalid size limit', () {
      expect(
        () => ProjectFileService.validateImageData(
          name: 'image.png',
          extension: 'png',
          bytes: Uint8List.fromList(<int>[1]),
          maxBytes: 0,
        ),
        throwsArgumentError,
      );
    });
  });
}
