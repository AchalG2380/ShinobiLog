import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const AndroidNotificationDetails _androidDetails =
      AndroidNotificationDetails(
        'lifeos_reminders',
        'LifeOS Reminders',
        channelDescription: 'Reminder notifications from ShinobiLog',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );

  static const NotificationDetails _details = NotificationDetails(
    android: _androidDetails,
  );

  /// Call once in main() before runApp
  static Future<void> initialize() async {
    if (_initialized) return;
    tz.initializeTimeZones();

    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await _plugin.initialize(initSettings);
    _initialized = true;
  }

  /// Request notification permission (Android 13+)
  static Future<void> requestPermissions() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  /// Schedule a one-time notification at the given dateTime
  static Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime dateTime,
  }) async {
    if (dateTime.isBefore(DateTime.now())) return;
    try {
      final scheduled = tz.TZDateTime.from(dateTime, tz.local);
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        _details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (e) {
      debugPrint('NotificationService schedule error: $e');
    }
  }

  /// Cancel a specific notification by id
  static Future<void> cancelReminder(int id) async {
    await _plugin.cancel(id);
  }

  /// Cancel all pending notifications
  static Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  /// Convert a string reminder id to a stable int for the notification system
  static int hashId(String reminderId) =>
      reminderId.hashCode.abs() % 100000;
}
