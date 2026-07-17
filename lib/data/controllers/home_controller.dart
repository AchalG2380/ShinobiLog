import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../../core/auth_service.dart';

/// Manages the Home screen dashboard widget order, persisting to Firestore.
class HomeController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  static const List<String> _defaultOrder = [
    'motivation',
    'reminders',
    'tasks',
    'notes',
    'news',
  ];

  RxList<String> widgetOrder = <String>[...HomeController._defaultOrder].obs;
  RxBool loading = true.obs;

  String get uid {
    if (AuthService.isLocalGuest.value) return 'guest_user';
    return _auth.currentUser?.uid ?? 'guest_user';
  }

  DocumentReference get _prefsRef => _db
      .collection('users')
      .doc(uid)
      .collection('settings')
      .doc('preferences');

  @override
  void onInit() {
    super.onInit();
    _loadWidgetOrder();
  }

  Future<void> _loadWidgetOrder() async {
    try {
      final doc = await _prefsRef.get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        final saved = List<String>.from(data['homeWidgetOrder'] ?? []);
        if (saved.isNotEmpty) {
          // Ensure all default keys are present (handles new widgets added later)
          final merged = [
            ...saved,
            ..._defaultOrder.where((k) => !saved.contains(k)),
          ];
          widgetOrder.assignAll(merged);
        }
      }
    } catch (e) {
      // Firestore error or guest mode — use defaults
    } finally {
      loading.value = false;
    }
  }

  /// Called on drag-reorder; persists new order to Firestore.
  Future<void> saveOrder(List<String> newOrder) async {
    widgetOrder.assignAll(newOrder);
    try {
      await _prefsRef.set(
        {'homeWidgetOrder': newOrder},
        SetOptions(merge: true),
      );
    } catch (_) {
      // Offline — Firestore will sync when reconnected
    }
  }
}
