import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'amitar_slides.dart';

Future<void> _preferLandscapeOnMobile() async {
  if (kIsWeb || (defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS)) {
    return;
  }
  try {
    await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  } on PlatformException {
    // Some embedder/desktop-shell combinations can reject orientation hints.
    // The editor remains responsive and still adapts to the available viewport.
  } catch (_) {
    // Orientation is a preference, never a reason to prevent app startup.
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _preferLandscapeOnMobile();
  final AppController controller = await AppController.create();
  runApp(AmitarSlidesApp(controller: controller));
}
