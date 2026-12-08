enum MediaKind { video, image, audio, usb }

extension MediaKindX on MediaKind {
  String get apiValue => switch (this) {
    MediaKind.video => 'video',
    MediaKind.image => 'image',
    MediaKind.audio => 'audio',
    MediaKind.usb => 'all',
  };

  String get label => switch (this) {
    MediaKind.video => '视频',
    MediaKind.image => '图片',
    MediaKind.audio => '音频',
    MediaKind.usb => 'U盘',
  };
}

class MediaItem {
  const MediaItem({
    required this.name,
    required this.path,
    required this.kind,
    this.size = 0,
    this.category = '全部',
    this.mountPath,
  });

  final String name;
  final String path;
  final MediaKind kind;
  final int size;
  final String category;
  final String? mountPath;

  factory MediaItem.fromJson(
    Map<String, dynamic> json, {
    MediaKind? fallbackKind,
  }) {
    final path = (json['path'] ?? json['uri'] ?? json['file'] ?? '').toString();
    final name = (json['name'] ?? json['title'] ?? _fileName(path)).toString();
    final kind = _parseKind(
      (json['type'] ?? json['media_type'] ?? json['mediaType'])?.toString(),
      path,
      fallbackKind,
    );
    final explicitCategory = (json['category'] ?? json['group'] ?? '')
        .toString();
    return MediaItem(
      name: name.isEmpty ? _fileName(path) : name,
      path: path,
      kind: kind,
      size: (json['size'] as num?)?.toInt() ?? 0,
      category: explicitCategory.isNotEmpty
          ? explicitCategory
          : _parentName(path),
      mountPath: (json['mount_path'] ?? json['mountPath'])?.toString(),
    );
  }

  static MediaKind _parseKind(String? raw, String path, MediaKind? fallback) {
    switch (raw?.toLowerCase()) {
      case 'video':
        return MediaKind.video;
      case 'image':
      case 'photo':
        return MediaKind.image;
      case 'audio':
      case 'music':
        return MediaKind.audio;
    }
    final extension = path.split('.').last.toLowerCase();
    if (const {
      'jpg',
      'jpeg',
      'png',
      'bmp',
      'gif',
      'webp',
    }.contains(extension)) {
      return MediaKind.image;
    }
    if (const {'mp3', 'wav', 'aac', 'flac', 'm4a', 'ogg'}.contains(extension)) {
      return MediaKind.audio;
    }
    return fallback == MediaKind.usb
        ? MediaKind.video
        : (fallback ?? MediaKind.video);
  }

  static String _fileName(String path) {
    final normalized = path.replaceAll('\\', '/');
    return normalized.split('/').where((part) => part.isNotEmpty).lastOrNull ??
        path;
  }

  static String _parentName(String path) {
    final parts = path
        .replaceAll('\\', '/')
        .split('/')
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.length < 2) return '全部';
    return parts[parts.length - 2];
  }

  String get sizeLabel {
    if (size <= 0) return '';
    const mb = 1024 * 1024;
    const gb = mb * 1024;
    if (size >= gb) return '${(size / gb).toStringAsFixed(1)} GB';
    return '${(size / mb).toStringAsFixed(1)} MB';
  }
}

class PlaybackStatus {
  const PlaybackStatus({
    this.path = '',
    this.state = 'stopped',
    this.position = 0,
    this.duration = 0,
    this.volume = 0,
    this.isMuted = false,
    this.hasMuteState = false,
    this.isCaptureMode = false,
  });

  final String path;
  final String state;
  final double position;
  final double duration;
  final double volume;
  final bool isMuted;
  final bool hasMuteState;
  final bool isCaptureMode;

  factory PlaybackStatus.fromJson(Map<String, dynamic> json) => PlaybackStatus(
    path: (json['path'] ?? json['uri'] ?? '').toString(),
    state: (json['state'] ?? json['status'] ?? 'stopped').toString(),
    position: (json['current_position'] as num?)?.toDouble() ?? 0,
    duration: (json['duration'] as num?)?.toDouble() ?? 0,
    volume: (json['volume'] as num?)?.toDouble() ?? 0,
    isMuted: json['isMuted'] == true || json['muted'] == true,
    hasMuteState: json.containsKey('isMuted') || json.containsKey('muted'),
    isCaptureMode: json['is_capture_mode'] == true,
  );

  PlaybackStatus copyWith({
    String? path,
    String? state,
    double? position,
    double? duration,
    double? volume,
    bool? isMuted,
    bool? hasMuteState,
  }) => PlaybackStatus(
    path: path ?? this.path,
    state: state ?? this.state,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    volume: volume ?? this.volume,
    isMuted: isMuted ?? this.isMuted,
    hasMuteState: hasMuteState ?? this.hasMuteState,
    isCaptureMode: isCaptureMode,
  );

  bool get isPlaying => state.toLowerCase() == 'playing';
  bool get isPaused => state.toLowerCase() == 'paused';
  bool get canSeek =>
      !isCaptureMode &&
      (isPlaying || isPaused) &&
      duration.isFinite &&
      duration > 0;
  String get title => MediaItem._fileName(path);

  bool hasSameUiState(PlaybackStatus other) =>
      path == other.path &&
      state == other.state &&
      position == other.position &&
      duration == other.duration &&
      volume == other.volume &&
      isMuted == other.isMuted &&
      hasMuteState == other.hasMuteState &&
      isCaptureMode == other.isCaptureMode;
}

class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    required this.targetLayerId,
    this.isDefault = false,
  });

  final String id;
  final String name;
  final int targetLayerId;
  final bool isDefault;

  factory Playlist.fromJson(Map<String, dynamic> json) => Playlist(
    id: (json['id'] ?? '').toString(),
    name: (json['name'] ?? json['id'] ?? '').toString(),
    targetLayerId: _parseInt(
      json['targetLayerId'] ?? json['target_layerId'],
      fallback: 1,
    ),
    isDefault: json['isDefault'] == true,
  );
}

class LayerInfo {
  const LayerInfo({required this.id, required this.name, required this.type});

  final int id;
  final String name;
  final String type;

  factory LayerInfo.fromJson(Map<String, dynamic> json) => LayerInfo(
    id: (json['id'] as num?)?.toInt() ?? 0,
    name: (json['name'] ?? '').toString(),
    type: (json['type'] ?? '').toString(),
  );
}

class ControlButtonConfig {
  const ControlButtonConfig({
    required this.id,
    required this.label,
    required this.kind,
    required this.enabled,
    required this.functions,
    this.mode,
    this.speed,
    this.defaultOn = false,
  });

  final String id;
  final String label;
  final String kind;
  final bool enabled;
  final List<dynamic> functions;
  final String? mode;
  final int? speed;
  final bool defaultOn;

  factory ControlButtonConfig.fromJson(Map<String, dynamic> json) =>
      ControlButtonConfig(
        id: (json['id'] ?? '').toString(),
        label: (json['label'] ?? json['id'] ?? '').toString(),
        kind: (json['kind'] ?? '').toString(),
        enabled: json['enabled'] != false,
        functions: json['functions'] is List
            ? List<dynamic>.from(json['functions'] as List)
            : const [],
        mode: json['mode']?.toString(),
        speed: (json['speed'] as num?)?.toInt(),
        defaultOn: json['default_on'] == true,
      );
}

class ControlRegionConfig {
  const ControlRegionConfig({
    required this.enabled,
    required this.title,
    required this.items,
    this.raw = const {},
  });

  final bool enabled;
  final String title;
  final List<ControlButtonConfig> items;
  final Map<String, dynamic> raw;

  factory ControlRegionConfig.fromJson(
    Map<String, dynamic> json,
    String fallbackTitle,
  ) => ControlRegionConfig(
    enabled: json['enabled'] != false,
    title: (json['title'] ?? fallbackTitle).toString(),
    items: (json['items'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) =>
              ControlButtonConfig.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList(),
    raw: json,
  );
}

class ControlConfig {
  const ControlConfig({
    required this.hvac,
    required this.lighting,
    required this.devices,
  });

  final ControlRegionConfig hvac;
  final ControlRegionConfig lighting;
  final ControlRegionConfig devices;

  factory ControlConfig.fromJson(Map<String, dynamic> json) {
    // The wire key stays projector so existing button bindings keep working.
    final devices = Map<String, dynamic>.from(
      json['projector'] as Map? ?? const {},
    );
    if (devices['title'] == '投影') devices['title'] = '设备';
    return ControlConfig(
      hvac: ControlRegionConfig.fromJson(
        Map<String, dynamic>.from(json['hvac'] as Map? ?? const {}),
        '空调',
      ),
      lighting: ControlRegionConfig.fromJson(
        Map<String, dynamic>.from(json['lighting'] as Map? ?? const {}),
        '灯光',
      ),
      devices: ControlRegionConfig.fromJson(devices, '设备'),
    );
  }
}

int _parseInt(Object? value, {required int fallback}) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

extension _LastOrNull<T> on Iterable<T> {
  T? get lastOrNull => isEmpty ? null : last;
}
