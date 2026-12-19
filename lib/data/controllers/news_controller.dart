import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../core/news_service.dart';
import '../../core/user_session.dart';
import '../models/news_item.dart';

class NewsController extends GetxController {
  final _db = FirebaseFirestore.instance;

  RxList<NewsItem> headlines = <NewsItem>[].obs;
  RxList<String> selectedTopics = <String>['Technology'].obs;
  RxString selectedRegion = 'IN'.obs;
  RxBool isLoading = false.obs;

  static const Map<String, Map<String, String>> availableRegions = {
    'IN': {'label': 'India (English)', 'hl': 'en-IN', 'gl': 'IN', 'ceid': 'IN:en'},
    'US': {'label': 'United States', 'hl': 'en-US', 'gl': 'US', 'ceid': 'US:en'},
    'GB': {'label': 'United Kingdom', 'hl': 'en-GB', 'gl': 'GB', 'ceid': 'GB:en'},
    'CA': {'label': 'Canada', 'hl': 'en-CA', 'gl': 'CA', 'ceid': 'CA:en'},
    'AU': {'label': 'Australia', 'hl': 'en-AU', 'gl': 'AU', 'ceid': 'AU:en'},
  };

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
    _loadTopics().then((_) => refresh());
  }

  Future<void> _loadTopics() async {
    try {
      final doc = await _prefsRef.get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final saved = List<String>.from(data['newsTopics'] ?? []);
        if (saved.isNotEmpty) selectedTopics.assignAll(saved);
        final region = data['newsRegion'] as String?;
        if (region != null && availableRegions.containsKey(region)) {
          selectedRegion.value = region;
        }
      }
    } catch (e) {
      UserSession.reportError('load news topics', e, showSnackbar: false);
    }
  }

  Future<void> saveRegion(String regionCode) async {
    if (!availableRegions.containsKey(regionCode)) return;
    selectedRegion.value = regionCode;
    try {
      await _prefsRef.set({'newsRegion': regionCode}, SetOptions(merge: true));
    } catch (e) {
      UserSession.reportError('save news region', e);
    }
    await refresh(force: true);
  }

  Future<void> saveTopics(List<String> topics) async {
    selectedTopics.assignAll(topics);
    try {
      await _prefsRef.set({'newsTopics': topics}, SetOptions(merge: true));
    } catch (e) {
      UserSession.reportError('save news topics', e);
    }
    await refresh(force: true);
  }

  /// Refresh headlines across ALL selected topics — respects 2-hour cache.
  @override
  // ignore: annotate_overrides
  Future<void> refresh({bool force = false}) async {
    if (!force && _lastFetchTime != null) {
      final diff = DateTime.now().difference(_lastFetchTime!);
      if (diff.inHours < 2) return;
    }
    if (selectedTopics.isEmpty) return;

    final regionCfg = availableRegions[selectedRegion.value] ?? availableRegions['IN']!;
    isLoading.value = true;
    try {
      final results = await Future.wait(
        selectedTopics.map(
          (topic) => NewsService.fetchHeadlines(
            topic,
            language: regionCfg['hl']!,
            country: regionCfg['gl']!,
            ceid: regionCfg['ceid']!,
          ),
        ),
      );

      // Interleave results across topics and deduplicate by link/title.
      final merged = <NewsItem>[];
      final seen = <String>{};
      final maxLen = results.fold<int>(0, (m, r) => r.length > m ? r.length : m);
      for (var i = 0; i < maxLen && merged.length < 15; i++) {
        for (final list in results) {
          if (i >= list.length || merged.length >= 15) continue;
          final item = list[i];
          final key = item.link.isNotEmpty ? item.link : item.title.toLowerCase();
          if (seen.add(key)) merged.add(item);
        }
      }

      headlines.assignAll(merged);
      _lastFetchTime = DateTime.now();
    } catch (e) {
      UserSession.reportError('refresh news headlines', e, showSnackbar: false);
    } finally {
      isLoading.value = false;
    }
  }
}
