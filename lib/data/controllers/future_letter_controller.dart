import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/notification_service.dart';
import '../../core/user_session.dart';
import '../models/future_letter_model.dart';

class FutureLetterController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  final RxList<FutureLetterModel> letters = <FutureLetterModel>[].obs;
  final RxBool loading = true.obs;

  StreamSubscription? _sub;
  bool _reconciledOnce = false;
  late final String _uid;
  String get uid => _uid;

  CollectionReference get _ref =>
      _db.collection('users').doc(_uid).collection('future_letters');

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    _listen();
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }

  void _listen() {
    _sub?.cancel();
    _sub = _ref.orderBy('createdAt', descending: true).snapshots().listen(
      (snap) {
        final parsed = snap.docs.map(FutureLetterModel.fromFirestore).toList();
        letters.assignAll(parsed);
        loading.value = false;
        if (!_reconciledOnce) {
          _reconciledOnce = true;
          _reconcileUnlockNotifications(parsed);
        }
      },
      onError: (e) {
        debugPrint('Future letters listen error: $e');
        loading.value = false;
      },
    );
  }

  Future<void> _scheduleUnlockNotification(FutureLetterModel letter) async {
    if (letter.isOpened) return;
    final notifyAt = DateTime(
      letter.unlockDate.year,
      letter.unlockDate.month,
      letter.unlockDate.day,
      9,
      0,
    );
    if (!notifyAt.isAfter(DateTime.now())) return;
    await NotificationService.scheduleReminder(
      id: letter.notifId,
      title: 'A letter from your past self is unlocked',
      body: 'Open ShinobiLog to read your sealed Future Letter.',
      dateTime: notifyAt,
    );
  }

  Future<void> _reconcileUnlockNotifications(
    List<FutureLetterModel> items,
  ) async {
    for (final letter in items) {
      if (!letter.isOpened) {
        await _scheduleUnlockNotification(letter);
      }
    }
  }

  /// Seals a new immutable letter. `unlockDate` must be a future date.
  Future<bool> sealLetter({
    String? id,
    required String body,
    required DateTime unlockDate,
    DateTime? createdAt,
  }) async {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return false;

    final normalizedUnlock = FutureLetterModel.normalizeUnlockDateUtc(unlockDate);
    if (!normalizedUnlock.isAfter(DateTime.now().toUtc())) {
      debugPrint('FutureLetter seal rejected: unlockDate must be in the future.');
      return false;
    }

    final docId = (id != null && id.isNotEmpty) ? id : _uuid.v4();
    final letter = FutureLetterModel(
      id: docId,
      body: trimmed.length > 20000 ? trimmed.substring(0, 20000) : trimmed,
      createdAt: createdAt ?? DateTime.now(),
      unlockDate: normalizedUnlock,
      isOpened: false,
      notifId: NotificationService.hashId('future_letter_$docId'),
    );

    try {
      await _ref.doc(docId).set(letter.toFirestore());
      await _scheduleUnlockNotification(letter);
      return true;
    } catch (e) {
      UserSession.reportError('seal future letter', e);
      return false;
    }
  }

  /// Marks an unlocked letter as opened. Firestore rules enforce that
  /// `body`, `createdAt`, and `unlockDate` remain unchanged and that
  /// `request.time >= resource.data.unlockDate`.
  Future<bool> markOpened(String id) async {
    final idx = letters.indexWhere((l) => l.id == id);
    if (idx == -1) return false;
    final letter = letters[idx];
    if (letter.isOpened) return true;
    if (!letter.isUnlocked ||
        !letter.canMarkOpenedOnServerAt(DateTime.now().toUtc())) {
      return false;
    }

    try {
      await _ref.doc(id).update({
        'isOpened': true,
        'openedAt': Timestamp.fromDate(DateTime.now()),
      });
      await NotificationService.cancelReminder(letter.notifId);
      return true;
    } catch (e) {
      UserSession.reportError('open future letter', e);
      return false;
    }
  }

  Future<void> deleteLetter(String id) async {
    final idx = letters.indexWhere((l) => l.id == id);
    final notifId = idx != -1
        ? letters[idx].notifId
        : NotificationService.hashId('future_letter_$id');
    try {
      await NotificationService.cancelReminder(notifId);
      await _ref.doc(id).delete();
    } catch (e) {
      UserSession.reportError('delete future letter', e);
    }
  }
}
