import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../core/user_session.dart';
import '../models/one_sentence_entry_model.dart';

class OneSentenceController extends GetxController {
  static const Duration _saveDebounce = Duration(milliseconds: 500);

  final _db = FirebaseFirestore.instance;

  /// Reactive map keyed by `yyyy-MM-dd`.
  final RxMap<String, OneSentenceEntryModel> entries =
      <String, OneSentenceEntryModel>{}.obs;
  final RxBool loading = true.obs;

  StreamSubscription? _monthSub;
  final Map<String, Timer> _debounceTimers = {};
  String _activeMonthKey = '';

  late final String _uid;
  String get uid => _uid;

  CollectionReference get _ref =>
      _db.collection('users').doc(_uid).collection('one_sentence_entries');

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    final now = DateTime.now();
    watchMonth(now.year, now.month);
  }

  @override
  void onClose() {
    _monthSub?.cancel();
    for (final timer in _debounceTimers.values) {
      timer.cancel();
    }
    _debounceTimers.clear();
    super.onClose();
  }

  /// Streams only the requested month (`[start, nextMonthStart)`) to avoid
  /// unbounded full-history Firestore reads.
  void watchMonth(int year, int month) {
    final monthKey = '$year-${month.toString().padLeft(2, '0')}';
    if (monthKey == _activeMonthKey && _monthSub != null) return;
    _activeMonthKey = monthKey;

    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);

    loading.value = true;
    _monthSub?.cancel();
    _monthSub = _ref
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThan: Timestamp.fromDate(end))
        .snapshots()
        .listen(
          (snap) {
            for (final doc in snap.docs) {
              final model = OneSentenceEntryModel.fromFirestore(doc);
              entries[model.dateKey] = model;
            }
            loading.value = false;
          },
          onError: (e) {
            debugPrint('OneSentence listen error [$monthKey]: $e');
            loading.value = false;
          },
        );
  }

  /// Convenience map matching `OneSentenceADayScreen.initialEntries`.
  Map<String, String> getMonthEntriesMap(int year, int month) {
    final prefix = '$year-${month.toString().padLeft(2, '0')}-';
    final result = <String, String>{};
    for (final e in entries.entries) {
      if (e.key.startsWith(prefix)) {
        result[e.key] = e.value.sentence;
      }
    }
    return result;
  }

  /// Debounced save per date key. Deletes the document if [sentence] is empty.
  void saveSentence(DateTime date, String sentence, {bool immediate = false}) {
    final normalized = OneSentenceEntryModel.normalizeDate(date);
    final key = OneSentenceEntryModel.dateKeyFor(normalized);
    final trimmed = sentence.trim();

    if (trimmed.isEmpty) {
      entries.remove(key);
    } else {
      entries[key] = OneSentenceEntryModel(
        dateKey: key,
        date: normalized,
        sentence: trimmed.length > 1000 ? trimmed.substring(0, 1000) : trimmed,
        updatedAt: DateTime.now(),
      );
    }

    _debounceTimers.remove(key)?.cancel();
    if (immediate) {
      _persistSentence(key, normalized, trimmed);
    } else {
      _debounceTimers[key] = Timer(
        _saveDebounce,
        () => _persistSentence(key, normalized, trimmed),
      );
    }
  }

  Future<void> _persistSentence(
    String key,
    DateTime normalizedDate,
    String trimmed,
  ) async {
    _debounceTimers.remove(key);
    try {
      if (trimmed.isEmpty) {
        await _ref.doc(key).delete();
      } else {
        final model = OneSentenceEntryModel(
          dateKey: key,
          date: normalizedDate,
          sentence: trimmed.length > 1000 ? trimmed.substring(0, 1000) : trimmed,
          updatedAt: DateTime.now(),
        );
        await _ref.doc(key).set(model.toFirestore());
      }
    } catch (e) {
      UserSession.reportError('save sentence', e);
    }
  }
}
