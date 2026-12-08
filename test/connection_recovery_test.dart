import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padcontrol/core/app_config.dart';
import 'package:padcontrol/data/api_client.dart';
import 'package:padcontrol/data/api_response.dart';
import 'package:padcontrol/data/player_connection.dart';
import 'package:padcontrol/presentation/app_shell.dart';
import 'package:padcontrol/presentation/widgets/top_message.dart';

class PlayerFixture {
  final requests = <RequestOptions>[];
  final adapters = <FixtureAdapter>[];
  String instance = 'first';
  bool available = true;
  bool ready = true;
  bool rejectCommands = false;
  Future<ResponseBody> Function(RequestOptions)? intercept;

  ResponseBody reply(Object? data, {int status = 200, String? code}) =>
      ResponseBody.fromString(
        jsonEncode({
          'ok': status < 400,
          'data': data,
          'error': code == null ? null : {'code': code, 'message': '主设备控制中'},
        }),
        status,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );

  Future<ResponseBody> serve(RequestOptions request) async {
    requests.add(request);
    if (intercept != null) return intercept!(request);
    if (!available) {
      throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionError,
      );
    }
    if (request.method == 'POST') {
      if (rejectCommands) {
        return reply(null, status: 409, code: 'SYNC_FOLLOWER_CONTROLLED');
      }
      return reply({'volume': 0.5});
    }
    return reply(switch (request.path) {
      '/heartbeat' => {'status': 'ok', 'instance_id': instance},
      '/system/status' => {'ready': ready},
      '/video/status' => {
        'state': 'stopped',
        'path': '',
        'position': 0,
        'duration': 0,
      },
      _ => <Object?>[],
    });
  }

  ApiClient create() {
    final adapter = FixtureAdapter(serve);
    adapters.add(adapter);
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8081/api/v1'))
      ..httpClientAdapter = adapter;
    return ApiClient(const AppConfig(serverIp: '127.0.0.1'), dio: dio);
  }

  PlayerConnection connection() => PlayerConnection(
    const AppConfig(serverIp: '127.0.0.1'),
    createClient: create,
  );
}

class FixtureAdapter implements HttpClientAdapter {
  FixtureAdapter(this.serve);
  final Future<ResponseBody> Function(RequestOptions) serve;
  bool closed = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions request,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) => serve(request);
  @override
  void close({bool force = false}) {
    closed = true;
  }
}

class LocalHttp extends HttpOverrides {}

Future<void> flush(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
}

void main() {
  testWidgets(
    'online chrome stays hidden and logo opens settings in both orientations',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final fixture = PlayerFixture();
      final connection = fixture.connection();
      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            config: connection.config,
            connection: connection,
            onConfigChanged: (_) async {},
          ),
        ),
      );
      await flush(tester);
      for (final size in [const Size(1200, 800), const Size(800, 1200)]) {
        tester.view.physicalSize = size;
        await flush(tester);
        expect(find.textContaining(connection.config.serverIp), findsNothing);
        expect(find.text('播放器已连接'), findsNothing);
        expect(find.text('重新连接'), findsNothing);
        expect(find.byIcon(Icons.settings_outlined), findsNothing);
        for (var i = 0; i < 4; i++) {
          await tester.tap(find.byKey(const Key('hidden-settings-trigger')));
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byKey(const Key('save-config-button')), findsNothing);
        await tester.tap(find.byKey(const Key('hidden-settings-trigger')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('save-config-button')), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'refused mobile port shows a specific reason without repeating the address',
    (tester) async {
      final fixture = PlayerFixture();
      fixture.intercept = (request) async => throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionError,
        error: const SocketException(
          'Connection refused',
          osError: OSError('Connection refused', 111),
        ),
      );
      final connection = fixture.connection();
      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            config: connection.config,
            connection: connection,
            onConfigChanged: (_) async {},
          ),
        ),
      );
      await flush(tester);
      expect(connection.state, PlayerConnectionState.offline);
      expect(connection.message, '播放器 8081 端口拒绝连接，请检查播放器服务是否启动');
      expect(find.textContaining(connection.config.serverIp), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await flush(tester);
      expect(fixture.requests.length, 2);
      await tester.pumpWidget(const SizedBox());
    },
  );

  test(
    'real HTTP outage recovers on the same port and a lost command is never resent',
    () async {
      final initial = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final port = initial.port;
      await initial.close(force: true);
      final config = const AppConfig(serverIp: '127.0.0.1');
      ApiClient create() => ApiClient(
        config,
        dio:
            Dio(
                BaseOptions(
                  baseUrl: 'http://127.0.0.1:$port/api/v1',
                  connectTimeout: const Duration(seconds: 1),
                  receiveTimeout: const Duration(seconds: 1),
                ),
              )
              ..httpClientAdapter = IOHttpClientAdapter(
                createHttpClient: () => LocalHttp().createHttpClient(null),
              ),
      );
      final connection = PlayerConnection(config, createClient: create);
      HttpServer? server;
      var commands = 0;
      Future<void> waitOnline() async {
        if (connection.online) return;
        final ready = Completer<void>();
        void changed() {
          if (connection.online && !ready.isCompleted) ready.complete();
        }

        connection.addListener(changed);
        try {
          await ready.future.timeout(const Duration(seconds: 6));
        } finally {
          connection.removeListener(changed);
        }
      }

      try {
        await connection.reconnect();
        expect(connection.online, false);
        server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
        server.listen((request) async {
          if (request.method == 'POST') {
            commands++;
            final socket = await request.response.detachSocket(
              writeHeaders: false,
            );
            socket.destroy();
            return;
          }
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({
              'ok': true,
              'data': request.uri.path.endsWith('/heartbeat')
                  ? {'status': 'ok', 'instance_id': 'real'}
                  : {'ready': true},
              'error': null,
            }),
          );
          await request.response.close();
        });
        await waitOnline();
        await expectLater(
          connection.repository.pause(1),
          throwsA(isA<ApiException>()),
        );
        await waitOnline();
        expect(commands, 1);
        expect(connection.revision, 2);
      } finally {
        connection.dispose();
        await server?.close(force: true);
      }
    },
  );

  testWidgets(
    'same IP manual reconnect replaces session and reads readiness again',
    (tester) async {
      final fixture = PlayerFixture();
      final connection = fixture.connection();
      unawaited(connection.reconnect());
      await flush(tester);
      expect(connection.online, true);
      final old = connection.repository;
      unawaited(connection.reconnect());
      await flush(tester);
      expect(connection.online, true);
      expect(connection.revision, 2);
      expect(identical(connection.repository, old), false);
      expect(fixture.adapters.first.closed, true);
      expect(
        fixture.requests.where((r) => r.path == '/system/status').length,
        2,
      );
      connection.dispose();
    },
  );

  testWidgets(
    'continuous failures back off and automatically recover without commands',
    (tester) async {
      final fixture = PlayerFixture()..available = false;
      final connection = fixture.connection();
      unawaited(connection.reconnect());
      await flush(tester);
      expect(connection.state, PlayerConnectionState.offline);
      expect(fixture.requests.length, 1);
      await tester.pump(const Duration(seconds: 1));
      await flush(tester);
      expect(fixture.requests.length, 2);
      await tester.pump(const Duration(seconds: 2));
      await flush(tester);
      expect(fixture.requests.length, 3);
      await tester.pump(const Duration(seconds: 4));
      await flush(tester);
      expect(fixture.requests.length, 4);
      fixture.available = true;
      await tester.pump(const Duration(seconds: 8));
      await flush(tester);
      expect(connection.online, true);
      expect(fixture.requests.where((r) => r.method != 'GET'), isEmpty);
      expect(fixture.adapters.take(4).every((a) => a.closed), true);
      connection.dispose();
    },
  );

  testWidgets('heartbeat alone cannot mark a starting player ready', (
    tester,
  ) async {
    final fixture = PlayerFixture()..ready = false;
    final connection = fixture.connection();
    unawaited(connection.reconnect());
    await flush(tester);
    expect(connection.online, false);
    fixture.ready = true;
    await tester.pump(const Duration(seconds: 1));
    await flush(tester);
    expect(connection.online, true);
    connection.dispose();
  });

  testWidgets('fast player restart changes instance and reloads the session', (
    tester,
  ) async {
    final fixture = PlayerFixture();
    final connection = fixture.connection();
    unawaited(connection.reconnect());
    await flush(tester);
    fixture.instance = 'second';
    await tester.pump(const Duration(seconds: 5));
    await flush(tester);
    expect(connection.online, true);
    expect(connection.revision, 2);
    expect(fixture.requests.where((r) => r.path == '/system/status').length, 2);
    expect(fixture.adapters.first.closed, true);
    connection.dispose();
  });

  testWidgets(
    'lost command response is sent once and never replayed after recovery',
    (tester) async {
      final fixture = PlayerFixture();
      final connection = fixture.connection();
      unawaited(connection.reconnect());
      await flush(tester);
      fixture.intercept = (request) async => throw DioException(
        requestOptions: request,
        type: DioExceptionType.receiveTimeout,
      );
      final command = connection.repository.pause(1);
      final failed = expectLater(
        command,
        throwsA(
          isA<ApiException>().having(
            (e) => e.kind,
            'kind',
            ApiFailureKind.timeout,
          ),
        ),
      );
      await flush(tester);
      await failed;
      expect(connection.online, false);
      fixture.intercept = null;
      await tester.pump(const Duration(seconds: 1));
      await flush(tester);
      expect(connection.online, true);
      expect(fixture.requests.where((r) => r.path == '/video/pause').length, 1);
      connection.dispose();
    },
  );

  testWidgets('business rejection retains error code and does not disconnect', (
    tester,
  ) async {
    final fixture = PlayerFixture();
    final connection = fixture.connection();
    unawaited(connection.reconnect());
    await flush(tester);
    fixture.rejectCommands = true;
    final failed = expectLater(
      connection.repository.pause(1),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 'SYNC_FOLLOWER_CONTROLLED')
            .having((e) => e.statusCode, 'status', 409),
      ),
    );
    await flush(tester);
    await failed;
    expect(connection.online, true);
    expect(connection.revision, 1);
    connection.dispose();
  });

  testWidgets('paused app cancels probing and resumes with a fresh session', (
    tester,
  ) async {
    final fixture = PlayerFixture();
    final connection = fixture.connection();
    unawaited(connection.reconnect());
    await flush(tester);
    connection.pause();
    final count = fixture.requests.length;
    await tester.pump(const Duration(seconds: 30));
    await flush(tester);
    expect(fixture.requests.length, count);
    unawaited(connection.resume());
    await flush(tester);
    expect(connection.online, true);
    expect(connection.revision, 2);
    connection.dispose();
  });

  testWidgets('late previous probe cannot overwrite a new connected session', (
    tester,
  ) async {
    final fixture = PlayerFixture();
    final stale = Completer<ResponseBody>();
    fixture.intercept = (_) => stale.future;
    final connection = fixture.connection();
    unawaited(connection.reconnect());
    await flush(tester);
    fixture.intercept = null;
    unawaited(connection.reconnect());
    await flush(tester);
    expect(connection.online, true);
    stale.complete(fixture.reply({'status': 'ok', 'instance_id': 'stale'}));
    await flush(tester);
    expect(connection.online, true);
    expect(connection.revision, 1);
    connection.dispose();
  });

  testWidgets(
    'offline reconnect and hidden settings reload all control data with the same address',
    (tester) async {
      final fixture = PlayerFixture();
      final connection = fixture.connection();
      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            config: connection.config,
            connection: connection,
            onConfigChanged: (_) async {},
          ),
        ),
      );
      await flush(tester);
      final before = fixture.requests
          .where((r) => r.path == '/playlists')
          .length;
      expect(before, 2);
      fixture.available = false;
      await tester.pump(const Duration(seconds: 5));
      await flush(tester);
      expect(find.text('重新连接'), findsOneWidget);
      fixture.available = true;
      await tester.tap(find.text('重新连接'));
      await flush(tester);
      expect(connection.revision, 2);
      expect(fixture.requests.where((r) => r.path == '/playlists').length, 4);
      expect(fixture.requests.where((r) => r.path == '/layers').length, 2);
      expect(
        fixture.requests
            .where((r) => r.path == '/peripherals/actions/get_config')
            .length,
        2,
      );
      expect(find.text('重新连接'), findsNothing);
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byKey(const Key('hidden-settings-trigger')));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('save-config-button')));
      await tester.tap(find.byKey(const Key('save-config-button')));
      await tester.pumpAndSettle();
      await flush(tester);
      expect(connection.revision, 3);
      expect(fixture.requests.where((r) => r.path == '/layers').length, 3);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );

  testWidgets(
    'control failure displays server rejection instead of swallowing it',
    (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (value) {
              context = value;
              return const Scaffold();
            },
          ),
        ),
      );
      showControlError(
        context,
        const ApiException(
          '从机请在主设备控制',
          code: 'SYNC_FOLLOWER_CONTROLLED',
          kind: ApiFailureKind.response,
        ),
      );
      await tester.pump();
      expect(find.text('从机请在主设备控制'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpWidget(const SizedBox());
    },
  );
}
