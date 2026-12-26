import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// A print tab opened synchronously from the user's export/print gesture.
/// The final standalone HTML deck is written to a Blob URL so the browser's
/// own CSS print engine preserves the DOM, SVG, fonts and percentage geometry.
/// The Web target returns PDF bytes through the browser print dialog instead
/// of this API. This no-op keeps the conditional-import surface identical to
/// the desktop renderer; [printHtmlPresentation] is the supported Web path.
Future<Uint8List?> renderHtmlPresentationToPdf({required String html}) async => null;

class HtmlPrintTarget {
  const HtmlPrintTarget(this.window);

  final web.Window window;
}

HtmlPrintTarget? openHtmlPrintWindow() {
  try {
    final web.Window? opened = web.window.open(
      'about:blank',
      '_blank',
      'popup=yes,width=1280,height=820',
    );
    return opened == null ? null : HtmlPrintTarget(opened);
  } catch (_) {
    return null;
  }
}

Future<bool> printHtmlPresentation({
  required String html,
  required HtmlPrintTarget? target,
}) async {
  if (target == null || html.trim().isEmpty) return false;
  String? objectUrl;
  try {
    final web.Blob blob = web.Blob(
      <web.BlobPart>[html.toJS].toJS,
      web.BlobPropertyBag(type: 'text/html;charset=utf-8'),
    );
    objectUrl = web.URL.createObjectURL(blob);
    target.window.location.href = objectUrl;

    // Wait for the Blob document itself, not a guessed delay. This prevents a
    // fast click-to-print from capturing the initial about:blank page.
    bool documentReady = false;
    for (int attempt = 0; attempt < 300; attempt++) {
      if (target.window.location.href == objectUrl &&
          target.window.document.readyState == 'complete') {
        documentReady = true;
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!documentReady) return false;

    // Wait for embedded Persian/Latin font faces and the resulting layout pass
    // before invoking the browser's vector print pipeline.
    await target.window.document.fonts.ready.toDart.timeout(
      const Duration(seconds: 30),
    );
    await Future<void>.delayed(const Duration(milliseconds: 180));
    target.window.focus();
    target.window.print();
    return true;
  } catch (_) {
    try {
      target.window.close();
    } catch (_) {
      // Keep failure reporting in the caller; the browser may already have closed the tab.
    }
    return false;
  } finally {
    if (objectUrl != null) {
      try {
        web.URL.revokeObjectURL(objectUrl);
      } catch (_) {
        // Revocation is best-effort; the print document remains open in its own tab.
      }
    }
  }
}
