import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padcontrol/core/app_config.dart';
import 'package:padcontrol/data/mobile_control_repository.dart';
import 'package:padcontrol/presentation/control_page.dart';

import 'connection_recovery_test.dart' show PlayerFixture, flush;

void main() {
  testWidgets('temperature controls stay centered with room on both sides', (
    tester,
  ) async {
    final fixture = PlayerFixture();
    fixture.intercept = (_) async => fixture.reply({
      'hvac': {'default_temperature': 26},
      'lighting': {'enabled': false},
      'projector': {'enabled': false},
    });
    final client = fixture.create();
    addTearDown(client.close);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.physicalSize = const Size(600, 900);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ControlPage(
            repository: MobileControlRepository(
              const AppConfig(serverIp: '127.0.0.1'),
              client: client,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final minus = find.widgetWithIcon(IconButton, Icons.remove);
    final plus = find.widgetWithIcon(IconButton, Icons.add);
    final temperature = find.text('26°');
    for (final (size, distance) in [
      (const Size(600, 900), 198.0),
      (const Size(1200, 600), 134.0),
      (const Size(280, 600), 82.0),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final center = tester.getCenter(temperature).dx;
      expect(center - tester.getCenter(minus).dx, moreOrLessEquals(distance));
      expect(tester.getCenter(plus).dx - center, moreOrLessEquals(distance));
      expect(tester.takeException(), isNull);
    }
    await tester.tap(plus);
    await tester.pump();
    expect(find.text('27°'), findsOneWidget);
    await tester.tap(minus);
    await tester.pump();
    expect(temperature, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'device buttons preserve labels, IDs and bindings across refresh',
    (tester) async {
      final fixture = PlayerFixture();
      var title = '投影';
      var firstName = '幕布收起';
      final commands = <Map<String, dynamic>>[];
      final release = Completer<void>();
      fixture.intercept = (request) async {
        if (request.path == '/peripherals/actions/get_config') {
          return fixture.reply({
            'hvac': {'enabled': false},
            'lighting': {'enabled': false},
            'projector': {
              'title': title,
              'items': [
                for (var i = 0; i < 8; i++)
                  {
                    'id': 'device_$i',
                    'label': i == 0 ? firstName : '设备按钮 $i',
                    'enabled': i != 1,
                    'functions': [
                      {'function_id': 'fixture', 'action': 'fixture'},
                    ],
                  },
              ],
            },
          });
        }
        commands.add(Map<String, dynamic>.from(request.data as Map));
        await release.future;
        return fixture.reply({'executed': 1});
      };
      final client = fixture.create();
      final repository = MobileControlRepository(
        const AppConfig(serverIp: '127.0.0.1'),
        client: client,
      );
      Widget page(bool active) => MaterialApp(
        home: Scaffold(
          body: ControlPage(repository: repository, active: active),
        ),
      );
      await tester.pumpWidget(page(true));
      await tester.pumpAndSettle();
      expect(find.text('设备'), findsWidgets);
      expect(find.text('投影'), findsNothing);
      expect(find.text('ON'), findsNothing);
      expect(find.text('OFF'), findsNothing);
      expect(find.text('设备按钮 1'), findsNothing);
      await tester.tap(find.text('幕布收起'));
      await flush(tester);
      await tester.tap(find.text('幕布收起'));
      await flush(tester);
      expect(commands, [
        {'region': 'projector', 'button_id': 'device_0'},
      ]);
      release.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      title = '舞台设备';
      firstName = '幕布升起';
      await tester.pumpWidget(page(false));
      await tester.pumpWidget(page(true));
      await tester.pumpAndSettle();
      expect(find.text('舞台设备'), findsWidgets);
      expect(find.text('幕布升起'), findsOneWidget);
      expect(find.text('幕布收起'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      client.close();
    },
  );
}
