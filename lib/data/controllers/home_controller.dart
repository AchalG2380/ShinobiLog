import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../core/user_session.dart';

/// Manages the Home screen dashboard widget order, persisting to Firestore.
class HomeController extends GetxController {
  final _db = FirebaseFirestore.instance;

  static const List<String> _defaultOrder = [
    'motivation',
    'reminders',
    'tasks',
    'notes',
    'trackers',
    'news',
  ];

  RxList<String> widgetOrder = <String>[...HomeController._defaultOrder].obs;
  RxBool loading = true.obs;

  late final String _uid;
  String get uid => _uid;

  DocumentReference get _prefsRef => _db
      .collection('users')
      .doc(_uid)
      .collection('settings')
      .doc('preferences');

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    _loadWidgetOrder();
  }

  Future<void> _loadWidgetOrder() async {
    try {
      final doc = await _prefsRef.get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final saved = List<String>.from(data['homeWidgetOrder'] ?? []);
        if (saved.isNotEmpty) {
          // Drop obsolete keys and append any newly added default widgets.
          final validSaved = saved.where((k) => _defaultOrder.contains(k));
          final merged = [
            ...validSaved,
            ..._defaultOrder.where((k) => !saved.contains(k)),
          ];
          widgetOrder.assignAll(merged);
        }
      }
    } catch (e) {
      UserSession.reportError('load dashboard layout', e, showSnackbar: false);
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
    } catch (e) {
      UserSession.reportError('save dashboard layout', e);
    }
  }
}
