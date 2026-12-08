import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/app_config.dart';
import 'core/app_theme.dart';
import 'core/orientation_controller.dart';
import 'presentation/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final config = await AppConfig.load();
  await OrientationController.apply(config.orientationMode);
  runApp(HvideoPadApp(initialConfig: config));
}

class HvideoPadApp extends StatefulWidget {
  const HvideoPadApp({super.key, required this.initialConfig});

  final AppConfig initialConfig;

  @override
  State<HvideoPadApp> createState() => _HvideoPadAppState();
}

class _HvideoPadAppState extends State<HvideoPadApp> {
  late AppConfig _config = widget.initialConfig;

  Future<void> _updateConfig(AppConfig config) async {
    await config.save();
    await OrientationController.apply(config.orientationMode);
    if (mounted) setState(() => _config = config);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HVIDEO',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: AppShell(
        key: ValueKey(_config.baseUrl),
        config: _config,
        onConfigChanged: _updateConfig,
      ),
    );
  }
}
