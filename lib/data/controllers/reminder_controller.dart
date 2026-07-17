import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/auth_service.dart';
import '../../core/notification_service.dart';
import '../models/reminder_model.dart';

class ReminderController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _uuid = const Uuid();

  RxList<ReminderModel> reminders = <ReminderModel>[].obs;
  RxBool loading = true.obs;

  String get uid {
    if (AuthService.isLocalGuest.value) return 'guest_user';
    return _auth.currentUser?.uid ?? 'guest_user';
  }

  CollectionReference get _remindersRef =>
      _db.collection('users').doc(uid).collection('reminders');

  List<ReminderModel> get upcomingReminders =>
      reminders.where((r) => r.isUpcoming).toList()
        ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

  @override
  void onInit() {
    super.onInit();
    _listenToReminders();
  }

  void _listenToReminders() {
    _remindersRef.snapshots().listen((snap) {
      reminders.assignAll(
        snap.docs.map((d) => ReminderModel.fromFirestore(d)).toList(),
      );
      loading.value = false;
      _rescheduleAll();
    }, onError: (e) {
      debugPrint('ReminderController listen error: $e');
      loading.value = false;
    });
  }

  /// Re-schedules all upcoming reminders from Firestore (called on app open)
  Future<void> _rescheduleAll() async {
    await NotificationService.cancelAll();
    for (final r in reminders.where((r) => r.isUpcoming)) {
      await NotificationService.scheduleReminder(
        id: NotificationService.hashId(r.id),
        title: r.title,
        body: 'Reminder from ShinobiLog',
        dateTime: r.dateTime,
      );
    }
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
    await _remindersRef.doc(id).set(reminder.toFirestore());
    await NotificationService.scheduleReminder(
      id: NotificationService.hashId(id),
      title: title,
      body: 'Reminder from ShinobiLog',
      dateTime: dateTime,
    );
  }

  Future<void> markCompleted(String reminderId) async {
    await _remindersRef.doc(reminderId).update({'isCompleted': true});
    await NotificationService.cancelReminder(
      NotificationService.hashId(reminderId),
    );
  }

  Future<void> deleteReminder(String reminderId) async {
    await _remindersRef.doc(reminderId).delete();
    await NotificationService.cancelReminder(
      NotificationService.hashId(reminderId),
    );
  }
}
