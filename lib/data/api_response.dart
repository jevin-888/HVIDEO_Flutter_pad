enum ApiFailureKind {
  connection,
  timeout,
  response,
  protocol,
  cancelled,
  unknown,
}

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.code,
    this.details,
    this.kind = ApiFailureKind.unknown,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final Object? details;
  final ApiFailureKind kind;

  bool get isConnectionFailure => kind == ApiFailureKind.connection;
  bool get isUnavailable =>
      isConnectionFailure ||
      kind == ApiFailureKind.timeout ||
      code == 'PLAYER_UNAVAILABLE' ||
      code == 'SERVER_BUSY';

  @override
  String toString() => message;
}

class ApiEnvelope {
  const ApiEnvelope({required this.ok, this.data, this.error});

  final bool ok;
  final dynamic data;
  final dynamic error;

  factory ApiEnvelope.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const ApiException('API 响应不是对象', kind: ApiFailureKind.protocol);
    }
    final map = Map<String, dynamic>.from(raw);
    if (map['ok'] is! bool || !map.containsKey('data')) {
      throw const ApiException(
        'API 响应不符合 {ok,data,error} 规范',
        kind: ApiFailureKind.protocol,
      );
    }
    return ApiEnvelope(
      ok: map['ok'] as bool,
      data: map['data'],
      error: map['error'],
    );
  }

  dynamic unwrap() {
    if (ok) return data;
    final rawMessage = error is Map ? (error as Map)['message'] : error;
    throw ApiException(
      rawMessage?.toString() ?? '服务器返回失败',
      code: error is Map ? (error as Map)['code']?.toString() : null,
      kind: ApiFailureKind.response,
    );
  }
}
