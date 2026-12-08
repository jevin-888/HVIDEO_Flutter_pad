import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_config.dart';
import '../core/app_theme.dart';
import '../core/system_settings_service.dart';
import '../data/api_response.dart';
import '../data/mobile_control_repository.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.initialConfig,
    this.systemSettings = const SystemSettingsService(),
  });

  final AppConfig initialConfig;
  final SystemSettingsService systemSettings;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _ipController = TextEditingController(
    text: widget.initialConfig.serverIp,
  );
  bool _testing = false;
  bool _openingWifiSettings = false;
  String? _message;
  late final Future<String> _appVersion = _loadAppVersion();
  late AppOrientationMode _orientationMode =
      widget.initialConfig.orientationMode;

  Future<String> _loadAppVersion() async {
    try {
      final version = await widget.systemSettings.getAppVersion();
      return version == null || version.isEmpty ? '读取失败' : version;
    } on PlatformException {
      return '读取失败';
    } on MissingPluginException {
      return '读取失败';
    }
  }

  String get _normalizedIp {
    final withoutScheme = _ipController.text.trim().replaceFirst(
      RegExp(r'^https?://', caseSensitive: false),
      '',
    );
    return withoutScheme.split('/').first.split(':').first.trim();
  }

  bool _isValidIpv4(String value) {
    final parts = value.split('.');
    if (parts.length != 4) return false;
    return parts.every((part) {
      if (part.isEmpty || !RegExp(r'^\d{1,3}$').hasMatch(part)) return false;
      final octet = int.tryParse(part);
      return octet != null && octet >= 0 && octet <= 255;
    });
  }

  AppConfig? _readConfig() {
    if (!_isValidIpv4(_normalizedIp)) return null;
    return widget.initialConfig.copyWith(
      serverIp: _normalizedIp,
      orientationMode: _orientationMode,
    );
  }

  void _clearTestResult() => setState(() => _message = null);

  Future<void> _testConnection() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final config = _readConfig();
    if (config == null) return;
    setState(() {
      _testing = true;
      _message = null;
    });
    final repository = MobileControlRepository(config);
    try {
      final status = await repository.getSystemStatus();
      if (!mounted) return;
      setState(
        () => _message = status['ready'] == false ? '网络已连接，播放器正在启动' : '连接成功',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = switch (error) {
          ApiException(:final isConnectionFailure) when isConnectionFailure =>
            '连接失败：$error',
          _ => '连接测试失败：$error',
        };
      });
    } finally {
      repository.client.close();
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _openWifiSettings() async {
    if (_openingWifiSettings) return;
    FocusScope.of(context).unfocus();
    setState(() => _openingWifiSettings = true);
    try {
      await widget.systemSettings.openWifiSettings();
    } on PlatformException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message ?? '???? Wi-Fi ??')));
    } finally {
      if (mounted) setState(() => _openingWifiSettings = false);
    }
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final config = _readConfig();
    if (config != null) Navigator.pop(context, config);
  }

  @override
  void dispose() {
    _ipController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('settings-page-tap-guard'),
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(title: const Text('连接设置')),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, viewport) {
              final landscape = viewport.maxWidth > viewport.maxHeight;
              final sideBySideButtons = viewport.maxWidth >= 560;
              return Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: landscape ? 32 : 20,
                    vertical: landscape ? 18 : 24,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Card(
                      child: Padding(
                        padding: EdgeInsets.all(landscape ? 24 : 20),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Icon(
                                Icons.settings_ethernet,
                                size: landscape ? 44 : 54,
                                color: AppColors.gold,
                              ),
                              SizedBox(height: landscape ? 8 : 12),
                              const Text(
                                'HVIDEO 服务器',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                '配置平板连接的控制服务',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textMuted),
                              ),
                              const SizedBox(height: 6),
                              FutureBuilder<String>(
                                future: _appVersion,
                                builder: (context, snapshot) => Text(
                                  '软件版本 / Version：${snapshot.data ?? '读取中…'}',
                                  key: const Key('app-version'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ),
                              SizedBox(height: landscape ? 18 : 26),
                              TextFormField(
                                key: const Key('server-ip-field'),
                                controller: _ipController,
                                keyboardType: TextInputType.url,
                                autocorrect: false,
                                enableSuggestions: false,
                                decoration: const InputDecoration(
                                  labelText: '服务器 IP',
                                  hintText: AppConfig.defaultServerIp,
                                  prefixIcon: Icon(Icons.dns_outlined),
                                ),
                                validator: (_) => _isValidIpv4(_normalizedIp)
                                    ? null
                                    : '请输入有效的 IPv4 地址',
                                onChanged: (_) => _clearTestResult(),
                              ),
                              SizedBox(height: landscape ? 14 : 18),
                              const Text(
                                '屏幕方向',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 9),
                              SegmentedButton<AppOrientationMode>(
                                key: const Key('orientation-mode-selector'),
                                showSelectedIcon: false,
                                segments: const [
                                  ButtonSegment(
                                    value: AppOrientationMode.automatic,
                                    label: Text('自动'),
                                  ),
                                  ButtonSegment(
                                    value: AppOrientationMode.landscape,
                                    label: Text('固定横屏'),
                                  ),
                                  ButtonSegment(
                                    value: AppOrientationMode.portrait,
                                    label: Text('固定竖屏'),
                                  ),
                                ],
                                selected: {_orientationMode},
                                onSelectionChanged: (selection) {
                                  setState(
                                    () => _orientationMode = selection.single,
                                  );
                                },
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                '自动模式跟随系统和重力感应；没有重力感应的平板请选择固定横屏或固定竖屏。',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              const SizedBox(height: 20),
                              OutlinedButton.icon(
                                key: const Key('wifi-settings-button'),
                                onPressed: _openingWifiSettings
                                    ? null
                                    : _openWifiSettings,
                                icon: const Icon(Icons.wifi),
                                label: Text(
                                  _openingWifiSettings
                                      ? '\u6b63\u5728\u6253\u5f00 Wi-Fi \u8bbe\u7f6e\u2026'
                                      : '\u8fde\u63a5 Wi-Fi',
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                '\u6253\u5f00\u7cfb\u7edf Wi-Fi \u9875\u9762\uff0c\u9009\u62e9\u65e0\u7ebf\u7f51\u7edc\u5e76\u8f93\u5165\u5bc6\u7801\uff1b\u8fde\u63a5\u5b8c\u6210\u540e\u6309\u8fd4\u56de\u952e\u56de\u5230\u8fd9\u91cc\u3002',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              if (_message != null) ...[
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.error_outline,
                                        color: Colors.orangeAccent,
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(child: Text(_message!)),
                                    ],
                                  ),
                                ),
                              ],
                              SizedBox(height: landscape ? 18 : 24),
                              if (sideBySideButtons)
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        key: const Key(
                                          'test-connection-button',
                                        ),
                                        onPressed: _testing
                                            ? null
                                            : _testConnection,
                                        icon: const Icon(Icons.wifi_find),
                                        label: Text(_testing ? '测试中…' : '测试连接'),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: FilledButton.icon(
                                        key: const Key('save-config-button'),
                                        onPressed: _testing ? null : _save,
                                        icon: const Icon(Icons.save_outlined),
                                        label: const Text('保存并返回'),
                                      ),
                                    ),
                                  ],
                                )
                              else ...[
                                OutlinedButton.icon(
                                  key: const Key('test-connection-button'),
                                  onPressed: _testing ? null : _testConnection,
                                  icon: const Icon(Icons.wifi_find),
                                  label: Text(_testing ? '测试中…' : '测试连接'),
                                ),
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  key: const Key('save-config-button'),
                                  onPressed: _testing ? null : _save,
                                  icon: const Icon(Icons.save_outlined),
                                  label: const Text('保存并返回'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
