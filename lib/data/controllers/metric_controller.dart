import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/auth_service.dart';
import '../models/metric_model.dart';

class MetricController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _uuid = const Uuid();

  RxList<BodyMetric> metrics = <BodyMetric>[].obs;
  RxBool loading = true.obs;

  String get uid {
    if (AuthService.isLocalGuest.value) return 'guest_user';
    return _auth.currentUser?.uid ?? 'guest_user';
  }

  CollectionReference get _metricsRef =>
      _db.collection('users').doc(uid).collection('metrics');

  /// Last 90 days sorted ascending for chart
  List<BodyMetric> get chartMetrics {
    final cutoff = DateTime.now().subtract(const Duration(days: 90));
    return metrics
        .where((m) => m.date.isAfter(cutoff))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  BodyMetric? get latestMetric =>
      metrics.isEmpty ? null : metrics.reduce((a, b) => a.date.isAfter(b.date) ? a : b);

  @override
  void onInit() {
    super.onInit();
    _listenToMetrics();
  }

  void _listenToMetrics() {
    _metricsRef.orderBy('date', descending: true).snapshots().listen((snap) {
      metrics.assignAll(snap.docs.map((d) => BodyMetric.fromFirestore(d)));
      loading.value = false;
    }, onError: (e) {
      debugPrint('Metrics listen error: $e');
      loading.value = false;
    });
  }

  Future<void> addMetric({
    required double weight,
    double? height,
    DateTime? date,
    String? note,
  }) async {
    final id = _uuid.v4();
    final metric = BodyMetric(
      id: id,
      weight: weight,
      height: height,
      date: date ?? DateTime.now(),
      note: note,
    );
    await _metricsRef.doc(id).set(metric.toFirestore());
  }

  Future<void> deleteMetric(String metricId) async {
    await _metricsRef.doc(metricId).delete();
  }
}
