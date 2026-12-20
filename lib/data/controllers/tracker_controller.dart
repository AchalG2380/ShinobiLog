import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/notification_service.dart';
import '../../core/user_session.dart';
import '../models/tracker_model.dart';
import '../models/tracker_row_model.dart';

class TrackerController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  RxList<TrackerModel> trackers = <TrackerModel>[].obs;
  RxList<TrackerRow> activeRows = <TrackerRow>[].obs;
  final RxList<Map<String, dynamic>> dueRevisions = <Map<String, dynamic>>[].obs;
  RxBool loading = true.obs;
  RxBool loadingRows = false.obs;

  StreamSubscription? _trackersSub;
  StreamSubscription? _rowsSub;
  String? _activeTrackerId;

  // Per-revision-tracker real-time row listeners (avoids repeated full .get() scans)
  final Map<String, StreamSubscription> _revisionSubs = {};
  final Map<String, List<TrackerRow>> _revisionRowsCache = {};

  late final String _uid;
  String get uid => _uid;

  CollectionReference get _trackersRef =>
      _db.collection('users').doc(_uid).collection('trackers');

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    _listenToTrackers();
  }

  @override
  void onClose() {
    _trackersSub?.cancel();
    _rowsSub?.cancel();
    for (final sub in _revisionSubs.values) {
      sub.cancel();
    }
    _revisionSubs.clear();
    _revisionRowsCache.clear();
    super.onClose();
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  void _syncRevisionListeners() {
    final revisionTrackers =
        trackers.where((t) => t.type == TrackerType.revision).toList();
    final activeIds = revisionTrackers.map((t) => t.id).toSet();

    // Cancel listeners for deleted/non-revision trackers
    final staleIds =
        _revisionSubs.keys.where((id) => !activeIds.contains(id)).toList();
    for (final id in staleIds) {
      _revisionSubs.remove(id)?.cancel();
      _revisionRowsCache.remove(id);
    }

    // Attach listeners for newly added revision trackers
    for (final tracker in revisionTrackers) {
      if (_revisionSubs.containsKey(tracker.id)) continue;
      _revisionSubs[tracker.id] = _trackersRef
          .doc(tracker.id)
          .collection('rows')
          .snapshots()
          .listen((snap) {
        _revisionRowsCache[tracker.id] =
            snap.docs.map((d) => TrackerRow.fromFirestore(d)).toList();
        _recomputeDueRevisions();
      }, onError: (e) {
        debugPrint('Revision listener error [${tracker.id}]: $e');
      });
    }
    _recomputeDueRevisions();
  }

  /// Public refresh hook (e.g. when the app resumes past midnight).
  void refreshDueRevisions() => _recomputeDueRevisions();

  void _recomputeDueRevisions() {
    final now = DateTime.now();
    final list = <Map<String, dynamic>>[];
    for (final tracker in trackers.where((t) => t.type == TrackerType.revision)) {
      final rows = _revisionRowsCache[tracker.id] ?? const [];
      for (final row in rows) {
        final dueDays = <int>[];
        if (!row.day3Done &&
            row.day3Due != null &&
            (row.day3Due!.isBefore(now) || _isSameDay(row.day3Due!, now))) {
          dueDays.add(3);
        }
        if (!row.day7Done &&
            row.day7Due != null &&
            (row.day7Due!.isBefore(now) || _isSameDay(row.day7Due!, now))) {
          dueDays.add(7);
        }
        if (!row.day21Done &&
            row.day21Due != null &&
            (row.day21Due!.isBefore(now) || _isSameDay(row.day21Due!, now))) {
          dueDays.add(21);
        }
        if (dueDays.isNotEmpty) {
          list.add({
            'tracker': tracker,
            'row': row,
            'dueDays': dueDays,
          });
        }
      }
    }
    dueRevisions.assignAll(list);
  }

  DateTime? _notificationTimeForDue(DateTime dueDate) {
    final now = DateTime.now();
    final morning = DateTime(dueDate.year, dueDate.month, dueDate.day, 9, 0);
    if (morning.isAfter(now)) return morning;
    // If due today after 9 AM (e.g. backdated topic), alert shortly instead of dropping silently.
    if (_isSameDay(dueDate, now)) return now.add(const Duration(minutes: 1));
    return null; // Truly in the past
  }

  void _listenToTrackers() {
    loading.value = true;
    _trackersSub?.cancel();
    _trackersSub = _trackersRef.snapshots().listen((snap) {
      trackers.assignAll(
        snap.docs.map((d) => TrackerModel.fromFirestore(d)).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );
      loading.value = false;
      _syncRevisionListeners();
    }, onError: (e) {
      debugPrint('TrackerController listen error: $e');
      loading.value = false;
    });
  }

  void listenToRows(String trackerId) {
    if (_activeTrackerId != trackerId) {
      _activeTrackerId = trackerId;
      activeRows.clear();
    }
    loadingRows.value = true;
    _rowsSub?.cancel();
    _rowsSub = _trackersRef
        .doc(trackerId)
        .collection('rows')
        .orderBy('date', descending: true)
        .snapshots()
        .listen((snap) {
      activeRows.assignAll(
        snap.docs.map((d) => TrackerRow.fromFirestore(d)).toList(),
      );
      loadingRows.value = false;
    }, onError: (e) {
      debugPrint('Tracker rows listen error: $e');
      loadingRows.value = false;
    });
  }

  Future<void> createTracker(TrackerModel tracker) async {
    try {
      await _trackersRef.doc(tracker.id).set(tracker.toFirestore());
    } catch (e) {
      UserSession.reportError('create tracker', e);
      rethrow;
    }
  }

  Future<void> deleteTracker(String trackerId) async {
    try {
      _revisionSubs.remove(trackerId)?.cancel();
      _revisionRowsCache.remove(trackerId);

      final rowsSnap = await _trackersRef.doc(trackerId).collection('rows').get();
      for (final doc in rowsSnap.docs) {
        final row = TrackerRow.fromFirestore(doc);
        if (row.day3NotifId != null) await NotificationService.cancelReminder(row.day3NotifId!);
        if (row.day7NotifId != null) await NotificationService.cancelReminder(row.day7NotifId!);
        if (row.day21NotifId != null) await NotificationService.cancelReminder(row.day21NotifId!);
      }

      // Chunk deletes safely under Firestore's 500-op WriteBatch limit.
      final refs = <DocumentReference>[
        ...rowsSnap.docs.map((d) => d.reference),
        _trackersRef.doc(trackerId),
      ];
      for (var i = 0; i < refs.length; i += 450) {
        final batch = _db.batch();
        for (final ref in refs.skip(i).take(450)) {
          batch.delete(ref);
        }
        await batch.commit();
      }
      _recomputeDueRevisions();
    } catch (e) {
      UserSession.reportError('delete tracker', e);
    }
  }

  Future<void> saveRow(String trackerId, TrackerRow row) async {
    try {
      await _trackersRef
          .doc(trackerId)
          .collection('rows')
          .doc(row.id)
          .set(row.toFirestore(), SetOptions(merge: true));
    } catch (e) {
      UserSession.reportError('save tracker entry', e);
      rethrow;
    }
  }

  Future<void> deleteRow(String trackerId, String rowId) async {
    try {
      final docRef = _trackersRef.doc(trackerId).collection('rows').doc(rowId);
      final doc = await docRef.get();
      if (doc.exists) {
        final row = TrackerRow.fromFirestore(doc);
        if (row.day3NotifId != null) await NotificationService.cancelReminder(row.day3NotifId!);
        if (row.day7NotifId != null) await NotificationService.cancelReminder(row.day7NotifId!);
        if (row.day21NotifId != null) await NotificationService.cancelReminder(row.day21NotifId!);
        await docRef.delete();
      }
    } catch (e) {
      UserSession.reportError('delete tracker entry', e);
    }
  }

  /// Add a revision schedule topic, calculate Day 3/7/21, schedule notifications
  Future<void> addRevisionTopic({
    required String trackerId,
    required String topic,
    required DateTime firstLearned,
  }) async {
    final rowId = _uuid.v4();
    final day3Due = firstLearned.add(const Duration(days: 3));
    final day7Due = firstLearned.add(const Duration(days: 7));
    final day21Due = firstLearned.add(const Duration(days: 21));

    final day3NotifId = NotificationService.hashId('${rowId}_day3');
    final day7NotifId = NotificationService.hashId('${rowId}_day7');
    final day21NotifId = NotificationService.hashId('${rowId}_day21');

    final d3Time = _notificationTimeForDue(day3Due);
    if (d3Time != null) {
      await NotificationService.scheduleReminder(
        id: day3NotifId,
        title: 'Revision Due (Day 3)',
        body: 'Time to revise: $topic',
        dateTime: d3Time,
      );
    }

    final d7Time = _notificationTimeForDue(day7Due);
    if (d7Time != null) {
      await NotificationService.scheduleReminder(
        id: day7NotifId,
        title: 'Revision Due (Day 7)',
        body: 'Time to revise: $topic',
        dateTime: d7Time,
      );
    }

    final d21Time = _notificationTimeForDue(day21Due);
    if (d21Time != null) {
      await NotificationService.scheduleReminder(
        id: day21NotifId,
        title: 'Revision Due (Day 21)',
        body: 'Time to revise: $topic',
        dateTime: d21Time,
      );
    }

    final row = TrackerRow(
      id: rowId,
      date: firstLearned,
      values: {},
      createdAt: DateTime.now(),
      topic: topic,
      firstLearnedDate: firstLearned,
      day3Due: day3Due,
      day7Due: day7Due,
      day21Due: day21Due,
      day3Done: false,
      day7Done: false,
      day21Done: false,
      day3NotifId: day3NotifId,
      day7NotifId: day7NotifId,
      day21NotifId: day21NotifId,
    );

    await saveRow(trackerId, row);
  }

  /// Toggle Revision Checkpoint Done status and cancel/reschedule notification
  Future<void> toggleRevisionCheckpoint({
    required String trackerId,
    required TrackerRow row,
    required int dayIndex, // 3, 7, or 21
    required bool done,
  }) async {
    final updates = <String, dynamic>{};
    int? notifId;
    DateTime? dueTime;

    if (dayIndex == 3) {
      updates['day3Done'] = done;
      notifId = row.day3NotifId;
      dueTime = row.day3Due;
    } else if (dayIndex == 7) {
      updates['day7Done'] = done;
      notifId = row.day7NotifId;
      dueTime = row.day7Due;
    } else if (dayIndex == 21) {
      updates['day21Done'] = done;
      notifId = row.day21NotifId;
      dueTime = row.day21Due;
    }

    if (notifId != null) {
      if (done) {
        await NotificationService.cancelReminder(notifId);
      } else if (dueTime != null) {
        final notifTime = _notificationTimeForDue(dueTime);
        if (notifTime != null) {
          await NotificationService.scheduleReminder(
            id: notifId,
            title: 'Revision Due (Day $dayIndex)',
            body: 'Time to revise: ${row.topic}',
            dateTime: notifTime,
          );
        }
      }
    }

    try {
      await _trackersRef.doc(trackerId).collection('rows').doc(row.id).update(updates);
    } catch (e) {
      UserSession.reportError('update revision status', e);
    }
  }

  /// Fetches the latest rows for a single tracker and formats an AI summary.
  Future<String> getTrackerSummaryForAI(String trackerId) async {
    final tracker = trackers.firstWhereOrNull((t) => t.id == trackerId);
    if (tracker == null) return 'Tracker not found.';
    try {
      final rowsSnap = await _trackersRef
          .doc(tracker.id)
          .collection('rows')
          .orderBy('date', descending: true)
          .limit(30)
          .get();
      final rows = rowsSnap.docs.map((d) => TrackerRow.fromFirestore(d)).toList();
      return _formatTrackerSummary(tracker, rows);
    } catch (e) {
      debugPrint('Error summarizing tracker ${tracker.id}: $e');
      return 'Tracker Name: ${tracker.name} (unable to load entries)';
    }
  }

  /// Fetches the latest rows for every tracker and builds an accurate AI summary.
  Future<String> getAllSummariesForAI() async {
    if (trackers.isEmpty) return 'No trackers configured.';
    final buffer = StringBuffer();
    for (final tracker in trackers) {
      try {
        final rowsSnap = await _trackersRef
            .doc(tracker.id)
            .collection('rows')
            .orderBy('date', descending: true)
            .limit(30)
            .get();
        final rows = rowsSnap.docs.map((d) => TrackerRow.fromFirestore(d)).toList();
        buffer.writeln(_formatTrackerSummary(tracker, rows));
      } catch (e) {
        debugPrint('Error summarizing tracker ${tracker.id}: $e');
        buffer.writeln('Tracker Name: ${tracker.name} (unable to load entries)');
      }
      buffer.writeln('----------------------------------------');
    }
    return buffer.toString();
  }

  /// Formats currently active tracker data into a clean structure for Gemini AI queries
  String getSummaryForAI(String trackerId) {
    final tracker = trackers.firstWhereOrNull((t) => t.id == trackerId);
    if (tracker == null) return 'Tracker not found.';
    final rows = _activeTrackerId == trackerId ? activeRows.take(30).toList() : <TrackerRow>[];
    return _formatTrackerSummary(tracker, rows);
  }

  String _formatTrackerSummary(TrackerModel tracker, List<TrackerRow> lastRows) {
    final buffer = StringBuffer();
    buffer.writeln('Tracker Name: ${tracker.name}');
    buffer.writeln('Type: ${tracker.type.name}');
    buffer.writeln('Description: ${tracker.description}');
    buffer.writeln('Data Log rows (last 30 entries):');

    if (lastRows.isEmpty) {
      buffer.writeln('No entries logged yet.');
      return buffer.toString();
    }

    if (tracker.type == TrackerType.revision) {
      for (final r in lastRows) {
        buffer.writeln('- Topic: "${r.topic}" | Learned: ${r.firstLearnedDate?.toIso8601String().split('T')[0]} '
            '| Day 3 Done: ${r.day3Done} | Day 7 Done: ${r.day7Done} | Day 21 Done: ${r.day21Done}');
      }
    } else {
      final headerCols = tracker.columns.map((c) => c.name).join(' | ');
      buffer.writeln('Date | $headerCols');

      for (final r in lastRows) {
        final dateStr = r.date.toIso8601String().split('T')[0];
        final vals = tracker.columns.map((col) {
          final rawVal = r.values[col.id];
          if (rawVal == null) return '-';
          if (col.type == ColumnType.sublist && rawVal is List) {
            return rawVal.map((item) {
              if (item is Map) {
                return '"${item['word'] ?? ''}" -> "${item['definition'] ?? ''}"';
              }
              return item.toString();
            }).join(', ');
          }
          return rawVal.toString();
        }).join(' | ');
        buffer.writeln('$dateStr | $vals');
      }
    }

    return buffer.toString();
  }
}
