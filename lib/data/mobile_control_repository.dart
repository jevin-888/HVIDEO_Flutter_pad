import '../core/app_config.dart';
import 'api_client.dart';
import 'models.dart';

class MobileControlRepository {
  MobileControlRepository(AppConfig config, {ApiClient? client})
    : client = client ?? ApiClient(config);

  final ApiClient client;

  Future<Map<String, dynamic>> getSystemStatus() async =>
      Map<String, dynamic>.from(await client.get('/system/status') as Map);

  Future<List<Playlist>> getPlaylists() async =>
      (await client.get('/playlists') as List)
          .whereType<Map>()
          .map((item) => Playlist.fromJson(Map<String, dynamic>.from(item)))
          .toList();

  Future<List<LayerInfo>> getLayers() async =>
      (await client.get('/layers') as List)
          .whereType<Map>()
          .map((item) => LayerInfo.fromJson(Map<String, dynamic>.from(item)))
          .toList();

  Future<Set<String>> getVideoPlaylistPaths(String playlistId) async {
    final path = '/playlists/${Uri.encodeComponent(playlistId)}/items';
    final layers = await Future.wait([
      for (final layerId in [1, 2, 3, 4])
        client.get(path, queryParameters: {'layerId': layerId}),
    ]);
    return {
      for (final layer in layers)
        for (final item in (layer as List).whereType<Map>())
          if (item['path'] case final String path when path.isNotEmpty) path,
    };
  }

  Future<List<MediaItem>> getMaterials(MediaKind kind) async {
    if (kind == MediaKind.usb) return getUsbMedia();
    final data =
        await client.get('/materials', queryParameters: {'type': kind.apiValue})
            as List;
    return data
        .whereType<Map>()
        .map(
          (item) => MediaItem.fromJson(
            Map<String, dynamic>.from(item),
            fallbackKind: kind,
          ),
        )
        .toList();
  }

  Future<List<MediaItem>> getUsbMedia() async {
    final data = await client.get(
      '/filesystem/usb/media',
      queryParameters: const {'type': 'all', 'limit': 800, 'timeoutMs': 9000},
      receiveTimeout: const Duration(seconds: 15),
    );
    final files = data is Map ? data['files'] : data;
    if (files is! List) return const [];
    return files
        .whereType<Map>()
        .map(
          (item) => MediaItem.fromJson(
            Map<String, dynamic>.from(item),
            fallbackKind: MediaKind.usb,
          ),
        )
        .toList();
  }

  Future<PlaybackStatus> getVideoStatus(int layerId) async {
    final data = await client.get(
      '/video/status',
      queryParameters: {'layerId': layerId},
    );
    return PlaybackStatus.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> playMedia(
    MediaItem item, {
    required int videoLayerId,
    required int imageLayerId,
  }) async {
    if (item.kind == MediaKind.image) {
      await client.moduleAction(
        'rendering',
        'loadImage',
        parameters: item.mountPath != null
            ? {'layerId': imageLayerId, 'path': item.path}
            : {
                'layerId': imageLayerId,
                'image_file': _localImageFile(item.path),
              },
      );
      return;
    }
    await client.post(
      '/video/play',
      body: {
        'layerId': videoLayerId,
        'path': item.path,
        'loop': 2,
        'playbackRate': 1.0,
      },
    );
  }

  Future<void> pause(int layerId) =>
      client.post('/video/pause', body: {'layerId': layerId});
  Future<void> resume(int layerId) =>
      client.post('/video/resume', body: {'layerId': layerId});
  Future<double> volumeDown(int layerId) async => _readVolume(
    await client.post('/video/volume/down', body: {'layerId': layerId}),
  );
  Future<double> volumeUp(int layerId) async => _readVolume(
    await client.post('/video/volume/up', body: {'layerId': layerId}),
  );
  Future<void> toggleMute(int layerId) =>
      client.post('/video/mute/toggle', body: {'layerId': layerId});
  Future<void> replay(int layerId) =>
      client.post('/video/replay', body: {'layerId': layerId});
  Future<void> seek(int layerId, double position) => client.post(
    '/video/seek',
    body: {'layerId': layerId, 'position': position},
  );
  Future<double> getSystemVolume() async =>
      _readVolume(await client.post('/video/getSystemVolume', body: const {}));

  double _readVolume(Object? data) {
    if (data is num) return data.toDouble().clamp(0.0, 1.0);
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final raw = map['volume'] ?? map['system_volume'] ?? map['systemVolume'];
      if (raw is num) return raw.toDouble().clamp(0.0, 1.0);
    }
    throw const FormatException('???????????');
  }

  Future<List<String>> getScenes() async =>
      (await client.get('/scenes') as List)
          .map((item) => item.toString())
          .toList();

  Future<void> switchScene(String sceneName) => client.moduleAction(
    'scenes',
    'switch_scene',
    parameters: {'scene_name': sceneName},
  );

  Future<void> playPlaylist(Playlist playlist) => client.post(
    '/video/play',
    body: {'playlistId': playlist.id, 'layerId': playlist.targetLayerId},
  );

  Future<ControlConfig> getControlConfig() async {
    final data = await client.moduleAction(
      'peripherals',
      'get_config',
      parameters: const {'peripheral_type': 'function_config'},
    );
    return ControlConfig.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> executeFunctionButton({
    required String region,
    required String buttonId,
    int functionCount = 1,
  }) => client.moduleAction(
    'peripherals',
    'execute_function_button',
    parameters: {'region': region, 'button_id': buttonId},
    // Allow four direct/PJLink rounds per binding; do not retry the HTTP POST.
    receiveTimeout: Duration(
      seconds: functionCount > 3 ? functionCount * 30 + 8 : 120,
    ),
  );

  Future<void> setOutputBrightness(int value) {
    if (value < 0 || value > 255) {
      throw RangeError.range(value, 0, 255, 'value');
    }
    return client.moduleAction(
      'peripherals',
      'set_master',
      parameters: {'value': value},
    );
  }

  Future<String> createUsbPlaylistAndPlay({
    required List<MediaItem> items,
    required int selectedIndex,
    required int layerId,
    required UsbPlaybackMode mode,
  }) async {
    if (items.isEmpty) throw ArgumentError('U盘播放列表不能为空');
    final first = items.first;
    final mountPath = first.mountPath ?? _inferUsbMountPath(first.path);
    final created = await client.post(
      '/playlists',
      body: {
        'name': 'U盘_${DateTime.now().millisecondsSinceEpoch}',
        'target_layerId': layerId,
        'is_temporary': true,
        'usb_mount_path': mountPath,
        'items': items
            .map(
              (item) => {'path': item.path, 'title': item.name, 'duration': 0},
            )
            .toList(),
      },
      receiveTimeout: const Duration(seconds: 20),
    );
    final createdMap = created is Map
        ? Map<String, dynamic>.from(created)
        : <String, dynamic>{};
    final playlistId = createdMap['id']?.toString() ?? '';
    final itemCount = createdMap['item_count'];
    if (playlistId.isEmpty || itemCount is! int) {
      throw StateError('创建U盘播放列表响应缺少 id 或 item_count');
    }
    if (itemCount != items.length) {
      throw StateError(
        '创建U盘播放列表素材数量不一致：expected=${items.length}, actual=$itemCount',
      );
    }
    await client.put(
      '/playlists/${Uri.encodeComponent(playlistId)}/config',
      body: mode.apiConfig,
    );
    await client.moduleAction(
      'playback',
      'play',
      parameters: {
        'playlistId': playlistId,
        'layerId': layerId,
        'index': selectedIndex,
      },
    );
    return playlistId;
  }

  String _localImageFile(String path) {
    final normalized = path.replaceAll('\\', '/');
    const imageDirectory = '/Image/';
    final imageDirectoryIndex = normalized.indexOf(imageDirectory);
    if (imageDirectoryIndex >= 0) {
      return normalized.substring(imageDirectoryIndex + imageDirectory.length);
    }
    final parts = normalized
        .split('/')
        .where((part) => part.isNotEmpty)
        .toList();
    return parts.isEmpty ? '' : parts.last;
  }

  String _inferUsbMountPath(String path) {
    final parts = path
        .replaceAll('\\', '/')
        .split('/')
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.length >= 2 && parts.first == 'storage') {
      return '/storage/${parts[1]}';
    }
    if (parts.length >= 3 && parts.first == 'mnt' && parts[1] == 'media_rw') {
      return '/mnt/media_rw/${parts[2]}';
    }
    return parts.length > 1
        ? '/${parts.take(parts.length - 1).join('/')}'
        : '/';
  }
}

enum UsbPlaybackMode { random, listLoop, singleLoop, sequence }

extension UsbPlaybackModeX on UsbPlaybackMode {
  String get label => switch (this) {
    UsbPlaybackMode.random => '随机',
    UsbPlaybackMode.listLoop => '列表循环',
    UsbPlaybackMode.singleLoop => '单曲循环',
    UsbPlaybackMode.sequence => '顺序播放',
  };

  Map<String, dynamic> get apiConfig => switch (this) {
    UsbPlaybackMode.random => const {
      'mode': 'random',
      'shuffle': true,
      'loop': 0,
    },
    UsbPlaybackMode.listLoop => const {
      'mode': 'sequence',
      'shuffle': false,
      'loop': 0,
    },
    UsbPlaybackMode.singleLoop => const {
      'mode': 'sequence',
      'shuffle': false,
      'loop': 2,
    },
    UsbPlaybackMode.sequence => const {
      'mode': 'sequence',
      'shuffle': false,
      'loop': 3,
    },
  };
}
