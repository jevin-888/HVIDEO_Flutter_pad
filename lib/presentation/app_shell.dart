import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/app_theme.dart';
import '../core/hidden_tap_sequence.dart';
import '../data/player_connection.dart';
import 'control_page.dart';
import 'media_page.dart';
import 'scene_page.dart';
import 'settings_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.config,
    required this.onConfigChanged,
    this.connection,
  });

  final AppConfig config;
  final Future<void> Function(AppConfig config) onConfigChanged;
  final PlayerConnection? connection;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  late final PlayerConnection _connection =
      widget.connection ?? PlayerConnection(widget.config);
  final HiddenTapSequence _hiddenSettingsSequence = HiddenTapSequence();
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_connection.reconnect());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_connection.resume());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _connection.pause();
    }
  }

  void _handleHiddenSettingsTap() {
    if (_hiddenSettingsSequence.registerTap()) {
      unawaited(_openSettings());
    }
  }

  Future<void> _openSettings() async {
    _hiddenSettingsSequence.reset();
    final updated = await Navigator.of(context).push<AppConfig>(
      MaterialPageRoute(
        builder: (context) => SettingsPage(initialConfig: widget.config),
      ),
    );
    if (!mounted || updated == null) return;
    await widget.onConfigChanged(updated);
    if (mounted && updated.baseUrl == widget.config.baseUrl) {
      await _connection.reconnect();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _connection,
    builder: (context, _) => _buildShell(context),
  );

  Widget _buildShell(BuildContext context) {
    final mediaSize = MediaQuery.sizeOf(context);
    final compact = mediaSize.width < 600;
    final landscapeMedia =
        mediaSize.width > mediaSize.height && _index == 0 && _connection.online;
    return Scaffold(
      appBar: landscapeMedia
          ? null
          : AppBar(
              toolbarHeight: compact ? 48 : 52,
              titleSpacing: compact ? 10 : 18,
              title: Row(
                children: [
                  GestureDetector(
                    key: const Key('hidden-settings-trigger'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _handleHiddenSettingsTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.connected_tv, color: AppColors.gold),
                          const SizedBox(width: 9),
                          Text(
                            'HVIDEO',
                            style: TextStyle(
                              fontSize: compact ? 19 : 21,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
      body: Column(
        children: [
          if (!_connection.online)
            SafeArea(
              bottom: false,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Text(
                    widget.config.serverIp,
                    key: const Key('player-address'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_connection.message)),
                  TextButton.icon(
                    onPressed: () => unawaited(_connection.reconnect()),
                    icon: const Icon(Icons.refresh),
                    label: const Text('重新连接'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _connection.online
                ? IndexedStack(
                    key: ValueKey(_connection.revision),
                    index: _index,
                    children: [
                      MediaPage(
                        repository: _connection.repository,
                        active: _index == 0,
                        onHiddenSettingsTap: landscapeMedia
                            ? _handleHiddenSettingsTap
                            : null,
                      ),
                      ControlPage(
                        repository: _connection.repository,
                        active: _index == 1,
                      ),
                      ScenePage(repository: _connection.repository),
                    ],
                  )
                : Center(
                    child: Text(
                      '${_connection.message}\n恢复连接后将自动刷新控制数据',
                      textAlign: TextAlign.center,
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        height: compact ? 66 : 74,
        backgroundColor: const Color(0xFF111111),
        indicatorColor: AppColors.gold.withValues(alpha: 0.18),
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.videocam_outlined),
            selectedIcon: Icon(Icons.videocam),
            label: '视频',
          ),
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: '中控',
          ),
          NavigationDestination(
            icon: Icon(Icons.layers_outlined),
            selectedIcon: Icon(Icons.layers),
            label: '场景',
          ),
        ],
      ),
    );
  }
}
