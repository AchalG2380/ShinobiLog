import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../core/auth_service.dart';
import '../../core/news_service.dart';
import '../models/news_item.dart';

class NewsController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  RxList<NewsItem> headlines = <NewsItem>[].obs;
  RxList<String> selectedTopics = <String>['Technology'].obs;
  RxBool isLoading = false.obs;

  static const List<String> availableTopics = [
    'Technology',
    'Business',
    'Sports',
    'Health',
    'Science',
    'Entertainment',
    'World',
    'India',
  ];

  DateTime? _lastFetchTime;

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
    _loadTopics().then((_) => refresh());
  }

  Future<void> _loadTopics() async {
    try {
      final doc = await _prefsRef.get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        final saved = List<String>.from(data['newsTopics'] ?? []);
        if (saved.isNotEmpty) selectedTopics.assignAll(saved);
      }
    } catch (_) {}
  }

  Future<void> saveTopics(List<String> topics) async {
    selectedTopics.assignAll(topics);
    try {
      await _prefsRef.set({'newsTopics': topics}, SetOptions(merge: true));
    } catch (_) {}
    await refresh();
  }

  /// Refresh headlines — respects 2-hour cache
  @override
  // ignore: annotate_overrides
  Future<void> refresh({bool force = false}) async {
    if (!force && _lastFetchTime != null) {
      final diff = DateTime.now().difference(_lastFetchTime!);
      if (diff.inHours < 2) return;
    }
    if (selectedTopics.isEmpty) return;

    isLoading.value = true;
    try {
      final topic = selectedTopics.first; // Use first selected topic
      final items = await NewsService.fetchHeadlines(topic);
      headlines.assignAll(items);
      _lastFetchTime = DateTime.now();
    } catch (e) {
      debugPrint('NewsController refresh error: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
