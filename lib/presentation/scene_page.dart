import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../data/mobile_control_repository.dart';
import '../data/models.dart';
import 'widgets/top_message.dart';

class ScenePage extends StatefulWidget {
  const ScenePage({super.key, required this.repository});

  final MobileControlRepository repository;

  @override
  State<ScenePage> createState() => _ScenePageState();
}

class _ScenePageState extends State<ScenePage> {
  List<String> _scenes = const [];
  List<Playlist> _playlists = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _selectedScene;
  String? _selectedPlaylist;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.repository.getScenes(),
        widget.repository.getPlaylists(),
      ]);
      if (!mounted) return;
      setState(() {
        _scenes = results[0] as List<String>;
        _playlists = results[1] as List<Playlist>;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _switchScene(String scene) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.repository.switchScene(scene);
      if (mounted) setState(() => _selectedScene = scene);
    } catch (error) {
      _showConnectionFailure(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _playPlaylist(Playlist playlist) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.repository.playPlaylist(playlist);
      if (mounted) setState(() => _selectedPlaylist = playlist.id);
    } catch (error) {
      _showConnectionFailure(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showConnectionFailure(Object error) {
    if (mounted) showControlError(context, error);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('加载失败：$_error'),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
            ),
          ],
        ),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const Material(
            color: AppColors.surface,
            child: TabBar(
              indicatorColor: AppColors.gold,
              labelColor: AppColors.gold,
              tabs: [
                Tab(icon: Icon(Icons.layers), text: '场景'),
                Tab(icon: Icon(Icons.playlist_play), text: '播放列表'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _ActionGrid(
                  emptyText: '暂无场景',
                  itemCount: _scenes.length,
                  itemBuilder: (context, index) {
                    final scene = _scenes[index];
                    return _SceneCard(
                      label: scene,
                      selected: _selectedScene == scene,
                      busy: _busy,
                      icon: Icons.auto_awesome,
                      onTap: () => _switchScene(scene),
                    );
                  },
                ),
                _ActionGrid(
                  emptyText: '暂无播放列表',
                  itemCount: _playlists.length,
                  itemBuilder: (context, index) {
                    final playlist = _playlists[index];
                    return _SceneCard(
                      label: playlist.name,
                      subtitle:
                          '图层 ${playlist.targetLayerId}${playlist.isDefault ? ' · 默认' : ''}',
                      selected: _selectedPlaylist == playlist.id,
                      busy: _busy,
                      icon: Icons.playlist_play,
                      onTap: () => _playPlaylist(playlist),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionGrid extends StatelessWidget {
  const _ActionGrid({
    required this.emptyText,
    required this.itemCount,
    required this.itemBuilder,
  });

  final String emptyText;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    if (itemCount == 0) {
      return Center(
        child: Text(
          emptyText,
          style: const TextStyle(color: AppColors.textMuted),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 520
            ? 1
            : constraints.maxWidth >= 1100
            ? 4
            : constraints.maxWidth >= 720
            ? 3
            : 2;
        final cardRatio = constraints.maxWidth < 520 ? 2.4 : 1.8;
        return GridView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: itemCount,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: cardRatio,
          ),
          itemBuilder: itemBuilder,
        );
      },
    );
  }
}

class _SceneCard extends StatelessWidget {
  const _SceneCard({
    required this.label,
    required this.selected,
    required this.busy,
    required this.icon,
    required this.onTap,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final bool selected;
  final bool busy;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: busy ? null : onTap,
    borderRadius: BorderRadius.circular(16),
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: selected
            ? AppColors.gold.withValues(alpha: 0.15)
            : AppColors.surfaceElevated,
        border: Border.all(
          color: selected ? AppColors.gold : AppColors.divider,
          width: selected ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          const SizedBox(width: 22),
          Icon(
            icon,
            size: 42,
            color: selected ? AppColors.gold : Colors.white70,
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    subtitle!,
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textMuted),
          const SizedBox(width: 16),
        ],
      ),
    ),
  );
}
