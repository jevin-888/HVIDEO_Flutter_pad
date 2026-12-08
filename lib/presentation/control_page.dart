import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../data/mobile_control_repository.dart';
import '../data/models.dart';
import 'widgets/top_message.dart';

class ControlPage extends StatefulWidget {
  const ControlPage({super.key, required this.repository, this.active = true});

  final MobileControlRepository repository;
  final bool active;

  @override
  State<ControlPage> createState() => _ControlPageState();
}

class _ControlPageState extends State<ControlPage> {
  ControlConfig? _config;
  bool _loading = true;
  String? _error;
  int _temperature = 26;
  String _hvacMode = 'cool';
  int _fanSpeed = 3;
  bool _hvacOn = true;
  double _outputBrightness = 128;
  final Map<String, bool> _lights = {};
  String? _deviceAction;
  bool _deviceBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ControlPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final config = await widget.repository.getControlConfig();
      final hvacRaw = config.hvac.raw;
      final lightingRaw = config.lighting.raw;
      final dimmerRaw = lightingRaw['dimmer'] is Map
          ? Map<String, dynamic>.from(lightingRaw['dimmer'] as Map)
          : const <String, dynamic>{};
      if (!mounted) return;
      setState(() {
        _config = config;
        _temperature = (hvacRaw['default_temperature'] as num?)?.toInt() ?? 26;
        _hvacMode = (hvacRaw['default_mode'] ?? 'cool').toString();
        _fanSpeed = (hvacRaw['default_fan_speed'] as num?)?.toInt() ?? 3;
        _outputBrightness = _initialOutputBrightness(dimmerRaw);
        _lights
          ..clear()
          ..addEntries(
            config.lighting.items.map(
              (item) => MapEntry(item.id, item.defaultOn),
            ),
          );
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _execute(String region, ControlButtonConfig button) async {
    // Bindings may change after this page loads. The player executes the
    // latest configuration for the button ID and reports missing bindings.
    try {
      await widget.repository.executeFunctionButton(
        region: region,
        buttonId: button.id,
        functionCount: button.functions.length,
      );
      return true;
    } catch (error) {
      _showConnectionFailure(error);
      return false;
    }
  }

  void _showConnectionFailure(Object error) {
    if (mounted) showControlError(context, error);
  }

  Future<void> _setOutputBrightness(double value) async {
    try {
      await widget.repository.setOutputBrightness(value.round());
    } catch (error) {
      _showConnectionFailure(error);
    }
  }

  double _initialOutputBrightness(Map<String, dynamic> dimmerConfig) {
    final rawOutput = dimmerConfig['default_output_value'];
    if (rawOutput is num) {
      return rawOutput.toDouble().clamp(0, 255);
    }
    final legacyPercent =
        (dimmerConfig['default_value'] as num?)?.toDouble() ?? 50;
    return (legacyPercent.clamp(0, 100) * 255 / 100).roundToDouble();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return _ControlError(message: _error!, onRetry: _load);
    }
    final config = _config!;
    final regions = <(String, Widget)>[
      if (config.hvac.enabled) (config.hvac.title, _buildHvac(config.hvac)),
      if (config.lighting.enabled)
        (config.lighting.title, _buildLighting(config.lighting)),
      if (config.devices.enabled)
        (config.devices.title, _buildDevices(config.devices)),
    ];
    if (regions.isEmpty) {
      return const Center(
        child: Text(
          '暂无可用中控功能',
          style: TextStyle(color: AppColors.textMuted, fontSize: 18),
        ),
      );
    }
    return DefaultTabController(
      length: regions.length,
      child: Column(
        children: [
          Material(
            color: AppColors.surface,
            child: TabBar(
              indicatorColor: AppColors.gold,
              labelColor: AppColors.gold,
              tabs: [for (final region in regions) Tab(text: region.$1)],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [for (final region in regions) region.$2],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHvac(ControlRegionConfig region) {
    final minTemp = (region.raw['temperature_min'] as num?)?.toInt() ?? 16;
    final maxTemp = (region.raw['temperature_max'] as num?)?.toInt() ?? 32;
    final tempDown = region.items
        .where((item) => item.id == 'temp_down')
        .firstOrNull;
    final tempUp = region.items
        .where((item) => item.id == 'temp_up')
        .firstOrNull;
    final buttons = region.items
        .where((item) => item.enabled && item.kind != 'temperature')
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final landscape =
            constraints.maxWidth > constraints.maxHeight &&
            constraints.maxWidth >= 800;
        final temperatureControl = _buildTemperatureControl(
          minTemp: minTemp,
          maxTemp: maxTemp,
          tempDown: tempDown,
          tempUp: tempUp,
          compact: landscape,
        );
        final buttonGrid = _buildHvacButtonGrid(buttons, compact: landscape);

        if (landscape) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 4,
                  child: _SectionCard(
                    title: '温度',
                    icon: Icons.thermostat,
                    compact: true,
                    expandChild: true,
                    child: temperatureControl,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 6,
                  child: _SectionCard(
                    title: '空调控制',
                    icon: Icons.ac_unit,
                    compact: true,
                    expandChild: true,
                    child: buttonGrid,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            _SectionCard(
              title: '温度',
              icon: Icons.thermostat,
              child: temperatureControl,
            ),
            const SizedBox(height: 12),
            _SectionCard(title: '空调控制', icon: Icons.ac_unit, child: buttonGrid),
          ],
        );
      },
    );
  }

  Widget _buildTemperatureControl({
    required int minTemp,
    required int maxTemp,
    required ControlButtonConfig? tempDown,
    required ControlButtonConfig? tempUp,
    required bool compact,
  }) {
    final diameter = compact ? 108.0 : 124.0;
    final maxGap = compact ? 56.0 : 108.0;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: diameter + 2 * (_RoundAction.size(compact) + maxGap),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _RoundAction(
              icon: Icons.remove,
              compact: compact,
              enabled: tempDown?.enabled != false && _temperature > minTemp,
              onPressed: () {
                setState(() => _temperature--);
                if (tempDown != null) _execute('hvac', tempDown);
              },
            ),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: diameter),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF111820),
                      border: Border.all(color: AppColors.gold, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.gold.withValues(alpha: 0.2),
                          blurRadius: compact ? 12 : 16,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        '$_temperature\u00B0',
                        style: TextStyle(
                          fontSize: compact ? 32 : 36,
                          fontWeight: FontWeight.w800,
                          color: AppColors.gold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _RoundAction(
              icon: Icons.add,
              compact: compact,
              enabled: tempUp?.enabled != false && _temperature < maxTemp,
              onPressed: () {
                setState(() => _temperature++);
                if (tempUp != null) _execute('hvac', tempUp);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHvacButtonGrid(
    List<ControlButtonConfig> buttons, {
    required bool compact,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = compact
          ? (constraints.maxWidth >= 520 ? 3 : 2)
          : constraints.maxWidth > 760
          ? 4
          : constraints.maxWidth > 440
          ? 3
          : 2;
      Widget buildGrid() => GridView.builder(
        shrinkWrap: !compact,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: buttons.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: compact ? 10 : 12,
          crossAxisSpacing: compact ? 10 : 12,
          mainAxisExtent: compact ? 56 : 76,
        ),
        itemBuilder: (context, index) {
          final button = buttons[index];
          final selected = button.kind == 'mode'
              ? (button.mode ?? button.id) == _hvacMode
              : button.kind == 'fan'
              ? button.speed == _fanSpeed
              : button.kind == 'power' && _hvacOn;
          return _ControlTile(
            label: button.label,
            icon: _hvacIcon(button),
            selected: selected,
            compact: compact,
            onTap: () {
              setState(() {
                if (button.kind == 'mode') {
                  _hvacMode = button.mode ?? button.id;
                }
                if (button.kind == 'fan') _fanSpeed = button.speed ?? 1;
                if (button.kind == 'power') _hvacOn = true;
              });
              _execute('hvac', button);
            },
          );
        },
      );

      if (!compact) return buildGrid();
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: constraints.maxWidth.clamp(0, 580).toDouble(),
          ),
          child: buildGrid(),
        ),
      );
    },
  );

  Widget _buildLighting(ControlRegionConfig region) {
    final dimmerRaw = region.raw['dimmer'] is Map
        ? Map<String, dynamic>.from(region.raw['dimmer'] as Map)
        : const <String, dynamic>{};
    final dimmerEnabled = dimmerRaw['enabled'] != false;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _SectionCard(
          title: '灯光开关',
          icon: Icons.lightbulb_outline,
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final item in region.items.where((item) => item.enabled))
                SizedBox(
                  width: 210,
                  child: SwitchListTile(
                    value: _lights[item.id] ?? false,
                    title: Text(item.label),
                    activeThumbColor: AppColors.gold,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: AppColors.divider),
                    ),
                    onChanged: (value) {
                      setState(() => _lights[item.id] = value);
                      _execute('lighting', item);
                    },
                  ),
                ),
            ],
          ),
        ),
        if (dimmerEnabled) ...[
          const SizedBox(height: 16),
          _SectionCard(
            title: '输出亮度',
            icon: Icons.brightness_6,
            child: Column(
              children: [
                Text(
                  '${_outputBrightness.round()}',
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: AppColors.gold,
                  ),
                ),
                Slider(
                  value: _outputBrightness,
                  min: 0,
                  max: 255,
                  divisions: 255,
                  label: '${_outputBrightness.round()}',
                  onChanged: (value) =>
                      setState(() => _outputBrightness = value),
                  onChangeEnd: _setOutputBrightness,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDevices(ControlRegionConfig region) {
    final items = region.items.where((item) => item.enabled).toList();
    if (items.isEmpty) {
      return const Center(child: Text('暂无设备按钮，请在后台配置'));
    }
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_deviceBusy) const LinearProgressIndicator(),
          _SectionCard(
            title: region.title,
            icon: Icons.devices_outlined,
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: constraints.maxWidth >= 900 ? 4 : 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 100,
              ),
              itemBuilder: (context, index) {
                final item = items[index];
                return _ControlTile(
                  label: item.label,
                  icon: Icons.touch_app_outlined,
                  selected: _deviceAction == item.id,
                  onTap: _deviceBusy ? null : () => _executeDevice(item),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _executeDevice(ControlButtonConfig item) async {
    if (_deviceBusy) return;
    setState(() => _deviceBusy = true);
    final sent = await _execute('projector', item);
    if (!mounted) return;
    setState(() {
      _deviceBusy = false;
      if (sent) _deviceAction = item.id;
    });
  }

  IconData _hvacIcon(ControlButtonConfig button) {
    if (button.kind == 'fan') return Icons.air;
    if (button.kind == 'power') return Icons.power_settings_new;
    if (button.mode == 'heat') return Icons.wb_sunny_outlined;
    return Icons.ac_unit;
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.compact = false,
    this.expandChild = false,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final bool compact;

  final bool expandChild;

  @override
  Widget build(BuildContext context) {
    final content = <Widget>[
      Row(
        children: [
          Icon(icon, color: AppColors.gold, size: compact ? 21 : 24),
          SizedBox(width: compact ? 7 : 8),
          Text(
            title,
            style: TextStyle(
              fontSize: compact ? 16 : 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      SizedBox(height: compact ? 10 : 16),
      if (expandChild) Expanded(child: child) else child,
    ];
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: content,
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.enabled,
    required this.onPressed,
    this.compact = false,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;
  final bool compact;

  static double size(bool compact) => compact ? 48 : 56;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    onPressed: enabled ? onPressed : null,
    icon: Icon(icon),
    iconSize: compact ? 26 : 30,
    padding: EdgeInsets.zero,
    constraints: BoxConstraints.tightFor(
      width: size(compact),
      height: size(compact),
    ),
  );
}

class _ControlTile extends StatelessWidget {
  const _ControlTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: selected
            ? AppColors.gold.withValues(alpha: 0.17)
            : const Color(0xFF141414),
        border: Border.all(
          color: selected ? AppColors.gold : AppColors.divider,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: compact ? 21 : 24,
            color: selected ? AppColors.gold : Colors.white70,
          ),
          SizedBox(width: compact ? 7 : 9),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: compact ? 14 : 16),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ControlError extends StatelessWidget {
  const _ControlError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off, size: 56, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text('中控配置加载失败\n$message', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('重试'),
          ),
        ],
      ),
    ),
  );
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
