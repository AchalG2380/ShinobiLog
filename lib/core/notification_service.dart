import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'web_notification_stub.dart'
    if (dart.library.js_interop) 'web_notification_web.dart';

class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static final Map<int, Timer> _webTimers = {};

  static const AndroidNotificationDetails _androidDetails =
      AndroidNotificationDetails(
        'shinobilog_reminders',
        'ShinobiLog Reminders',
        channelDescription: 'Reminder notifications from ShinobiLog',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );

  static const DarwinNotificationDetails _darwinDetails =
      DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

  static const NotificationDetails _details = NotificationDetails(
    android: _androidDetails,
    iOS: _darwinDetails,
    macOS: _darwinDetails,
  );

  /// Call once in main() before runApp
  static Future<void> initialize() async {
    if (_initialized) return;
    if (kIsWeb) {
      _initialized = true;
      return;
    }
    try {
      tz.initializeTimeZones();

      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );

      await _plugin.initialize(initSettings);
      _initialized = true;
    } catch (e) {
      debugPrint('NotificationService init error: $e');
    }
  }

  /// Request notification permissions (Android 13+, iOS/macOS, Web)
  static Future<void> requestPermissions() async {
    if (kIsWeb) {
      await requestWebNotificationPermission();
      return;
    }
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      await android?.requestExactAlarmsPermission();

      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (e) {
      debugPrint('NotificationService permission error: $e');
    }
  }

  /// Advance a past [dateTime] to the next future slot for recurring schedules.
  static DateTime _nextTriggerTime(
    DateTime dateTime,
    DateTimeComponents? matchDateTimeComponents,
  ) {
    final now = DateTime.now();
    var target = dateTime;
    if (matchDateTimeComponents == DateTimeComponents.time) {
      while (!target.isAfter(now)) {
        target = target.add(const Duration(days: 1));
      }
    } else if (matchDateTimeComponents == DateTimeComponents.dayOfWeekAndTime) {
      while (!target.isAfter(now)) {
        target = target.add(const Duration(days: 7));
      }
    }
    return target;
  }

  /// Schedule a one-time or recurring notification at the given [dateTime].
  /// Pass [matchDateTimeComponents] (`DateTimeComponents.time` for daily,
  /// `DateTimeComponents.dayOfWeekAndTime` for weekly) for repeating alerts.
  static Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime dateTime,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    if (!_initialized) return;
    final target = _nextTriggerTime(dateTime, matchDateTimeComponents);
    if (target.isBefore(DateTime.now())) return;

    if (kIsWeb) {
      _scheduleWebTimer(
        id: id,
        title: title,
        body: body,
        target: target,
        matchDateTimeComponents: matchDateTimeComponents,
      );
      return;
    }

    final scheduled = tz.TZDateTime.from(target.toUtc(), tz.UTC);
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        _details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: matchDateTimeComponents,
      );
    } catch (e) {
      debugPrint('NotificationService exact schedule failed, retrying inexact: $e');
      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          scheduled,
          _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: matchDateTimeComponents,
        );
      } catch (e2) {
        debugPrint('NotificationService schedule error: $e2');
      }
    }
  }

  static void _scheduleWebTimer({
    required int id,
    required String title,
    required String body,
    required DateTime target,
    DateTimeComponents? matchDateTimeComponents,
  }) {
    _webTimers.remove(id)?.cancel();
    final delay = target.difference(DateTime.now());
    // Avoid Dart VM/JS setTimeout 32-bit overflow (~24.8 days).
    if (delay.isNegative || delay.inDays > 24) return;
    _webTimers[id] = Timer(delay, () {
      _webTimers.remove(id);
      showWebNotification(title, body);
      if (matchDateTimeComponents != null) {
        final next = _nextTriggerTime(
          target.add(const Duration(seconds: 1)),
          matchDateTimeComponents,
        );
        _scheduleWebTimer(
          id: id,
          title: title,
          body: body,
          target: next,
          matchDateTimeComponents: matchDateTimeComponents,
        );
      }
    });
  }

  /// Cancel a specific notification by id
  static Future<void> cancelReminder(int id) async {
    if (!_initialized) return;
    if (kIsWeb) {
      _webTimers.remove(id)?.cancel();
      return;
    }
    try {
      await _plugin.cancel(id);
    } catch (e) {
      debugPrint('NotificationService cancel error: $e');
    }
  }

  /// Cancel all pending notifications
  static Future<void> cancelAll() async {
    if (!_initialized) return;
    if (kIsWeb) {
      for (final timer in _webTimers.values) {
        timer.cancel();
      }
      _webTimers.clear();
      return;
    }
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('NotificationService cancelAll error: $e');
    }
  }

  /// Convert a string reminder id to a deterministic positive 31-bit int (FNV-1a).
  static int hashId(String reminderId) {
    var hash = 0x811c9dc5;
    for (final codeUnit in reminderId.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }
}
