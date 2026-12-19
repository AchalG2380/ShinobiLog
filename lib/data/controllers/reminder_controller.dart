import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/notification_service.dart';
import '../../core/user_session.dart';
import '../models/reminder_model.dart';

class ReminderController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  RxList<ReminderModel> reminders = <ReminderModel>[].obs;
  RxBool loading = true.obs;

  StreamSubscription? _remindersSub;
  final Set<int> _scheduledNotifIds = {};

  late final String _uid;
  String get uid => _uid;

  CollectionReference get _remindersRef =>
      _db.collection('users').doc(_uid).collection('reminders');

  List<ReminderModel> get upcomingReminders =>
      reminders.where((r) => r.isUpcoming).toList()
        ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    _listenToReminders();
  }

  @override
  void onClose() {
    _remindersSub?.cancel();
    super.onClose();
  }

  void _listenToReminders() {
    _remindersSub?.cancel();
    _remindersSub = _remindersRef.snapshots().listen((snap) {
      reminders.assignAll(
        snap.docs.map((d) => ReminderModel.fromFirestore(d)).toList(),
      );
      loading.value = false;
      _syncNotifications();
    }, onError: (e) {
      debugPrint('ReminderController listen error: $e');
      loading.value = false;
    });
  }

  DateTimeComponents? _matchComponentsFor(String? recurrence) {
    switch (recurrence) {
      case 'daily':
        return DateTimeComponents.time;
      case 'weekly':
        return DateTimeComponents.dayOfWeekAndTime;
      default:
        return null;
    }
  }

  /// Syncs only reminder notifications without cancelling notifications owned
  /// by other features (such as spaced-repetition tracker checkpoints).
  Future<void> _syncNotifications() async {
    final activeIds = <int>{};
    for (final r in reminders.where((r) => r.isUpcoming)) {
      final notifId = NotificationService.hashId(r.id);
      activeIds.add(notifId);
      if (!_scheduledNotifIds.contains(notifId)) {
        await NotificationService.scheduleReminder(
          id: notifId,
          title: r.title,
          body: 'Reminder from ShinobiLog',
          dateTime: r.nextOccurrence,
          matchDateTimeComponents: _matchComponentsFor(r.recurrence),
        );
      }
    }
    final removedIds = _scheduledNotifIds.difference(activeIds);
    for (final id in removedIds) {
      await NotificationService.cancelReminder(id);
    }
    _scheduledNotifIds
      ..clear()
      ..addAll(activeIds);
  }

  Future<void> addReminder({
    required String title,
    required DateTime dateTime,
    String? recurrence,
  }) async {
    final id = _uuid.v4();
    final reminder = ReminderModel(
      id: id,
      title: title,
      dateTime: dateTime,
      recurrence: recurrence,
    );
    try {
      await _remindersRef.doc(id).set(reminder.toFirestore());
      final notifId = NotificationService.hashId(id);
      _scheduledNotifIds.add(notifId);
      await NotificationService.scheduleReminder(
        id: notifId,
        title: title,
        body: 'Reminder from ShinobiLog',
        dateTime: reminder.nextOccurrence,
        matchDateTimeComponents: _matchComponentsFor(recurrence),
      );
    } catch (e) {
      UserSession.reportError('add reminder', e);
    }
  }

  Future<void> markCompleted(String reminderId) async {
    final existing = reminders.firstWhereOrNull((r) => r.id == reminderId);
    final notifId = NotificationService.hashId(reminderId);
    try {
      if (existing != null &&
          (existing.recurrence == 'daily' || existing.recurrence == 'weekly')) {
        final step = existing.recurrence == 'daily'
            ? const Duration(days: 1)
            : const Duration(days: 7);
        var nextDate = existing.dateTime.add(step);
        final now = DateTime.now();
        while (!nextDate.isAfter(now)) {
          nextDate = nextDate.add(step);
        }
        await _remindersRef.doc(reminderId).update({
          'dateTime': Timestamp.fromDate(nextDate),
          'isCompleted': false,
        });
        _scheduledNotifIds.add(notifId);
        await NotificationService.scheduleReminder(
          id: notifId,
          title: existing.title,
          body: 'Reminder from ShinobiLog',
          dateTime: nextDate,
          matchDateTimeComponents: _matchComponentsFor(existing.recurrence),
        );
        return;
      }

      await _remindersRef.doc(reminderId).update({'isCompleted': true});
      _scheduledNotifIds.remove(notifId);
      await NotificationService.cancelReminder(notifId);
    } catch (e) {
      UserSession.reportError('update reminder', e);
    }
  }

  Future<void> deleteReminder(String reminderId) async {
    try {
      await _remindersRef.doc(reminderId).delete();
      final notifId = NotificationService.hashId(reminderId);
      _scheduledNotifIds.remove(notifId);
      await NotificationService.cancelReminder(notifId);
    } catch (e) {
      UserSession.reportError('delete reminder', e);
    }
  }
}
