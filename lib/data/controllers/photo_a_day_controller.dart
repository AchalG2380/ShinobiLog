import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../core/media_storage_service.dart';
import '../../core/user_session.dart';
import '../models/photo_day_entry_model.dart';
import '../models/photo_day_month_note_model.dart';

class PhotoADayController extends GetxController {
  static const Duration _notesDebounce = Duration(milliseconds: 500);

  final _db = FirebaseFirestore.instance;

  /// Daily entries keyed by `yyyy-MM-dd`.
  final RxMap<String, PhotoDayEntryModel> entries =
      <String, PhotoDayEntryModel>{}.obs;

  /// Monthly reflection notes keyed by `yyyy-MM`.
  final RxMap<String, String> monthNotes = <String, String>{}.obs;
  final RxBool loading = true.obs;

  StreamSubscription? _entriesSub;
  StreamSubscription? _noteSub;
  final Map<String, Timer> _noteTimers = {};
  String _activeMonthKey = '';

  late final String _uid;
  String get uid => _uid;

  CollectionReference get _entriesRef =>
      _db.collection('users').doc(_uid).collection('photo_a_day');
  CollectionReference get _notesRef =>
      _db.collection('users').doc(_uid).collection('photo_a_day_months');

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    final now = DateTime.now();
    watchMonth(now.year, now.month);
  }

  @override
  void onClose() {
    _entriesSub?.cancel();
    _noteSub?.cancel();
    for (final t in _noteTimers.values) {
      t.cancel();
    }
    _noteTimers.clear();
    super.onClose();
  }

  void watchMonth(int year, int month) {
    final monthKey = PhotoDayMonthNoteModel.monthKeyFor(year, month);
    if (monthKey == _activeMonthKey && _entriesSub != null) return;
    _activeMonthKey = monthKey;

    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);

    loading.value = true;
    _entriesSub?.cancel();
    _entriesSub = _entriesRef
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThan: Timestamp.fromDate(end))
        .snapshots()
        .listen(
          (snap) {
            for (final doc in snap.docs) {
              final model = PhotoDayEntryModel.fromFirestore(doc);
              entries[model.dateKey] = model;
            }
            loading.value = false;
          },
          onError: (e) {
            debugPrint('PhotoADay listen error [$monthKey]: $e');
            loading.value = false;
          },
        );

    _noteSub?.cancel();
    _noteSub = _notesRef.doc(monthKey).snapshots().listen(
      (snap) {
        if (snap.exists) {
          final model = PhotoDayMonthNoteModel.fromFirestore(snap);
          monthNotes[monthKey] = model.notes;
        } else {
          monthNotes[monthKey] = '';
        }
      },
      onError: (e) => debugPrint('PhotoADay month note error [$monthKey]: $e'),
    );
  }

  Future<void> saveEntry(PhotoDayEntryModel entry) async {
    final normalized = PhotoDayEntryModel.normalizeDate(entry.date);
    final key = PhotoDayEntryModel.dateKeyFor(normalized);
    final toSave = entry.copyWith(
      dateKey: key,
      date: normalized,
      updatedAt: DateTime.now(),
    );
    entries[key] = toSave;
    try {
      await _entriesRef.doc(key).set(toSave.toFirestore());
    } catch (e) {
      UserSession.reportError('save photo entry', e);
    }
  }

  /// Uploads raw image bytes through [MediaStorageService] and persists the
  /// resulting entry. Throws [MediaStorageNotConfiguredException] while cloud
  /// storage is not yet configured.
  Future<PhotoDayEntryModel?> uploadPhotoForDate({
    required DateTime date,
    required Uint8List bytes,
    String? caption,
    String contentType = 'image/jpeg',
  }) async {
    final normalized = PhotoDayEntryModel.normalizeDate(date);
    final key = PhotoDayEntryModel.dateKeyFor(normalized);
    final uploaded = await MediaStorageService.instance.uploadImage(
      uid: _uid,
      folder: 'photo_a_day',
      fileName: '$key.jpg',
      bytes: bytes,
      contentType: contentType,
    );
    final entry = PhotoDayEntryModel(
      dateKey: key,
      date: normalized,
      imageUrl: uploaded.url,
      storagePath: uploaded.storagePath,
      caption: caption?.trim(),
      updatedAt: DateTime.now(),
    );
    await saveEntry(entry);
    return entry;
  }

  Future<void> deleteEntry(DateTime date) async {
    final key = PhotoDayEntryModel.dateKeyFor(date);
    final existing = entries.remove(key);
    try {
      if (existing?.storagePath != null && existing!.storagePath!.isNotEmpty) {
        await MediaStorageService.instance.deleteByPath(existing.storagePath!);
      }
      await _entriesRef.doc(key).delete();
    } catch (e) {
      UserSession.reportError('delete photo entry', e);
    }
  }

  void saveMonthNotes(
    int year,
    int month,
    String notes, {
    bool immediate = false,
  }) {
    final monthKey = PhotoDayMonthNoteModel.monthKeyFor(year, month);
    monthNotes[monthKey] = notes;

    _noteTimers.remove(monthKey)?.cancel();
    if (immediate) {
      _persistMonthNotes(year, month, monthKey, notes);
    } else {
      _noteTimers[monthKey] = Timer(
        _notesDebounce,
        () => _persistMonthNotes(year, month, monthKey, notes),
      );
    }
  }

  Future<void> _persistMonthNotes(
    int year,
    int month,
    String monthKey,
    String notes,
  ) async {
    _noteTimers.remove(monthKey);
    final safeNotes = notes.length > 10000 ? notes.substring(0, 10000) : notes;
    try {
      final model = PhotoDayMonthNoteModel(
        monthKey: monthKey,
        year: year,
        month: month,
        notes: safeNotes,
        updatedAt: DateTime.now(),
      );
      await _notesRef.doc(monthKey).set(model.toFirestore());
    } catch (e) {
      UserSession.reportError('save monthly photo notes', e);
    }
  }
}
