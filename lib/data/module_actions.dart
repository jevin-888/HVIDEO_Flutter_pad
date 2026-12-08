class ModuleActionRequest {
  const ModuleActionRequest({required this.path, required this.payload});

  final String path;
  final Map<String, dynamic> payload;
}

class ModuleActions {
  static const modules = <String>{
    'system-config',
    'layers',
    'playback',
    'rendering',
    'sync',
    'playlists',
    'scenes',
    'regions',
    'lyrics',
    'system',
    'peripherals',
    'peripheral-events',
    'stage-control',
  };

  static const legacyFields = <String>{'type', 'code', 'param', 'action'};
  static final RegExp _namePattern = RegExp(r'^[A-Za-z0-9_-]+$');

  static ModuleActionRequest build(
    String module,
    String action, [
    Map<String, dynamic> parameters = const {},
  ]) {
    if (!modules.contains(module)) {
      throw ArgumentError.value(module, 'module', '未注册的 API 模块');
    }
    if (!_namePattern.hasMatch(action)) {
      throw ArgumentError.value(action, 'action', '非法模块动作');
    }
    for (final field in parameters.keys) {
      if (legacyFields.contains(field)) {
        throw ArgumentError('模块动作参数禁止包含旧协议字段: $field');
      }
    }
    return ModuleActionRequest(
      path: '/$module/actions/${Uri.encodeComponent(action)}',
      payload: Map<String, dynamic>.from(parameters),
    );
  }
}
