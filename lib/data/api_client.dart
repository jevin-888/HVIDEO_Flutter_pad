import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/app_config.dart';
import 'api_response.dart';
import 'module_actions.dart';

class ApiClient {
  ApiClient(this.config, {Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: config.baseUrl,
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 15),
              sendTimeout: const Duration(seconds: 10),
              responseType: ResponseType.json,
              contentType: Headers.jsonContentType,
              headers: const {'Accept': 'application/json'},
            ),
          );

  final AppConfig config;
  final Dio _dio;
  bool _closed = false;
  void Function(ApiException error)? onUnavailable;

  void close() {
    _closed = true;
    onUnavailable = null;
    _dio.close(force: true);
  }

  Uri thumbnailUri(String path) =>
      Uri.http(config.authority, '/api/v1/materials/thumbnail', {'path': path});

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Duration? receiveTimeout,
  }) async {
    return _request(
      'GET',
      path,
      () => _dio.get<dynamic>(
        path,
        queryParameters: queryParameters,
        options: Options(receiveTimeout: receiveTimeout),
      ),
    );
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic> body = const {},
    Duration? receiveTimeout,
  }) async {
    return _request(
      'POST',
      path,
      () => _dio.post<dynamic>(
        path,
        data: body,
        options: Options(receiveTimeout: receiveTimeout),
      ),
    );
  }

  Future<dynamic> put(
    String path, {
    Map<String, dynamic> body = const {},
  }) async {
    return _request('PUT', path, () => _dio.put<dynamic>(path, data: body));
  }

  Future<dynamic> moduleAction(
    String module,
    String action, {
    Map<String, dynamic> parameters = const {},
    Duration? receiveTimeout,
  }) {
    final request = ModuleActions.build(module, action, parameters);
    return post(
      request.path,
      body: request.payload,
      receiveTimeout: receiveTimeout,
    );
  }

  Future<dynamic> _request(
    String method,
    String path,
    Future<Response<dynamic>> Function() operation,
  ) async {
    if (_closed) {
      throw const ApiException('旧连接已关闭', kind: ApiFailureKind.cancelled);
    }
    final elapsed = Stopwatch()..start();
    late ApiException failure;
    try {
      final response = await operation();
      if (_closed) {
        throw const ApiException('旧连接已关闭', kind: ApiFailureKind.cancelled);
      }
      return ApiEnvelope.fromJson(response.data).unwrap();
    } on DioException catch (error) {
      final response = error.response;
      if (response?.data != null) {
        try {
          return ApiEnvelope.fromJson(response!.data).unwrap();
        } on ApiException catch (apiError) {
          failure = ApiException(
            apiError.message,
            statusCode: response?.statusCode,
            code: apiError.code,
            details: apiError.details,
            kind: apiError.kind,
          );
        }
      } else {
        final message = switch (error.type) {
          DioExceptionType.connectionTimeout => '连接服务器超时',
          DioExceptionType.receiveTimeout => '等待服务器响应超时',
          DioExceptionType.sendTimeout => '发送请求超时',
          DioExceptionType.connectionError => _connectionMessage(error.error),
          DioExceptionType.badCertificate => '服务器证书错误',
          DioExceptionType.cancel => '请求已取消',
          _ => error.message ?? '网络请求失败',
        };
        failure = ApiException(
          message,
          statusCode: response?.statusCode,
          details: error,
          kind: _kindFor(error.type),
        );
      }
    } on SocketException catch (error) {
      failure = ApiException(
        _connectionMessage(error),
        details: error,
        kind: ApiFailureKind.connection,
      );
    } on ApiException catch (error) {
      failure = error;
    }
    debugPrint(
      'player-api $method $path target=${config.authority} elapsedMs=${elapsed.elapsedMilliseconds} '
      'status=${failure.statusCode} kind=${failure.kind.name} code=${failure.code}',
    );
    if (!_closed && failure.isUnavailable) onUnavailable?.call(failure);
    throw failure;
  }

  ApiFailureKind _kindFor(DioExceptionType type) => switch (type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.connectionError ||
    DioExceptionType.badCertificate => ApiFailureKind.connection,
    DioExceptionType.receiveTimeout ||
    DioExceptionType.sendTimeout => ApiFailureKind.timeout,
    DioExceptionType.cancel => ApiFailureKind.cancelled,
    _ => ApiFailureKind.unknown,
  };

  String _connectionMessage(Object? cause) {
    if (cause is SocketException &&
        const {61, 111, 10061}.contains(cause.osError?.errorCode)) {
      return '播放器 8081 端口拒绝连接，请检查播放器服务是否启动';
    }
    return '无法连接播放器，请检查设备地址和网络';
  }
}
