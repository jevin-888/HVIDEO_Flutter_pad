import 'package:flutter/services.dart';

class SystemSettingsService {
  const SystemSettingsService();

  static const channelName = 'com.hvideo.padcontrol/system_settings';
  static const _channel = MethodChannel(channelName);

  Future<void> openWifiSettings() =>
      _channel.invokeMethod<void>('openWifiSettings');

  Future<String?> getAppVersion() =>
      _channel.invokeMethod<String>('getAppVersion');
}
