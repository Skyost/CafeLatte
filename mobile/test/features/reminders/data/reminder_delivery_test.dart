import 'package:cafe_latte/features/reminders/data/reminders.dart';
import 'package:checks/checks.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final TestDefaultBinaryMessenger messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  for (final TargetPlatform platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test(
      'le canal de notifications $platform transmet le lancement et les touchers suivants',
      () async {
        debugDefaultTargetPlatformOverride = platform;
        if (platform == TargetPlatform.android) {
          AndroidFlutterLocalNotificationsPlugin.registerWith();
        } else {
          IOSFlutterLocalNotificationsPlugin.registerWith();
        }
        addTearDown(() {
          debugDefaultTargetPlatformOverride = null;
          messenger.setMockMethodCallHandler(channel, null);
          channel.setMethodCallHandler(null);
        });
        const Map<String, Object> response = {
          'notificationId': 7,
          'notificationResponseType': 0,
          'payload': '["local","cours"]',
        };
        messenger.setMockMethodCallHandler(
          channel,
          (call) async => switch (call.method) {
            'initialize' => true,
            'getNotificationAppLaunchDetails' => {
              'notificationLaunchedApp': true,
              'notificationResponse': response,
            },
            'pendingNotificationRequests' => [],
            _ => null,
          },
        );
        final reminders = Reminders();
        await reminders.refresh('local', []);
        check(reminders.opened.value).equals((scope: 'local', id: 'cours'));
        reminders.opened.value = null;
        await messenger.handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(
              'didReceiveNotificationResponse',
              Map<String, Object?>.of(response)..['payload'] = '["local","reunion"]',
            ),
          ),
          null,
        );
        check(reminders.opened.value).equals((scope: 'local', id: 'reunion'));
      },
    );
  }
}
