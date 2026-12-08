import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_theme.dart';
import '../../data/models.dart';

enum PlaybackControl { playPause, volumeDown, mute, volumeUp, replay, seek }

class PlaybackBar extends StatelessWidget {
  const PlaybackBar({
    super.key,
    required this.status,
    required this.busyControls,
    required this.onPlayPause,
    required this.onVolumeDown,
    required this.onMute,
    required this.onVolumeUp,
    required this.onReplay,
    this.seekKey,
    this.onSeek,
  });

  final PlaybackStatus status;
  final Set<PlaybackControl> busyControls;
  final VoidCallback onPlayPause;
  final VoidCallback onVolumeDown;
  final VoidCallback onMute;
  final VoidCallback onVolumeUp;
  final VoidCallback onReplay;
  final Key? seekKey;
  final ValueChanged<double>? onSeek;

  @override
  Widget build(BuildContext context) {
    final controls =
        <
          ({
            PlaybackControl control,
            IconData icon,
            String label,
            VoidCallback action,
            Color color,
            String? iconTrailingText,
          })
        >[
          (
            control: PlaybackControl.playPause,
            icon: status.isPlaying
                ? Icons.pause_circle_outline
                : Icons.play_circle_outline,
            label: status.isPlaying ? '暂停' : '播放',
            action: onPlayPause,
            color: AppColors.gold,
            iconTrailingText: null,
          ),
          (
            control: PlaybackControl.volumeDown,
            icon: Icons.volume_down,
            label: '音量-',
            action: onVolumeDown,
            color: AppColors.gold,
            iconTrailingText: null,
          ),
          (
            control: PlaybackControl.mute,
            icon: status.isMuted ? Icons.volume_off : Icons.volume_up,
            label: status.isMuted ? '取消静音' : '静音',
            action: onMute,
            color: status.isMuted ? Colors.redAccent : AppColors.gold,
            iconTrailingText: '${(status.volume * 100).round()}%',
          ),
          (
            control: PlaybackControl.volumeUp,
            icon: Icons.volume_up,
            label: '音量+',
            action: onVolumeUp,
            color: AppColors.gold,
            iconTrailingText: null,
          ),
          (
            control: PlaybackControl.replay,
            icon: Icons.replay,
            label: '重播',
            action: onReplay,
            color: AppColors.gold,
            iconTrailingText: null,
          ),
        ];
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFF151515),
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 450;
            return Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 4 : 10,
                vertical: compact ? 6 : 9,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      status.title.isEmpty ? '等待播放' : '正在播放：${status.title}',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  _SeekBar(key: seekKey, status: status, onSeek: onSeek),
                  Row(
                    children: [
                      for (final item in controls)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 2 : 4,
                            ),
                            child: _PlaybackButton(
                              icon: item.icon,
                              label: item.label,
                              color: item.color,
                              compact: compact,
                              busy: busyControls.contains(item.control),
                              iconTrailingText: item.iconTrailingText,
                              onTap: item.action,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SeekBar extends StatefulWidget {
  const _SeekBar({super.key, required this.status, required this.onSeek});

  final PlaybackStatus status;
  final ValueChanged<double>? onSeek;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _dragPosition;

  @override
  void didUpdateWidget(covariant _SeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onSeek == null) _dragPosition = null;
  }

  String _formatTime(double seconds) {
    final total = seconds.floor();
    final minutes = (total ~/ 60).toString().padLeft(2, '0');
    final remainder = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$remainder';
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final duration = status.duration.isFinite && status.duration > 0
        ? status.duration
        : 0.0;
    final position = _dragPosition ?? status.position;
    final value = position.isFinite ? position.clamp(0.0, duration) : 0.0;
    return Row(
      children: [
        Expanded(
          child: Slider(
            value: value,
            max: duration > 0 ? duration : 1,
            semanticFormatterCallback: _formatTime,
            onChanged: widget.onSeek == null
                ? null
                : (position) => setState(() => _dragPosition = position),
            onChangeEnd: widget.onSeek == null
                ? null
                : (position) {
                    setState(() => _dragPosition = null);
                    widget.onSeek?.call(position);
                  },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Text('${_formatTime(value)} / ${_formatTime(duration)}'),
        ),
      ],
    );
  }
}

class _PlaybackButton extends StatefulWidget {
  const _PlaybackButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.compact,
    required this.busy,
    required this.onTap,
    this.iconTrailingText,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool compact;
  final bool busy;
  final VoidCallback onTap;
  final String? iconTrailingText;

  @override
  State<_PlaybackButton> createState() => _PlaybackButtonState();
}

class _PlaybackButtonState extends State<_PlaybackButton>
    with SingleTickerProviderStateMixin {
  static const _minimumTouchHeight = 48.0;
  static const _compactIconSize = 21.0;
  static const _tabletIconSize = 23.0;
  static const _verticalPadding = 5.0;

  late final AnimationController _sweepController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  void _handleTapDown(TapDownDetails details) {
    if (widget.busy) return;
    _setPressed(true);
    _sweepController.forward(from: 0);
    HapticFeedback.selectionClick();
  }

  @override
  void dispose() {
    _sweepController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final iconSize = widget.compact ? _compactIconSize : _tabletIconSize;
    final glow = widget.color.withValues(alpha: _pressed ? 0.42 : 0.12);
    return Semantics(
      button: true,
      label: widget.label,
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: _minimumTouchHeight),
          decoration: BoxDecoration(
            color: _pressed
                ? widget.color.withValues(alpha: 0.11)
                : AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _pressed
                  ? widget.color.withValues(alpha: 0.55)
                  : AppColors.divider,
            ),
            boxShadow: [
              BoxShadow(
                color: glow,
                blurRadius: _pressed ? 18 : 8,
                spreadRadius: _pressed ? 1 : 0,
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.busy ? null : widget.onTap,
              onTapDown: _handleTapDown,
              onTapUp: (_) => _setPressed(false),
              onTapCancel: () => _setPressed(false),
              splashColor: widget.color.withValues(alpha: 0.24),
              highlightColor: widget.color.withValues(alpha: 0.10),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _sweepController,
                        builder: (context, child) {
                          final left = -0.45 + (_sweepController.value * 1.9);
                          return FractionalTranslation(
                            translation: Offset(left, 0),
                            child: child,
                          );
                        },
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: 0.36,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    Colors.white.withValues(alpha: 0.16),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: _verticalPadding,
                      horizontal: 2,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 160),
                          child: widget.busy
                              ? SizedBox(
                                  key: const ValueKey('busy'),
                                  width: iconSize,
                                  height: iconSize,
                                  child: Padding(
                                    padding: const EdgeInsets.all(3),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: widget.color,
                                    ),
                                  ),
                                )
                              : Row(
                                  key: ValueKey(
                                    '${widget.icon}-${widget.iconTrailingText}',
                                  ),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      widget.icon,
                                      color: widget.color,
                                      size: iconSize,
                                    ),
                                    if (widget.iconTrailingText != null) ...[
                                      SizedBox(width: widget.compact ? 3 : 5),
                                      Text(
                                        widget.iconTrailingText!,
                                        key: const Key(
                                          'mute-volume-percentage',
                                        ),
                                        style: TextStyle(
                                          color: widget.color,
                                          fontSize: widget.compact ? 10 : 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                        ),
                        const SizedBox(height: 3),
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 140),
                          style: TextStyle(
                            color: _pressed ? widget.color : Colors.white,
                            fontSize: widget.compact ? 11 : 12,
                          ),
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
