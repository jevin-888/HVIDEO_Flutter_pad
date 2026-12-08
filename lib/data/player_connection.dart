import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/app_config.dart';
import 'api_client.dart';
import 'api_response.dart';
import 'mobile_control_repository.dart';

enum PlayerConnectionState { connecting, online, offline, paused }

/// Owns one HTTP session at a time; recovery never replays control commands.
class PlayerConnection extends ChangeNotifier {
  PlayerConnection(this.config, {ApiClient Function()? createClient})
    : _createClient = createClient ?? (() => ApiClient(config));

  final AppConfig config;
  final ApiClient Function() _createClient;
  ApiClient? _client;
  MobileControlRepository? _repository;
  Timer? _timer;
  bool _disposed = false;
  bool _paused = false;
  bool _checking = false;
  int _generation = 0;
  int _failures = 0;
  int revision = 0;
  String? _instanceId;
  String message = '正在连接播放器…';
  PlayerConnectionState state = PlayerConnectionState.connecting;

  bool get online => state == PlayerConnectionState.online;
  MobileControlRepository get repository => _repository!;

  Future<void> reconnect() {
    if (_disposed || _paused) return Future.value();
    _timer?.cancel();
    _generation++;
    _checking = false;
    _client?.close();
    _client = null;
    _failures = 0;
    state = PlayerConnectionState.connecting;
    message = '正在连接播放器…';
    notifyListeners();
    return _check();
  }

  void pause() {
    if (_disposed || _paused) return;
    _paused = true;
    _generation++;
    _checking = false;
    _timer?.cancel();
    _client?.close();
    _client = null;
    state = PlayerConnectionState.paused;
    message = '应用已暂停连接';
    notifyListeners();
  }

  Future<void> resume() {
    _paused = false;
    return reconnect();
  }

  void _unavailable(ApiException error) {
    if (_disposed || _paused) return;
    _generation++;
    _checking = false;
    _client?.close();
    _client = null;
    state = PlayerConnectionState.offline;
    message = error.message;
    notifyListeners();
    _scheduleRetry();
  }

  void _scheduleRetry() {
    final seconds = 1 << (_failures < 3 ? _failures : 3);
    _failures++;
    debugPrint('player-connection retryIn=${seconds}s reason=$message');
    _schedule(Duration(seconds: seconds));
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    if (!_disposed && !_paused) _timer = Timer(delay, _check);
  }

  Future<void> _check() async {
    if (_disposed || _paused || _checking) return;
    _checking = true;
    final generation = _generation;
    bool current() => !_disposed && !_paused && generation == _generation;
    if (_client == null) {
      _client = _createClient();
      _repository = MobileControlRepository(config, client: _client);
      _client!.onUnavailable = _unavailable;
    }
    var client = _client!;
    try {
      final heartbeat = await client.get(
        '/heartbeat',
        receiveTimeout: const Duration(seconds: 3),
      );
      if (!current()) return;
      if (heartbeat is! Map) {
        throw const ApiException('播放器心跳响应无效', kind: ApiFailureKind.protocol);
      }
      final instanceId = heartbeat['instance_id']?.toString();
      final restarted =
          online &&
          _instanceId != null &&
          instanceId != null &&
          instanceId != _instanceId;
      if (!online || restarted) {
        if (restarted) {
          state = PlayerConnectionState.connecting;
          message = '播放器已重启，正在恢复控制…';
          client.close();
          client = _createClient();
          _client = client;
          _repository = MobileControlRepository(config, client: client);
          client.onUnavailable = _unavailable;
          notifyListeners();
        }
        final status = await _repository!.getSystemStatus();
        if (!current()) return;
        if (status['ready'] == false) {
          throw const ApiException(
            '播放器正在启动，稍后自动重连',
            code: 'PLAYER_UNAVAILABLE',
          );
        }
        revision++;
        state = PlayerConnectionState.online;
        message = '播放器已连接';
        _failures = 0;
        _instanceId = instanceId;
        notifyListeners();
      }
      _schedule(const Duration(seconds: 5));
    } on ApiException catch (error) {
      if (!current()) return;
      _unavailable(error);
    } catch (error, stack) {
      if (!current()) return;
      debugPrint('player-connection invalid response: $error\n$stack');
      _unavailable(
        const ApiException('播放器响应无效，请检查设备地址', kind: ApiFailureKind.protocol),
      );
    } finally {
      if (current()) _checking = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _timer?.cancel();
    _client?.close();
    super.dispose();
  }
}
