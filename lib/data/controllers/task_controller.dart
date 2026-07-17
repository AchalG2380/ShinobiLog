import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../../core/auth_service.dart';
import '../../models/task_model.dart';
import '../../models/task_log.dart';

class TaskController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  RxList<TaskModel> tasks = <TaskModel>[].obs;
  RxBool loading = true.obs;
  final todayLogs = <String, TaskLog>{}.obs;
  StreamSubscription? _tasksSub;
  StreamSubscription? _logsSub;

  String get uid {
    if (AuthService.isLocalGuest.value) return "guest_user";
    return _auth.currentUser?.uid ?? "guest_user";
  }

  CollectionReference get _tasksRef =>
      _db.collection('users').doc(uid).collection('tasks');

  CollectionReference get _logsRef =>
      _db.collection('users').doc(uid).collection('logs');

  @override
  void onInit() {
    super.onInit();
    _listenToTasks();
    _listenToTodayLogs();
  }

  @override
  void onClose() {
    _tasksSub?.cancel();
    _logsSub?.cancel();
    super.onClose();
  }

  void _listenToTodayLogs() {
    final today = DateTime.now();
    final startOfToday = DateTime(today.year, today.month, today.day);

    _logsSub = _logsRef
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfToday))
        .snapshots()
        .listen((snap) {
          final map = <String, TaskLog>{};
          for (final doc in snap.docs) {
            final log = TaskLog.fromFirestore(doc);
            map[log.taskId] = log;
          }
          todayLogs.assignAll(map);
        }, onError: (error) {
          debugPrint('Logs listen error: $error');
          // Don't crash — just keep todayLogs empty
        });
  }


  // ─── Real-time task listener ────────────────────────────────────────────────

  void _listenToTasks() {
    _tasksSub = _tasksRef.snapshots().listen((snap) {
      tasks.value =
          snap.docs.map((d) => TaskModel.fromFirestore(d)).toList();
      loading.value = false;
    }, onError: (error) {
      debugPrint("Firestore listen error: $error");
      loading.value = false; // Stop loading spinner so app doesn't hang
    });
  }

  // ─── Tasks CRUD ─────────────────────────────────────────────────────────────

  Future<void> addTask(TaskModel task) =>
      _tasksRef.doc(task.id).set(task.toFirestore());

  Future<void> updateTask(TaskModel task) =>
      _tasksRef.doc(task.id).update(task.toFirestore());

  Future<void> deleteTask(String taskId) async {
    await _tasksRef.doc(taskId).delete();
    // Also delete all logs for this task
    final logs = await _logsRef
        .where('taskId', isEqualTo: taskId)
        .get();
    for (final doc in logs.docs) {
      await doc.reference.delete();
    }
  }

  // ─── Log operations ─────────────────────────────────────────────────────────

  /// Get existing log for today or create a blank one (no-duplicate pattern)
  Future<TaskLog> getOrCreateLog(String taskId, DateTime date) async {
    final log = TaskLog(taskId: taskId, date: date);
    final doc = await _logsRef.doc(log.docId).get();
    if (doc.exists) return TaskLog.fromFirestore(doc);
    await _logsRef.doc(log.docId).set(log.toFirestore());
    return log;
  }

  /// Toggle done state for a checkbox task
  Future<void> toggleDone(String taskId, DateTime date) async {
    final log = await getOrCreateLog(taskId, date);
    await _logsRef.doc(log.docId).update({'done': !log.done});
  }

  /// Increment counter for a counter task
  Future<void> incrementCount(String taskId, DateTime date) async {
    final log = await getOrCreateLog(taskId, date);
    await _logsRef.doc(log.docId).update({'count': log.count + 1});
  }

  /// Decrement counter (min 0) for a counter task
  Future<void> decrementCount(String taskId, DateTime date) async {
    final log = await getOrCreateLog(taskId, date);
    if (log.count > 0) {
      await _logsRef.doc(log.docId).update({'count': log.count - 1});
    }
  }

  /// Set counter directly to a specific value
  Future<void> updateCount(String taskId, DateTime date, int newCount) async {
    final log = await getOrCreateLog(taskId, date);
    if (newCount >= 0) {
      await _logsRef.doc(log.docId).update({'count': newCount});
    }
  }

  // ─── Stats queries ───────────────────────────────────────────────────────────

  /// Real-time stream of logs for a task, filtered locally in Dart to avoid index requirements
  Stream<List<TaskLog>> watchLogsForTask(String taskId, int days) {
    final since = DateTime.now().subtract(Duration(days: days));
    return _logsRef
        .where('date', isGreaterThan: Timestamp.fromDate(since))
        .snapshots()
        .map((snap) {
          return snap.docs
              .map((d) => TaskLog.fromFirestore(d))
              .where((log) => log.taskId == taskId)
              .toList();
        });
  }
  /// Stream of active consecutive daily completion streak count for a task
  Stream<int> watchStreak(String taskId) {
    final since = DateTime.now().subtract(const Duration(days: 30));
    return _logsRef
        .where('date', isGreaterThan: Timestamp.fromDate(since))
        .snapshots()
        .map((snap) {
          final logs = snap.docs
              .map((d) => TaskLog.fromFirestore(d))
              .where((log) => log.taskId == taskId)
              .toList();

          logs.sort((a, b) => b.date.compareTo(a.date));

          if (logs.isEmpty) return 0;

          final today = DateTime.now();
          final todayKey = '${today.year}-${today.month}-${today.day}';
          final yesterday = today.subtract(const Duration(days: 1));
          final yesterdayKey = '${yesterday.year}-${yesterday.month}-${yesterday.day}';

          final completedMap = <String, bool>{};
          for (final l in logs) {
            final key = '${l.date.year}-${l.date.month}-${l.date.day}';
            completedMap[key] = l.done || l.count > 0;
          }

          final bool completedToday = completedMap[todayKey] ?? false;
          final bool completedYesterday = completedMap[yesterdayKey] ?? false;

          if (!completedToday && !completedYesterday) {
            return 0;
          }

          int streak = 0;
          DateTime checkDate = completedToday ? today : yesterday;

          for (int i = 0; i < 30; i++) {
            final checkKey = '${checkDate.year}-${checkDate.month}-${checkDate.day}';
            final isCompleted = completedMap[checkKey] ?? false;
            if (isCompleted) {
              streak++;
              checkDate = checkDate.subtract(const Duration(days: 1));
            } else {
              break;
            }
          }

          return streak;
        });
  }

  /// Stream of the user's highest active streak across all tasks
  Stream<int> watchMaxStreak() {
    final since = DateTime.now().subtract(const Duration(days: 30));
    return _logsRef
        .where('date', isGreaterThan: Timestamp.fromDate(since))
        .snapshots()
        .map((snap) {
          final logs = snap.docs.map((d) => TaskLog.fromFirestore(d)).toList();
          if (logs.isEmpty) return 0;

          final taskLogs = <String, List<TaskLog>>{};
          for (final l in logs) {
            taskLogs.putIfAbsent(l.taskId, () => []).add(l);
          }

          int maxStreak = 0;
          final today = DateTime.now();
          final todayKey = '${today.year}-${today.month}-${today.day}';
          final yesterday = today.subtract(const Duration(days: 1));
          final yesterdayKey = '${yesterday.year}-${yesterday.month}-${yesterday.day}';

          for (final entry in taskLogs.entries) {
            final list = entry.value;
            list.sort((a, b) => b.date.compareTo(a.date));

            final completedMap = <String, bool>{};
            for (final l in list) {
              final key = '${l.date.year}-${l.date.month}-${l.date.day}';
              completedMap[key] = l.done || l.count > 0;
            }

            final bool completedToday = completedMap[todayKey] ?? false;
            final bool completedYesterday = completedMap[yesterdayKey] ?? false;

            if (!completedToday && !completedYesterday) continue;

            int currentStreak = 0;
            DateTime checkDate = completedToday ? today : yesterday;

            for (int i = 0; i < 30; i++) {
              final checkKey = '${checkDate.year}-${checkDate.month}-${checkDate.day}';
              final isCompleted = completedMap[checkKey] ?? false;
              if (isCompleted) {
                currentStreak++;
                checkDate = checkDate.subtract(const Duration(days: 1));
              } else {
                break;
              }
            }

            if (currentStreak > maxStreak) {
              maxStreak = currentStreak;
            }
          }

          return maxStreak;
        });
  }
  // ─── Today's log state (reactive) ───────────────────────────────────────────

  /// Stream of the log doc for a given taskId + today — used in Obx cards
  Stream<TaskLog?> watchLog(String taskId) {
    final today = DateTime.now();
    final log = TaskLog(taskId: taskId, date: today);
    return _logsRef.doc(log.docId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return TaskLog.fromFirestore(doc);
    });
  }

  // ─── Summary stats ───────────────────────────────────────────────────────────

  /// Calculate completion rate for today's tasks
  Future<Map<String, dynamic>> getTodayStats() async {
    final today = DateTime.now();
    final todayTasks =
        tasks.where((t) => t.shouldShowToday).toList();
    int done = 0;
    for (final task in todayTasks) {
      final log = TaskLog(taskId: task.id, date: today);
      final doc = await _logsRef.doc(log.docId).get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        if (task.type == 'checkbox' && (data['done'] == true)) done++;
        if (task.type == 'counter' && (data['count'] ?? 0) > 0) done++;
      }
    }
    return {
      'total': todayTasks.length,
      'done': done,
      'percent': todayTasks.isEmpty
          ? 0
          : ((done / todayTasks.length) * 100).round(),
    };
  }

  /// Fetch statistical insights (best day, completions count, etc.)
  Future<Map<String, dynamic>> getStatsInsights() async {
    final since = DateTime.now().subtract(const Duration(days: 30));
    final snap = await _logsRef
        .where('date', isGreaterThan: Timestamp.fromDate(since))
        .get();

    final logs = snap.docs.map((d) => TaskLog.fromFirestore(d)).toList();
    if (logs.isEmpty) {
      return {
        'bestDay': 'No data',
        'bestDayCount': 0,
        'totalCompletions': 0,
        'remainingToday': 0,
        'doneToday': 0,
      };
    }

    // 1. Group completions by date string (yyyy-MM-dd)
    final dateCounts = <String, int>{};
    final dateDisplayNames = <String, String>{};
    
    const months = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

    for (final log in logs) {
      final isCompleted = log.done || log.count > 0;
      if (!isCompleted) continue;

      final matching = tasks.where((t) => t.id == log.taskId);
      if (matching.isEmpty) continue;
      final task = matching.first;

      final key = '${log.date.year}-${log.date.month.toString().padLeft(2, '0')}-${log.date.day.toString().padLeft(2, '0')}';
      dateCounts[key] = (dateCounts[key] ?? 0) + (task.type == 'counter' ? log.count : 1);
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

    // 2. Count total completions in 30 days
    int totalCompletions = 0;
    for (final log in logs) {
      final matching = tasks.where((t) => t.id == log.taskId);
      if (matching.isEmpty) continue;
      final task = matching.first;

      if (task.type == 'counter') {
        totalCompletions += log.count;
      } else if (log.done) {
        totalCompletions += 1;
      }
    }

    // 3. Today's stats
    int doneToday = 0;
    
    final todayTasks = tasks.where((t) => t.shouldShowToday).toList();
    for (final t in todayTasks) {
      final log = todayLogs[t.id];
      if (log != null) {
        if (t.type == 'checkbox' && log.done) doneToday++;
        if (t.type == 'counter' && log.count > 0) doneToday++;
      }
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
