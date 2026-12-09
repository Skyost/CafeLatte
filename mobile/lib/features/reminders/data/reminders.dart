import 'dart:convert';
import 'dart:io';

import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Destination carried by existing and newly scheduled notebook notifications.
typedef ReminderTarget = ({String scope, String id});

/// Only the account and the stable entry ID are needed to open a reminder.
ReminderTarget? reminderTarget(String? payload) {
  if (payload == null) {
    return null;
  }
  try {
    final dynamic value = jsonDecode(payload);
    if (value is List && value.length >= 2 && value[0] is String && value[0].isNotEmpty as bool && value[1] is String && value[1].isNotEmpty as bool) {
      return (scope: value[0] as String, id: value[1] as String);
    }
  } on FormatException {
    return null;
  }
  return null;
}

/// Schedules the reminders of the open notebook as phone notifications.
class Reminders {
  /// Phone notification service.
  final plugin = FlutterLocalNotificationsPlugin();

  /// Retain the launch target until the notebook and its navigator are ready.
  final opened = ValueNotifier<ReminderTarget?>(null);
  Future<void>? _ready;
  Future<void> _queue = Future.value();

  Future<void> _initialize() async {
    await plugin.initialize(
      onDidReceiveNotificationResponse: (response) {
        opened.value = reminderTarget(response.payload);
      },
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_reminder'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    final NotificationAppLaunchDetails? launch = await plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      opened.value ??= reminderTarget(launch?.notificationResponse?.payload);
    }
  }

  /// Asks the user to allow notifications.
  Future<bool> requestPermission() async {
    await (_ready ??= _initialize());
    if (Platform.isAndroid) {
      return await plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission() ?? false;
    }
    return await plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true, badge: false) ?? false;
  }

  /// Whether the phone currently lets the app show notifications.
  Future<bool> permissionGranted() async {
    await (_ready ??= _initialize());
    if (Platform.isAndroid) {
      return await plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.areNotificationsEnabled() ?? false;
    }
    final NotificationsEnabledOptions? options = await plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.checkPermissions();
    return options?.isEnabled ?? false;
  }

  /// Replaces the scheduled notifications with the reminders of [entries].
  Future<void> refresh(String scope, List<Entry> entries) {
    final Future<void> result = _queue.then((_) => _apply(scope, entries));
    _queue = result.catchError((Object _) {});
    return result;
  }

  Future<void> _apply(String scope, List<Entry> entries) async {
    await (_ready ??= _initialize());
    final List<({DateTime time, Entry entry})> future = [];
    for (final entry in entries) {
      final dynamic minutes = entry.data['reminderMinutes'];
      final DateTime? start = entry.start;
      if (entry.deleted || entry.hidden || entry.data['sourceStatus'] == 'cancelled' || entry.data['done'] == true || start == null || minutes is! int || minutes < 0) {
        continue;
      }
      final DateTime time = start.subtract(Duration(minutes: minutes)).toUtc();
      if (time.isAfter(clock.now())) {
        future.add((time: time, entry: entry));
      }
    }
    future.sort((a, b) => a.time.compareTo(b.time));
    final Map<int, String?> pending = {
      for (final item in await plugin.pendingNotificationRequests()) item.id: item.payload,
    };
    int id = 1;
    for (final ({Entry entry, DateTime time}) event in future.take(60)) {
      final String payload = jsonEncode([
        scope,
        event.entry.id,
        event.entry.title,
        event.time.toIso8601String(),
        event.entry.start!.millisecondsSinceEpoch,
      ]);
      final String? old = pending.remove(id);
      if (old != payload) {
        await plugin.zonedSchedule(
          id: id,
          title: event.entry.title,
          body: '${kinds[event.entry.kind] ?? translations.common.agenda} · ${_time(event.entry.start!)}',
          scheduledDate: tz.TZDateTime.from(event.time, tz.UTC),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'agenda',
              translations.reminders.channelName,
              channelDescription: translations.reminders.channelDescription,
              importance: Importance.high,
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payload,
        );
      }
      id++;
    }
    for (final int old in pending.keys) {
      await plugin.cancel(id: old);
    }
  }

  String _time(DateTime dt) => '${dt.hour.toString().padLeft(2, '0')} h ${dt.minute.toString().padLeft(2, '0')}';
}
