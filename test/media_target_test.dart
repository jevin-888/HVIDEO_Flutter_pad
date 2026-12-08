import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padcontrol/core/app_config.dart';
import 'package:padcontrol/data/mobile_control_repository.dart';
import 'package:padcontrol/presentation/media_page.dart';

import 'connection_recovery_test.dart' show PlayerFixture;

void main() {
  testWidgets('portrait media grid fits three columns at 600 dp', (
    tester,
  ) async {
    final fixture = PlayerFixture();
    fixture.intercept = (request) async => fixture.reply(switch (request.path) {
      '/materials' => [
        if (request.queryParameters['type'] == 'video')
          for (var index = 1; index <= 4; index++)
            {
              'path': '/video$index.mp4',
              'name': 'Video $index',
              'type': 'video',
            },
        if (request.queryParameters['type'] == 'image')
          {'path': '/poster.jpg', 'name': 'Poster', 'type': 'image'},
      ],
      '/playlists' => [
        {'id': 'default', 'name': 'Default Playlist'},
        {'id': 'event', 'name': 'Event Playlist'},
      ],
      '/playlists/default/items' => [
        if (request.queryParameters['layerId'] == 2) {'path': '/video1.mp4'},
      ],
      '/playlists/event/items' => [
        if (request.queryParameters['layerId'] == 4) {'path': '/video1.mp4'},
      ],
      '/layers' => [],
      _ => {'volume': 0.5},
    });
    final client = fixture.create();
    addTearDown(client.close);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(1198, 1824);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaPage(
            active: true,
            repository: MobileControlRepository(
              const AppConfig(serverIp: '127.0.0.1'),
              client: client,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    double videoRow(int index) =>
        tester.getTopLeft(find.text('Video $index')).dy;

    expect(videoRow(2), videoRow(1));
    expect(videoRow(3), greaterThan(videoRow(1)));

    tester.view.physicalSize = const Size(1200, 1824);
    await tester.pumpAndSettle();

    expect(videoRow(2), videoRow(1));
    expect(videoRow(3), videoRow(1));
    expect(videoRow(4), greaterThan(videoRow(1)));

    final banner = tester.getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/images/city-hero.png',
      ),
    );
    final title = tester.getRect(find.text('领航未来，成就梦想'));
    for (final label in ['视频', '图片', '音频', 'U盘']) {
      final tab = tester.getRect(find.widgetWithText(ChoiceChip, label));
      expect(tab.top, greaterThan(title.bottom));
      expect(tab.bottom, lessThan(banner.bottom));
    }
    expect(find.text('Default Playlist、Event Playlist'), findsOneWidget);
    expect(find.text('未加入播放列表'), findsNWidgets(3));
    await tester.tap(find.byTooltip('选择播放列表'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Default Playlist'));
    await tester.pumpAndSettle();
    expect(find.text('Video 1'), findsOneWidget);
    expect(find.text('Video 2'), findsNothing);

    final imageTab = find.widgetWithText(ChoiceChip, '图片');
    await tester.tap(imageTab);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(imageTab).selected, isTrue);
    expect(find.text('Poster'), findsOneWidget);
    expect(find.byTooltip('选择播放列表'), findsNothing);
    expect(find.text('Video 1'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, '视频'));
    await tester.pumpAndSettle();
    expect(find.text('Video 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'material controls selected layer independently of default playlist',
    (tester) async {
      final fixture = PlayerFixture();
      final paths = {1: '/main.mp4', 2: '/secondary.mp4'};
      final states = {1: 'playing', 2: 'playing'};
      final positions = {1: 12.0, 2: 24.0};
      fixture.intercept = (request) async {
        switch (request.path) {
          case '/layers':
            return fixture.reply([
              {'id': 2, 'name': 'Screen 2', 'type': 'video'},
              {'id': 1, 'name': 'Screen 1', 'type': 'video'},
            ]);
          case '/playlists':
            return fixture.reply([
              {'id': 'default', 'targetLayerId': 2, 'isDefault': true},
            ]);
          case '/playlists/default/items':
            return fixture.reply([]);
          case '/materials':
            return fixture.reply([
              {'path': '/chosen.mp4', 'name': 'Chosen video', 'type': 'video'},
            ]);
          case '/video/status':
            final layer = request.queryParameters['layerId'] as int;
            return fixture.reply({
              'path': paths[layer],
              'state': states[layer],
              'current_position': positions[layer],
              'duration': 60.0,
            });
          case '/video/seek':
            final body = request.data as Map;
            positions[body['layerId'] as int] = body['position'] as double;
            return fixture.reply({});
          case '/video/play':
            final body = request.data as Map;
            expect(body.containsKey('playlistId'), isFalse);
            paths[body['layerId'] as int] = body['path'] as String;
            return fixture.reply({});
          case '/video/pause':
            states[(request.data as Map)['layerId'] as int] = 'paused';
            return fixture.reply({});
          default:
            return fixture.reply({'volume': 0.5});
        }
      };
      final client = fixture.create();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaPage(
              repository: MobileControlRepository(
                const AppConfig(serverIp: '127.0.0.1'),
                client: client,
              ),
              active: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('正在播放：main.mp4'), findsOneWidget);
      await tester.tap(find.text('Chosen video'));
      await tester.pumpAndSettle();
      expect(paths, {1: '/chosen.mp4', 2: '/secondary.mp4'});
      expect(find.text('正在播放：chosen.mp4'), findsOneWidget);

      await tester.tap(find.text('Screen 2'));
      await tester.pumpAndSettle();
      expect(find.text('正在播放：secondary.mp4'), findsOneWidget);
      final title = tester.getRect(find.text('正在播放：secondary.mp4'));
      final progress = tester.getRect(find.byType(Slider));
      expect(title.bottom, lessThanOrEqualTo(progress.top));
      expect(title.center.dx, tester.getSize(find.byType(Scaffold)).width / 2);
      expect(find.text('00:24 / 01:00'), findsOneWidget);
      positions[2] = 25;
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('00:25 / 01:00'), findsOneWidget);
      final slider = find.byType(Slider);
      final rect = tester.getRect(slider);
      final gesture = await tester.startGesture(rect.center);
      await gesture.moveBy(Offset(rect.width / 4, 0));
      await tester.pump();
      expect(fixture.requests.where((r) => r.path == '/video/seek'), isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
      final seek = fixture.requests.singleWhere((r) => r.path == '/video/seek');
      expect(seek.method, 'POST');
      expect((seek.data as Map)['layerId'], 2);
      expect(positions[2], greaterThan(30));
      expect(positions[1], 12);
      await tester.tap(find.text('暂停'));
      await tester.pumpAndSettle();
      expect(states, {1: 'playing', 2: 'paused'});
      await tester.tap(find.text('Chosen video'));
      await tester.pumpAndSettle();
      expect(paths, {1: '/chosen.mp4', 2: '/chosen.mp4'});
      expect(find.text('正在播放：chosen.mp4'), findsOneWidget);

      // A poll already sent for Screen 2 must not overwrite Screen 1's title.
      final waiting = Completer<void>();
      final serve = fixture.intercept!;
      fixture.intercept = (request) async {
        if (request.path == '/video/status' &&
            request.queryParameters['layerId'] == 2) {
          await waiting.future;
          return fixture.reply({'path': '/stale.mp4', 'state': 'playing'});
        }
        return serve(request);
      };
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.text('Screen 1'));
      await tester.pump();
      waiting.complete();
      await tester.pumpAndSettle();
      expect(find.text('正在播放：chosen.mp4'), findsOneWidget);
      expect(find.text('正在播放：stale.mp4'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      client.close();
    },
  );
}
