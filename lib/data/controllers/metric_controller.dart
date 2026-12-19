import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/user_session.dart';
import '../models/metric_model.dart';

class MetricController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  RxList<BodyMetric> metrics = <BodyMetric>[].obs;
  RxBool loading = true.obs;

  StreamSubscription? _metricsSub;

  late final String _uid;
  String get uid => _uid;

  CollectionReference get _metricsRef =>
      _db.collection('users').doc(_uid).collection('metrics');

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
    _uid = UserSession.uid;
    _listenToMetrics();
  }

  @override
  void onClose() {
    _metricsSub?.cancel();
    super.onClose();
  }

  void _listenToMetrics() {
    _metricsSub?.cancel();
    _metricsSub = _metricsRef.orderBy('date', descending: true).snapshots().listen((snap) {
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
    try {
      await _metricsRef.doc(id).set(metric.toFirestore());
    } catch (e) {
      UserSession.reportError('save body metric', e);
    }
  }

  Future<void> deleteMetric(String metricId) async {
    try {
      await _metricsRef.doc(metricId).delete();
    } catch (e) {
      UserSession.reportError('delete body metric', e);
    }
  }
}
