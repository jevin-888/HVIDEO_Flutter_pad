import 'package:flutter/services.dart';

import 'app_config.dart';

class OrientationController {
  const OrientationController._();

  static List<DeviceOrientation> preferredOrientations(
    AppOrientationMode mode,
  ) => switch (mode) {
    AppOrientationMode.automatic => const <DeviceOrientation>[],
    AppOrientationMode.landscape => const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ],
    AppOrientationMode.portrait => const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ],
  };

  static Future<void> apply(AppOrientationMode mode) =>
      SystemChrome.setPreferredOrientations(preferredOrientations(mode));
}
