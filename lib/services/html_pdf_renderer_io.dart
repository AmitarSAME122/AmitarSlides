import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Renders the exact standalone AmitarSlides HTML document through an
/// installed Chromium-based browser. The browser's CSS print engine preserves
/// the same DOM/SVG objects, embedded fonts, layout and @media print rules as
/// the HTML presentation. Nothing is flattened by the application itself.
///
/// This desktop bridge intentionally has no network dependency and does not
/// download or bundle a browser. On Windows, Edge is preferred; Chrome and
/// Chromium are also accepted. Linux/macOS use installed Chromium browsers.
Future<Uint8List?> renderHtmlPresentationToPdf({required String html}) async {
  if (!Platform.isWindows && !Platform.isLinux && !Platform.isMacOS) return null;

  final String? browser = await _findChromiumBrowser();
  if (browser == null) return null;

  final Directory temporary = await Directory.systemTemp.createTemp('amitar-slides-html-pdf-');
  try {
    final String separator = Platform.pathSeparator;
    final File htmlFile = File('${temporary.path}${separator}presentation.html');
    final File pdfFile = File('${temporary.path}${separator}presentation.pdf');
    final Directory profile = Directory('${temporary.path}${separator}browser-profile');
    await profile.create(recursive: true);
    await htmlFile.writeAsString(html, encoding: const Utf8Codec(), flush: true);

    Future<ProcessResult> runBrowser(String headlessFlag) async {
      final List<String> arguments = <String>[
        headlessFlag,
        '--disable-gpu',
        '--no-sandbox',
        '--disable-dev-shm-usage',
        '--disable-background-networking',
        '--disable-extensions',
        '--disable-sync',
        '--disable-default-apps',
        '--no-first-run',
        '--hide-scrollbars',
        '--no-pdf-header-footer',
        '--disable-print-preview',
        '--force-device-scale-factor=1',
        '--run-all-compositor-stages-before-draw',
        '--virtual-time-budget=45000',
        '--force-color-profile=srgb',
        '--user-data-dir=${profile.path}',
        '--print-to-pdf=${pdfFile.path}',
        htmlFile.uri.toString(),
      ];
      final Process process = await Process.start(browser, arguments, runInShell: false);
      final Future<String> stdoutFuture = process.stdout.transform(const Utf8Decoder(allowMalformed: true)).join();
      final Future<String> stderrFuture = process.stderr.transform(const Utf8Decoder(allowMalformed: true)).join();
      final Future<int> exitFuture = process.exitCode;
      late final int exitCode;
      try {
        exitCode = await exitFuture.timeout(const Duration(seconds: 180));
      } on TimeoutException {
        process.kill();
        try {
          await exitFuture.timeout(const Duration(seconds: 5));
        } catch (_) {
          // The operating system may finish reaping the browser after the
          // temporary profile has been removed. The export itself is aborted.
        }
        throw TimeoutException('The installed browser did not finish HTML-to-PDF rendering within 180 seconds.');
      }
      return ProcessResult(
        process.pid,
        exitCode,
        await stdoutFuture,
        await stderrFuture,
      );
    }

    ProcessResult result;
    try {
      result = await runBrowser('--headless=new');
      if (result.exitCode != 0 || !await pdfFile.exists() || await pdfFile.length() < 1024) {
        if (await pdfFile.exists()) await pdfFile.delete();
        result = await runBrowser('--headless');
      }
    } on TimeoutException {
      rethrow;
    } catch (error) {
      throw StateError('The installed browser could not render the presentation: $error');
    }

    if (result.exitCode != 0 || !await pdfFile.exists()) {
      final String details = '${result.stderr}'.trim();
      throw StateError('The browser failed to generate the PDF (exit ${result.exitCode}). ${details.isEmpty ? result.stdout : details}');
    }
    final int outputLength = await pdfFile.length();
    if (outputLength < 1024) {
      throw StateError('The browser generated an empty or incomplete PDF ($outputLength bytes).');
    }
    final Uint8List bytes = await pdfFile.readAsBytes();
    if (bytes.length < 5 || bytes[0] != 0x25 || bytes[1] != 0x50 || bytes[2] != 0x44 || bytes[3] != 0x46 || bytes[4] != 0x2D) {
      throw const FormatException('The installed browser output is not a valid PDF document.');
    }
    return bytes;
  } finally {
    try {
      if (await temporary.exists()) await temporary.delete(recursive: true);
    } catch (_) {
      // A stale temporary directory is harmless; no user document is stored there.
    }
  }
}

Future<String?> _findChromiumBrowser() async {
  final List<String> candidates = <String>[];
  if (Platform.isWindows) {
    // Windows environment variable names are case-insensitive, but Dart's
    // Platform.environment map preserves the host spelling. Normalize keys so
    // installations with `ProgramFiles` rather than uppercase names resolve.
    final Map<String, String> environment = <String, String>{
      for (final MapEntry<String, String> entry in Platform.environment.entries)
        entry.key.toUpperCase(): entry.value,
    };
    for (final String variable in <String>['PROGRAMFILES(X86)', 'PROGRAMFILES', 'LOCALAPPDATA']) {
      final String? root = environment[variable];
      if (root == null || root.trim().isEmpty) continue;
      candidates.add('$root${Platform.pathSeparator}Microsoft${Platform.pathSeparator}Edge${Platform.pathSeparator}Application${Platform.pathSeparator}msedge.exe');
      candidates.add('$root${Platform.pathSeparator}Google${Platform.pathSeparator}Chrome${Platform.pathSeparator}Application${Platform.pathSeparator}chrome.exe');
      candidates.add('$root${Platform.pathSeparator}Chromium${Platform.pathSeparator}Application${Platform.pathSeparator}chrome.exe');
    }
  } else if (Platform.isMacOS) {
    candidates.addAll(<String>[
      '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
      '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
      '/Applications/Chromium.app/Contents/MacOS/Chromium',
    ]);
  }

  for (final String candidate in candidates) {
    if (await File(candidate).exists()) return candidate;
  }

  final List<String> commands = Platform.isWindows
      ? <String>['msedge.exe', 'chrome.exe', 'chromium.exe']
      : <String>['chromium', 'chromium-browser', 'google-chrome', 'google-chrome-stable', 'microsoft-edge', 'microsoft-edge-stable'];
  for (final String command in commands) {
    try {
      final ProcessResult lookup = await Process.run(
        Platform.isWindows ? 'where.exe' : 'which',
        <String>[command],
        runInShell: false,
      ).timeout(const Duration(seconds: 3));
      if (lookup.exitCode != 0) continue;
      final String resolved = '${lookup.stdout}'.trim().split(RegExp(r'\r?\n')).first.trim();
      if (resolved.isNotEmpty && await File(resolved).exists()) return resolved;
    } catch (_) {
      // Continue through the small, known browser executable allow-list.
    }
  }
  return null;
}


/// Browser print windows are only available on the Web target.
class HtmlPrintTarget {
  const HtmlPrintTarget();
}

HtmlPrintTarget? openHtmlPrintWindow() => null;

Future<bool> printHtmlPresentation({
  required String html,
  required HtmlPrintTarget? target,
}) async => false;
