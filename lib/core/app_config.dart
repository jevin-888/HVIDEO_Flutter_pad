import 'package:shared_preferences/shared_preferences.dart';

enum AppOrientationMode {
  automatic('automatic'),
  landscape('landscape'),
  portrait('portrait');

  const AppOrientationMode(this.storageValue);

  final String storageValue;

  static AppOrientationMode fromStorage(String? value) => values.firstWhere(
    (mode) => mode.storageValue == value,
    orElse: () => automatic,
  );
}

class AppConfig {
  const AppConfig({
    this.serverIp = defaultServerIp,
    this.orientationMode = AppOrientationMode.automatic,
  });

  static const String defaultServerIp = '192.168.1.131';
  static const int port = 8081;
  static const _serverIpKey = 'server_ip';
  static const _orientationModeKey = 'orientation_mode';
  static const _legacyPortKey = 'server_port';

  final String serverIp;
  final AppOrientationMode orientationMode;

  String get authority => '$serverIp:$port';
  String get origin => 'http://$authority';
  String get baseUrl => '$origin/api/v1';

  AppConfig copyWith({String? serverIp, AppOrientationMode? orientationMode}) =>
      AppConfig(
        serverIp: serverIp ?? this.serverIp,
        orientationMode: orientationMode ?? this.orientationMode,
      );

  static Future<AppConfig> load() async {
    final preferences = await SharedPreferences.getInstance();
    return AppConfig(
      serverIp: preferences.getString(_serverIpKey) ?? defaultServerIp,
      orientationMode: AppOrientationMode.fromStorage(
        preferences.getString(_orientationModeKey),
      ),
    );
  }

  Future<void> save() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_serverIpKey, serverIp);
    await preferences.setString(
      _orientationModeKey,
      orientationMode.storageValue,
    );
    await preferences.remove(_legacyPortKey);
  }
}
