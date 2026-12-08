import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../data/mobile_control_repository.dart';
import '../data/models.dart';
import 'widgets/media_card.dart';
import 'widgets/playback_bar.dart';
import 'widgets/top_message.dart';

class MediaPage extends StatefulWidget {
  const MediaPage({
    super.key,
    required this.repository,
    required this.active,
    this.onHiddenSettingsTap,
  });

  final MobileControlRepository repository;
  final bool active;
  final VoidCallback? onHiddenSettingsTap;

  @override
  State<MediaPage> createState() => _MediaPageState();
}

class _MediaPageState extends State<MediaPage> {
  MediaKind _kind = MediaKind.video;
  List<MediaItem> _items = const [];
  String _category = '全部';
  List<Playlist> _playlists = const [];
  Map<String, List<Playlist>> _playlistMembership = const {};
  String? _playlistId;
  bool _playlistsUnavailable = false;
  int _mediaLoadId = 0;
  final ValueNotifier<PlaybackStatus> _statusNotifier = ValueNotifier(
    const PlaybackStatus(),
  );
  MediaItem? _selected;
  MediaItem? _pendingPlay;
  UsbPlaybackMode _usbMode = UsbPlaybackMode.sequence;
  int _videoLayerId = 1;
  int _imageLayerId = 60;
  List<LayerInfo> _videoLayers = const [];
  bool _loading = true;
  bool _mediaCommandBusy = false;
  bool _statusRequestInFlight = false;
  final Set<PlaybackControl> _busyControls = <PlaybackControl>{};
  double? _systemVolume;
  String? _error;
  Timer? _poller;

  @override
  void initState() {
    super.initState();
    _initialize();
    if (widget.active) _startPolling();
  }

  @override
  void didUpdateWidget(covariant MediaPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    if (widget.active) {
      _startPolling();
      unawaited(_refreshStatus(silent: true));
    } else {
      _stopPolling();
    }
  }

  void _startPolling() {
    _poller ??= Timer.periodic(
      const Duration(seconds: 3),
      (_) => _refreshStatus(silent: true),
    );
  }

  void _stopPolling() {
    _poller?.cancel();
    _poller = null;
  }

  @override
  void dispose() {
    _stopPolling();
    _statusNotifier.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    final loadId = ++_mediaLoadId;
    final kind = _kind;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final layers = await widget.repository.getLayers();
      if (!mounted) return;
      _videoLayers = layers.where((item) => item.type == 'video').toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      final imageLayer = layers
          .where((item) => item.type == 'image')
          .firstOrNull;
      if (!_videoLayers.any((item) => item.id == _videoLayerId)) {
        _videoLayerId = _videoLayers.firstOrNull?.id ?? 1;
      }
      _imageLayerId = imageLayer?.id ?? 60;
      await Future.wait([
        if (loadId == _mediaLoadId) _loadMediaInternal(loadId, kind),
        _refreshStatus(silent: true),
        _refreshSystemVolume(),
      ]);
    } catch (error) {
      if (mounted && loadId == _mediaLoadId) _error = error.toString();
    } finally {
      if (mounted && loadId == _mediaLoadId) setState(() => _loading = false);
    }
  }

  Future<void> _loadMedia() async {
    final loadId = ++_mediaLoadId;
    final kind = _kind;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _loadMediaInternal(loadId, kind);
    } catch (error) {
      if (mounted && loadId == _mediaLoadId) _error = error.toString();
    } finally {
      if (mounted && loadId == _mediaLoadId) setState(() => _loading = false);
    }
  }

  Future<void> _loadMediaInternal(int loadId, MediaKind kind) async {
    final items = await widget.repository.getMaterials(kind);
    if (!mounted || loadId != _mediaLoadId) return;
    var playlists = const <Playlist>[];
    var unavailable = false;
    final membership = <String, List<Playlist>>{};
    if (kind == MediaKind.video) {
      try {
        playlists = await widget.repository.getPlaylists();
        for (final playlist in playlists) {
          if (!mounted || loadId != _mediaLoadId) return;
          final paths = await widget.repository.getVideoPlaylistPaths(
            playlist.id,
          );
          for (final path in paths.map(_playlistPath).toSet()) {
            (membership[path] ??= []).add(playlist);
          }
        }
      } catch (_) {
        unavailable = true;
        playlists = const [];
        membership.clear();
      }
    }
    if (!mounted || loadId != _mediaLoadId) return;
    setState(() {
      _items = items;
      _category = '全部';
      _playlists = playlists;
      _playlistMembership = membership;
      _playlistsUnavailable = unavailable;
      if (!playlists.any((playlist) => playlist.id == _playlistId)) {
        _playlistId = null;
      }
    });
  }

  Future<void> _refreshSystemVolume() async {
    final volume = await widget.repository.getSystemVolume();
    if (!mounted) return;
    setState(() => _systemVolume = volume);
  }

  Future<void> _refreshStatus({bool silent = false}) async {
    if (_statusRequestInFlight || (!widget.active && silent)) return;
    _statusRequestInFlight = true;
    final layerId = _videoLayerId;
    try {
      var status = await widget.repository.getVideoStatus(layerId);
      if (!mounted || layerId != _videoLayerId) return;
      final previous = _statusNotifier.value;
      if (!status.hasMuteState) {
        status = status.copyWith(
          isMuted: previous.isMuted,
          hasMuteState: previous.hasMuteState,
        );
      }
      final pathChanged = _normalize(previous.path) != _normalize(status.path);
      if (!previous.hasSameUiState(status)) {
        _statusNotifier.value = status;
      }
      if (pathChanged) {
        setState(() {
          if (!_mediaCommandBusy) {
            _selected = _itemForPath(status.path);
          }
        });
      }
    } catch (error) {
      if (!silent) _showConnectionFailure(error);
    } finally {
      _statusRequestInFlight = false;
      if (mounted && layerId != _videoLayerId) {
        unawaited(_refreshStatus(silent: true));
      }
    }
  }

  void _selectVideoLayer(int layerId) {
    if (layerId == _videoLayerId ||
        _mediaCommandBusy ||
        _busyControls.isNotEmpty) {
      return;
    }
    setState(() {
      _videoLayerId = layerId;
      _selected = null;
      _statusNotifier.value = const PlaybackStatus();
    });
    unawaited(_refreshStatus());
  }

  List<String> get _categories {
    final values =
        _items
            .map((item) => item.category)
            .where((item) => item.isNotEmpty && item != '全部')
            .toSet()
            .toList()
          ..sort();
    return ['全部', ...values];
  }

  List<MediaItem> get _visibleItems => _items.where((item) {
    final inCategory = _category == '全部' || item.category == _category;
    return inCategory &&
        (_playlistId == null ||
            (_playlistMembership[_playlistPath(item.path)]?.any(
                  (playlist) => playlist.id == _playlistId,
                ) ??
                false));
  }).toList();

  String _playlistPath(String path) => path.replaceAll('\\', '/');

  bool _isCurrent(MediaItem item) {
    final path = _statusNotifier.value.path;
    return path.isNotEmpty && _normalize(path) == _normalize(item.path);
  }

  MediaItem? _itemForPath(String path) {
    if (path.isEmpty) return null;
    final normalizedPath = _normalize(path);
    return _items
        .where((item) => _normalize(item.path) == normalizedPath)
        .firstOrNull;
  }

  bool _isSelected(MediaItem item) =>
      _selected != null ? identical(_selected, item) : _isCurrent(item);

  String _normalize(String value) => value.replaceAll('\\', '/').toLowerCase();

  Future<void> _play(MediaItem item) async {
    if (_busyControls.contains(PlaybackControl.seek)) return;
    final previousSelected = _selected;
    if (_mediaCommandBusy) {
      setState(() {
        _selected = item;
        _pendingPlay = item;
      });
      return;
    }

    setState(() {
      _mediaCommandBusy = true;
      _selected = item;
    });
    var completed = false;
    try {
      if (_kind == MediaKind.usb && item.kind != MediaKind.image) {
        final playable = _items
            .where((candidate) => candidate.kind != MediaKind.image)
            .toList();
        final index = playable.indexOf(item);
        await widget.repository.createUsbPlaylistAndPlay(
          items: playable,
          selectedIndex: index < 0 ? 0 : index,
          layerId: _videoLayerId,
          mode: _usbMode,
        );
      } else {
        await widget.repository.playMedia(
          item,
          videoLayerId: _videoLayerId,
          imageLayerId: _imageLayerId,
        );
      }
      completed = true;
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted) await _refreshStatus(silent: true);
    } catch (error) {
      if (mounted && _pendingPlay == null) {
        setState(() => _selected = previousSelected);
      }
      _showConnectionFailure(error);
    } finally {
      if (mounted) {
        final pendingPlay = _pendingPlay;
        _pendingPlay = null;
        setState(() => _mediaCommandBusy = false);
        if (completed && pendingPlay != null && !identical(pendingPlay, item)) {
          unawaited(_play(pendingPlay));
        }
      }
    }
  }

  Future<void> _runControl<T>(
    PlaybackControl control,
    Future<T> Function() command, {
    PlaybackStatus Function(PlaybackStatus current)? optimisticUpdate,
    void Function(T result)? onSuccess,
  }) async {
    if (_busyControls.contains(control)) return;
    final previous = _statusNotifier.value;
    if (optimisticUpdate != null) {
      _statusNotifier.value = optimisticUpdate(previous);
    }
    setState(() => _busyControls.add(control));
    try {
      final result = await command();
      if (!mounted) return;
      onSuccess?.call(result);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (mounted) await _refreshStatus(silent: true);
    } catch (error) {
      if (!mounted) return;
      _statusNotifier.value = previous;
      _showConnectionFailure(error);
    } finally {
      if (mounted) setState(() => _busyControls.remove(control));
    }
  }

  void _showConnectionFailure(Object error) {
    if (mounted) showControlError(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final mediaTabs = _MediaTabs(selected: _kind, onSelected: _selectKind);

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _initialize,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final visibleItems = _visibleItems;
                final columns = isLandscape
                    ? width >= 1550
                          ? 8
                          : width >= 1180
                          ? 6
                          : width >= 940
                          ? 5
                          : width >= 700
                          ? 4
                          : 3
                    : width >= 1200
                    ? 5
                    : width >= 900
                    ? 4
                    : width >= 600
                    ? 3
                    : 2;
                return CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (widget.onHiddenSettingsTap case final onSettingsTap?)
                      SliverToBoxAdapter(
                        child: _LandscapeHeader(onSettingsTap: onSettingsTap),
                      ),
                    SliverToBoxAdapter(
                      child: isLandscape
                          ? ColoredBox(
                              color: const Color(0xDD07111E),
                              child: mediaTabs,
                            )
                          : _HeroBanner(tabs: mediaTabs),
                    ),
                    if (_videoLayers.length > 1 && _kind != MediaKind.image)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('控制幕布：'),
                              for (final layer in _videoLayers)
                                ChoiceChip(
                                  label: Text(layer.name),
                                  selected: layer.id == _videoLayerId,
                                  onSelected:
                                      _mediaCommandBusy ||
                                          _busyControls.isNotEmpty
                                      ? null
                                      : (_) => _selectVideoLayer(layer.id),
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (_kind == MediaKind.usb)
                      SliverToBoxAdapter(
                        child: _UsbModes(
                          selected: _usbMode,
                          onSelected: (mode) => setState(() => _usbMode = mode),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: _CategoryBar(
                        categories: _categories,
                        selected: _category,
                        onSelected: (value) =>
                            setState(() => _category = value),
                        playlistSelector: _kind == MediaKind.video
                            ? _PlaylistFilter(
                                playlists: _playlists,
                                selectedId: _playlistId,
                                loading: _loading,
                                unavailable: _playlistsUnavailable,
                                onSelected: (id) => setState(() {
                                  _playlistId = id.isEmpty ? null : id;
                                  _category = '全部';
                                }),
                              )
                            : null,
                      ),
                    ),
                    if (_loading)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_error != null)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyState(
                          icon: Icons.cloud_off,
                          title: '连接服务器失败',
                          detail: _error!,
                          onRetry: _initialize,
                        ),
                      )
                    else if (visibleItems.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyState(
                          icon: _kind == MediaKind.usb
                              ? Icons.usb_off
                              : Icons.folder_off_outlined,
                          title: _kind == MediaKind.usb
                              ? '未发现U盘媒体'
                              : _playlistId != null
                              ? '此播放列表暂无视频'
                              : '暂无${_kind.label}素材',
                          detail: _kind == MediaKind.usb
                              ? '插入U盘后下拉刷新'
                              : _playlistId != null
                              ? '可选择其他播放列表或查看全部视频'
                              : '请在 HVIDEO 服务器中添加素材',
                          onRetry: _initialize,
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                        sliver: SliverGrid.builder(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: isLandscape
                                    ? 1.28
                                    : width >= 700
                                    ? 1.35
                                    : 1.05,
                              ),
                          itemCount: visibleItems.length,
                          itemBuilder: (context, index) {
                            final item = visibleItems[index];
                            return MediaCard(
                              item: item,
                              thumbnailUrl: item.kind == MediaKind.audio
                                  ? null
                                  : widget.repository.client
                                        .thumbnailUri(item.path)
                                        .toString(),
                              selected: _isSelected(item),
                              playlistNames:
                                  _kind == MediaKind.video &&
                                      !_playlistsUnavailable
                                  ? _playlistMembership[_playlistPath(
                                              item.path,
                                            )]
                                            ?.map((playlist) => playlist.name)
                                            .join('、') ??
                                        '未加入播放列表'
                                  : null,
                              onTap: () => _play(item),
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
        ValueListenableBuilder<PlaybackStatus>(
          valueListenable: _statusNotifier,
          builder: (context, status, _) => PlaybackBar(
            status: status.copyWith(volume: _systemVolume ?? status.volume),
            seekKey: ValueKey((_videoLayerId, status.path)),
            onSeek:
                status.canSeek &&
                    !_mediaCommandBusy &&
                    !_busyControls.contains(PlaybackControl.seek)
                ? (position) => _runControl(
                    PlaybackControl.seek,
                    () => widget.repository.seek(_videoLayerId, position),
                    optimisticUpdate: (current) =>
                        current.copyWith(position: position),
                  )
                : null,
            busyControls: _busyControls,
            onPlayPause: () {
              final shouldPause = status.isPlaying;
              _runControl(
                PlaybackControl.playPause,
                () => shouldPause
                    ? widget.repository.pause(_videoLayerId)
                    : widget.repository.resume(_videoLayerId),
                optimisticUpdate: (current) =>
                    current.copyWith(state: shouldPause ? 'paused' : 'playing'),
              );
            },
            onVolumeDown: () => _runControl<double>(
              PlaybackControl.volumeDown,
              () => widget.repository.volumeDown(_videoLayerId),
              onSuccess: (volume) => setState(() => _systemVolume = volume),
            ),
            onMute: () => _runControl(
              PlaybackControl.mute,
              () => widget.repository.toggleMute(_videoLayerId),
              optimisticUpdate: (current) => current.copyWith(
                isMuted: !current.isMuted,
                hasMuteState: true,
              ),
            ),
            onVolumeUp: () => _runControl<double>(
              PlaybackControl.volumeUp,
              () => widget.repository.volumeUp(_videoLayerId),
              onSuccess: (volume) => setState(() => _systemVolume = volume),
            ),
            onReplay: () => _runControl(
              PlaybackControl.replay,
              () => widget.repository.replay(_videoLayerId),
            ),
          ),
        ),
      ],
    );
  }

  void _selectKind(MediaKind kind) {
    if (kind == _kind) return;
    setState(() {
      _kind = kind;
      _items = const [];
      _selected = null;
      _pendingPlay = null;
      _category = '全部';
      _playlistId = null;
      _playlists = const [];
      _playlistMembership = const {};
      _playlistsUnavailable = false;
    });
    _loadMedia();
  }
}

class _LandscapeHeader extends StatelessWidget {
  const _LandscapeHeader({required this.onSettingsTap});

  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.surface,
    child: Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        key: const Key('hidden-settings-trigger'),
        behavior: HitTestBehavior.opaque,
        onTap: onSettingsTap,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.connected_tv, color: AppColors.gold, size: 22),
              SizedBox(width: 8),
              Text(
                'HVIDEO',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PlaylistFilter extends StatelessWidget {
  const _PlaylistFilter({
    required this.playlists,
    required this.selectedId,
    required this.loading,
    required this.unavailable,
    required this.onSelected,
  });

  final List<Playlist> playlists;
  final String? selectedId;
  final bool loading;
  final bool unavailable;
  final ValueChanged<String> onSelected;

  static const _triggerPadding = EdgeInsets.symmetric(horizontal: 12);
  static const _menuShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
    side: BorderSide(color: AppColors.divider),
  );

  @override
  Widget build(BuildContext context) {
    if (loading || unavailable || playlists.isEmpty) {
      return Padding(
        padding: _triggerPadding,
        child: Text(
          loading
              ? '正在读取播放列表'
              : unavailable
              ? '播放列表读取失败'
              : '暂无播放列表',
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: AppColors.textMuted),
        ),
      );
    }
    final selected = playlists
        .where((playlist) => playlist.id == selectedId)
        .firstOrNull;
    return MenuAnchor(
      style: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(AppColors.surfaceElevated),
        surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(_menuShape),
        minimumSize: WidgetStatePropertyAll(Size(180, 0)),
        maximumSize: WidgetStatePropertyAll(Size(288, 320)),
      ),
      alignmentOffset: const Offset(0, 4),
      builder: (context, controller, _) => Tooltip(
        message: '选择播放列表',
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            backgroundColor: AppColors.surface,
            foregroundColor: selected == null
                ? Theme.of(context).colorScheme.onSurface
                : AppColors.gold,
            minimumSize: const Size(0, 36),
            padding: _triggerPadding,
            shape: _menuShape,
            side: const BorderSide(color: AppColors.divider),
          ),
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.playlist_play, size: 18),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 152),
                child: Text(
                  selected?.name ?? '播放列表',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down, size: 16),
            ],
          ),
        ),
      ),
      menuChildren: [
        for (final option in [
          (id: '', name: '全部视频'),
          for (final playlist in playlists)
            (id: playlist.id, name: playlist.name),
        ])
          MenuItemButton(
            leadingIcon: Icon(
              option.id == (selectedId ?? '') ? Icons.check : null,
              size: 18,
              color: AppColors.gold,
            ),
            onPressed: () => onSelected(option.id),
            child: Text(
              option.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.tabs});

  final Widget tabs;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = width < 600 ? 220.0 : (width * 0.22).clamp(250.0, 340.0);
        return Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/city-hero.png',
                fit: BoxFit.cover,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xB0000000)],
                  ),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: height - 72),
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '领航未来，成就梦想',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            shadows: [
                              Shadow(blurRadius: 10, color: Colors.black),
                            ],
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Pilot the future, achieve the dream',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ),
                tabs,
              ],
            ),
          ],
        );
      },
    );
  }
}

class _MediaTabs extends StatelessWidget {
  const _MediaTabs({required this.selected, required this.onSelected});

  final MediaKind selected;
  final ValueChanged<MediaKind> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final kind in MediaKind.values)
            ChoiceChip(
              label: Text(kind.label),
              selected: selected == kind,
              onSelected: (_) => onSelected(kind),
            ),
        ],
      ),
    );
  }
}

class _UsbModes extends StatelessWidget {
  const _UsbModes({required this.selected, required this.onSelected});

  final UsbPlaybackMode selected;
  final ValueChanged<UsbPlaybackMode> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('播放模式：', style: TextStyle(color: AppColors.textMuted)),
          ),
          for (final mode in UsbPlaybackMode.values)
            ChoiceChip(
              label: Text(mode.label),
              selected: selected == mode,
              onSelected: (_) => onSelected(mode),
            ),
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.categories,
    required this.selected,
    required this.onSelected,
    this.playlistSelector,
  });

  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelected;
  final Widget? playlistSelector;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Row(
        children: [
          for (final category in categories) ...[
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(category),
                selected: selected == category,
                onSelected: (_) => onSelected(category),
              ),
            ),
            if (category == '全部' && playlistSelector != null) playlistSelector!,
          ],
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onRetry,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 58, color: AppColors.textMuted),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('重新加载'),
            ),
          ],
        ),
      ),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
