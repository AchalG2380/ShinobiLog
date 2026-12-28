import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/user_session.dart';
import '../models/achievement_model.dart';

class AchievementController extends GetxController {
  static const int _batchLimit = 450;

  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  final RxList<AchievementModel> wins = <AchievementModel>[].obs;
  final RxBool loading = true.obs;

  StreamSubscription? _sub;
  late final String _uid;
  String get uid => _uid;

  CollectionReference get _ref =>
      _db.collection('users').doc(_uid).collection('achievements');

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
        wins.assignAll(snap.docs.map(AchievementModel.fromFirestore));
        loading.value = false;
      },
      onError: (e) {
        debugPrint('Achievements listen error: $e');
        loading.value = false;
      },
    );
  }

  Future<void> addWin({
    String? id,
    required String text,
    required int colorValue,
    double tilt = 0.0,
    DateTime? createdAt,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final docId = (id != null && id.isNotEmpty) ? id : _uuid.v4();
    final win = AchievementModel(
      id: docId,
      text: trimmed.length > 1000 ? trimmed.substring(0, 1000) : trimmed,
      createdAt: createdAt ?? DateTime.now(),
      colorValue: colorValue,
      tilt: tilt,
    );
    try {
      await _ref.doc(docId).set(win.toFirestore());
    } catch (e) {
      UserSession.reportError('save achievement', e);
    }
  }

  Future<void> removeWin(String id) async {
    try {
      await _ref.doc(id).delete();
    } catch (e) {
      UserSession.reportError('remove achievement', e);
    }
  }

  Future<void> clearAll() async {
    try {
      final snap = await _ref.get();
      for (int i = 0; i < snap.docs.length; i += _batchLimit) {
        final batch = _db.batch();
        final chunk = snap.docs.skip(i).take(_batchLimit);
        for (final doc in chunk) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (e) {
      UserSession.reportError('clear achievements', e);
    }
  }
}
