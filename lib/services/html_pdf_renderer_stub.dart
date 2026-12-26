import 'dart:typed_data';

/// Flutter Web keeps the standalone HTML export as the fidelity-preserving
/// route. The user can open that file in the browser and use its print control;
/// this stub deliberately does not pretend to create a PDF without a renderer.
Future<Uint8List?> renderHtmlPresentationToPdf({required String html}) async => null;


/// Placeholder used by non-web platforms to keep the conditional export API aligned.
class HtmlPrintTarget {
  const HtmlPrintTarget();
}

/// Desktop/mobile renderers use their native PDF pipeline instead.
HtmlPrintTarget? openHtmlPrintWindow() => null;

Future<bool> printHtmlPresentation({
  required String html,
  required HtmlPrintTarget? target,
}) async => false;
