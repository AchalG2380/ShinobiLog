import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../core/notification_service.dart';
import '../../core/user_session.dart';
import '../../models/task_model.dart';
import '../../models/task_log.dart';

class TaskController extends GetxController {
  final _db = FirebaseFirestore.instance;

  RxList<TaskModel> tasks = <TaskModel>[].obs;
  RxBool loading = true.obs;
  final todayLogs = <String, TaskLog>{}.obs;
  final recentLogs = <TaskLog>[].obs;
  StreamSubscription? _tasksSub;
  StreamSubscription? _logsSub;
  final Map<int, String> _scheduledTaskReminderSignatures = {};

  /// Bound once when the controller is created for the active session UID.
  late final String _uid;

  String get uid => _uid;

  CollectionReference get _tasksRef =>
      _db.collection('users').doc(_uid).collection('tasks');

  CollectionReference get _logsRef =>
      _db.collection('users').doc(_uid).collection('logs');

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    _listenToTasks();
    _listenToRecentLogs();
  }

  @override
  void onClose() {
    _tasksSub?.cancel();
    _logsSub?.cancel();
    super.onClose();
  }

  /// Single shared real-time listener covering the last 365 days up through
  /// the end of today, powering todayLogs, streaks, and stats without N+1 reads.
  void _listenToRecentLogs() {
    final now = DateTime.now();
    final since = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 365));

    _logsSub?.cancel();
    _logsSub = _logsRef
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
        .snapshots()
        .listen((snap) {
          final all = snap.docs.map((d) => TaskLog.fromFirestore(d)).toList();
          recentLogs.assignAll(all);
          _recomputeTodayLogs(all);
        }, onError: (error) {
          debugPrint('Logs listen error: $error');
        });
  }

  void _recomputeTodayLogs(List<TaskLog> logs) {
    final now = DateTime.now();
    final todayKey = TaskLog.dateKey(now);
    final map = <String, TaskLog>{};
    for (final log in logs) {
      if (TaskLog.dateKey(log.date) == todayKey) {
        map[log.taskId] = log;
      }
    }
    todayLogs.assignAll(map);
  }

  /// Call if the app resumes after midnight to refresh [todayLogs] bounds.
  void refreshTodayLogs() => _recomputeTodayLogs(recentLogs);

  // ─── Real-time task listener ────────────────────────────────────────────────

  void _listenToTasks() {
    _tasksSub?.cancel();
    _tasksSub = _tasksRef.snapshots().listen((snap) {
      tasks.value =
          snap.docs.map((d) => TaskModel.fromFirestore(d)).toList();
      loading.value = false;
      _syncTaskNotifications();
    }, onError: (error) {
      debugPrint('Firestore listen error: $error');
      loading.value = false;
    });
  }

  Future<void> _syncTaskNotifications() async {
    final activeIds = <int>{};
    for (final task in tasks) {
      final raw = task.reminderTime;
      if (raw == null || raw.isEmpty) continue;
      final parts = raw.split(':');
      if (parts.length != 2) continue;
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour == null || minute == null) continue;

      final notifId = NotificationService.hashId('task_${task.id}');
      final signature = '${task.title}|${task.recurrence}|$raw|${task.dueDate?.toIso8601String() ?? ''}';
      activeIds.add(notifId);
      if (_scheduledTaskReminderSignatures[notifId] == signature) continue;

      final now = DateTime.now();
      DateTime target;
      DateTimeComponents? components;

      if (task.recurrence == 'daily') {
        target = DateTime(now.year, now.month, now.day, hour, minute);
        components = DateTimeComponents.time;
      } else if (task.recurrence == 'weekly') {
        target = DateTime(now.year, now.month, now.day, hour, minute);
        while (target.weekday != task.createdAt.weekday || !target.isAfter(now)) {
          target = target.add(const Duration(days: 1));
        }
        components = DateTimeComponents.dayOfWeekAndTime;
      } else if (task.recurrence == 'monthly') {
        target = _nextMonthlyDate(task.createdAt.day, hour, minute, now);
      } else {
        final base = task.dueDate ?? now;
        target = DateTime(base.year, base.month, base.day, hour, minute);
      }

      if (components != null || target.isAfter(now)) {
        await NotificationService.scheduleReminder(
          id: notifId,
          title: task.title,
          body: task.description?.isNotEmpty == true
              ? task.description!
              : 'Task reminder from ShinobiLog',
          dateTime: target,
          matchDateTimeComponents: components,
        );
        _scheduledTaskReminderSignatures[notifId] = signature;
      } else {
        await NotificationService.cancelReminder(notifId);
        _scheduledTaskReminderSignatures.remove(notifId);
      }
    }

    final removedIds = _scheduledTaskReminderSignatures.keys
        .where((id) => !activeIds.contains(id))
        .toList();
    for (final id in removedIds) {
      await NotificationService.cancelReminder(id);
      _scheduledTaskReminderSignatures.remove(id);
    }
  }

  DateTime _nextMonthlyDate(int dayOfMonth, int hour, int minute, DateTime now) {
    int clampDay(int year, int month, int desired) {
      final lastDay = DateTime(year, month + 1, 0).day;
      return desired > lastDay ? lastDay : desired;
    }

    var candidate = DateTime(now.year, now.month, clampDay(now.year, now.month, dayOfMonth), hour, minute);
    if (!candidate.isAfter(now)) {
      final nextMonth = now.month == 12 ? 1 : now.month + 1;
      final nextYear = now.month == 12 ? now.year + 1 : now.year;
      candidate = DateTime(nextYear, nextMonth, clampDay(nextYear, nextMonth, dayOfMonth), hour, minute);
    }
    return candidate;
  }

  // ─── Tasks CRUD ─────────────────────────────────────────────────────────────

  Future<void> addTask(TaskModel task) async {
    try {
      await _tasksRef.doc(task.id).set(task.toFirestore());
    } catch (e) {
      UserSession.reportError('save task', e);
    }
  }

  Future<void> updateTask(TaskModel task) async {
    try {
      await _tasksRef.doc(task.id).update(task.toFirestore());
    } catch (e) {
      UserSession.reportError('update task', e);
    }
  }

  Future<void> deleteTask(String taskId) async {
    final notifId = NotificationService.hashId('task_$taskId');
    await NotificationService.cancelReminder(notifId);
    _scheduledTaskReminderSignatures.remove(notifId);

    try {
      final logs = await _logsRef.where('taskId', isEqualTo: taskId).get();
      final refs = <DocumentReference>[
        _tasksRef.doc(taskId),
        ...logs.docs.map((d) => d.reference),
      ];
      // Chunk deletes to stay safely under Firestore's 500-op WriteBatch limit.
      for (var i = 0; i < refs.length; i += 450) {
        final batch = _db.batch();
        final chunk = refs.skip(i).take(450);
        for (final ref in chunk) {
          batch.delete(ref);
        }
        await batch.commit();
      }
    } catch (e) {
      UserSession.reportError('delete task', e);
    }
  }

  // ─── Atomic log operations ──────────────────────────────────────────────────

  DateTime _dayStart(DateTime date) => DateTime(date.year, date.month, date.day);

  /// Toggle done state atomically via a Firestore transaction.
  Future<void> toggleDone(String taskId, DateTime date) async {
    final docRef = _logsRef.doc(TaskLog(taskId: taskId, date: date).docId);
    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(docRef);
        final data = snap.data() as Map<String, dynamic>? ?? {};
        final currentDone = data['done'] == true;
        tx.set(
          docRef,
          {
            'taskId': taskId,
            'date': Timestamp.fromDate(_dayStart(date)),
            'done': !currentDone,
            if (!snap.exists) 'count': 0,
          },
          SetOptions(merge: true),
        );
      });
    } catch (e) {
      UserSession.reportError('update habit status', e);
    }
  }

  /// Increment counter atomically by [delta] (safe against rapid taps / AI logs).
  Future<void> addCount(String taskId, DateTime date, int delta) async {
    if (delta == 0) return;
    final docRef = _logsRef.doc(TaskLog(taskId: taskId, date: date).docId);
    try {
      await docRef.set(
        {
          'taskId': taskId,
          'date': Timestamp.fromDate(_dayStart(date)),
          'count': FieldValue.increment(delta),
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      UserSession.reportError('update counter', e);
    }
  }

  /// Increment counter atomically (safe against rapid double-taps).
  Future<void> incrementCount(String taskId, DateTime date) =>
      addCount(taskId, date, 1);

  /// Decrement counter atomically (floor 0).
  Future<void> decrementCount(String taskId, DateTime date) async {
    final docRef = _logsRef.doc(TaskLog(taskId: taskId, date: date).docId);
    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(docRef);
        if (!snap.exists) return;
        final data = snap.data() as Map<String, dynamic>? ?? {};
        final current = (data['count'] as num?)?.toInt() ?? 0;
        if (current > 0) {
          tx.set(docRef, {'count': current - 1}, SetOptions(merge: true));
        }
      });
    } catch (e) {
      UserSession.reportError('decrement counter', e);
    }
  }

  /// Set counter directly to a specific non-negative value.
  Future<void> updateCount(String taskId, DateTime date, int newCount) async {
    if (newCount < 0) return;
    final docRef = _logsRef.doc(TaskLog(taskId: taskId, date: date).docId);
    try {
      await docRef.set(
        {
          'taskId': taskId,
          'date': Timestamp.fromDate(_dayStart(date)),
          'count': newCount,
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      UserSession.reportError('update counter', e);
    }
  }

  // ─── Stats queries (derived from shared recentLogs stream) ──────────────────

  /// Synchronous helper returning the active daily streak for [taskId]
  /// from the cached [recentLogs] stream (zero extra Firestore reads).
  int currentStreakFor(String taskId) =>
      _computeStreak(recentLogs.where((l) => l.taskId == taskId));

  /// Synchronous helper returning logs for [taskId] within the last [days].
  List<TaskLog> logsForTaskInDays(String taskId, int days) {
    final since = DateTime.now().subtract(Duration(days: days));
    return recentLogs
        .where((log) => log.taskId == taskId && log.date.isAfter(since))
        .toList();
  }

  /// Computes the active consecutive daily streak from a list of logs (up to 365 days).
  int _computeStreak(Iterable<TaskLog> taskLogs) {
    final completedKeys = <String>{};
    for (final l in taskLogs) {
      if (l.done || l.count > 0) {
        completedKeys.add(TaskLog.dateKey(l.date));
      }
    }
    if (completedKeys.isEmpty) return 0;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    DateTime checkDate;
    if (completedKeys.contains(TaskLog.dateKey(today))) {
      checkDate = today;
    } else if (completedKeys.contains(TaskLog.dateKey(yesterday))) {
      checkDate = yesterday;
    } else {
      return 0;
    }

    int streak = 0;
    while (streak < 365 && completedKeys.contains(TaskLog.dateKey(checkDate))) {
      streak++;
      checkDate = checkDate.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Stream<List<TaskLog>> _recentLogsStream() async* {
    yield List<TaskLog>.from(recentLogs);
    yield* recentLogs.stream.map((list) => List<TaskLog>.from(list));
  }

  /// Real-time stream of logs for a task filtered from the shared cache.
  Stream<List<TaskLog>> watchLogsForTask(String taskId, int days) {
    return _recentLogsStream().map((logs) {
      final since = DateTime.now().subtract(Duration(days: days));
      return logs
          .where((log) => log.taskId == taskId && log.date.isAfter(since))
          .toList();
    });
  }

  /// Stream of active consecutive daily completion streak count for a task.
  Stream<int> watchStreak(String taskId) {
    return _recentLogsStream().map(
      (logs) => _computeStreak(logs.where((l) => l.taskId == taskId)),
    );
  }

  /// Stream of the user's highest active streak across all tasks.
  Stream<int> watchMaxStreak() {
    return _recentLogsStream().map((logs) {
      if (logs.isEmpty) return 0;
      final grouped = <String, List<TaskLog>>{};
      for (final l in logs) {
        grouped.putIfAbsent(l.taskId, () => []).add(l);
      }
      var maxStreak = 0;
      for (final list in grouped.values) {
        final s = _computeStreak(list);
        if (s > maxStreak) maxStreak = s;
      }
      return maxStreak;
    });
  }

  // ─── Today's log state (reactive) ───────────────────────────────────────────

  /// Stream of the log doc for a given taskId + today — used in Obx cards.
  Stream<TaskLog?> watchLog(String taskId) {
    final today = DateTime.now();
    final log = TaskLog(taskId: taskId, date: today);
    return _logsRef.doc(log.docId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return TaskLog.fromFirestore(doc);
    });
  }

  // ─── Summary stats ───────────────────────────────────────────────────────────

  /// Calculate completion rate for today's tasks directly from [todayLogs].
  Future<Map<String, dynamic>> getTodayStats() async {
    refreshTodayLogs();
    final todayTasks = tasks.where((t) => t.shouldShowToday).toList();
    int done = 0;
    for (final task in todayTasks) {
      final log = todayLogs[task.id];
      if (log == null) continue;
      if (task.type == 'checkbox' && log.done) done++;
      if (task.type == 'counter' && log.count > 0) done++;
    }
    return {
      'total': todayTasks.length,
      'done': done,
      'percent': todayTasks.isEmpty
          ? 0
          : ((done / todayTasks.length) * 100).round(),
    };
  }

  /// Fetch statistical insights (best day, completions count, etc.) from cache.
  Future<Map<String, dynamic>> getStatsInsights() async {
    refreshTodayLogs();
    final since = DateTime.now().subtract(const Duration(days: 30));
    final logs = recentLogs.where((l) => l.date.isAfter(since)).toList();

    if (logs.isEmpty) {
      return {
        'bestDay': 'No data',
        'bestDayCount': 0,
        'totalCompletions': 0,
        'remainingToday': tasks.where((t) => t.shouldShowToday).length,
        'doneToday': 0,
      };
    }

    final dateCounts = <String, int>{};
    final dateDisplayNames = <String, String>{};
    const months = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

    int totalCompletions = 0;
    for (final log in logs) {
      final matching = tasks.where((t) => t.id == log.taskId);
      if (matching.isEmpty) continue;
      final task = matching.first;

      final isCompleted = task.type == 'counter' ? log.count > 0 : log.done;
      if (!isCompleted) continue;

      final increment = task.type == 'counter' ? log.count : 1;
      totalCompletions += increment;

      final key = TaskLog.dateKey(log.date);
      dateCounts[key] = (dateCounts[key] ?? 0) + increment;
      dateDisplayNames[key] = '${log.date.day} ${months[log.date.month]}';
    }

    String bestDay = 'No completions yet';
    int bestDayCount = 0;
    dateCounts.forEach((key, val) {
      if (val > bestDayCount) {
        bestDayCount = val;
        bestDay = dateDisplayNames[key] ?? key;
      }
    });

    int doneToday = 0;
    final todayTasks = tasks.where((t) => t.shouldShowToday).toList();
    for (final t in todayTasks) {
      final log = todayLogs[t.id];
      if (log == null) continue;
      if (t.type == 'checkbox' && log.done) doneToday++;
      if (t.type == 'counter' && log.count > 0) doneToday++;
    }
    final remainingToday = todayTasks.length - doneToday;

    return {
      'bestDay': bestDay,
      'bestDayCount': bestDayCount,
      'totalCompletions': totalCompletions,
      'remainingToday': remainingToday >= 0 ? remainingToday : 0,
      'doneToday': doneToday,
    };
  }
}
