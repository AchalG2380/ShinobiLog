import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/quote_service.dart';
import '../../core/user_session.dart';
import '../models/quote_model.dart';

class QuoteController extends GetxController {
  final _db = FirebaseFirestore.instance;

  Rx<QuoteModel?> currentQuote = Rx<QuoteModel?>(null);
  RxList<QuoteModel> pinnedQuotes = <QuoteModel>[].obs;
  RxList<QuoteModel> recentQuotes = <QuoteModel>[].obs;
  RxBool isLoading = true.obs;
  RxString selectedCatalogue = 'inspirational'.obs;

  StreamSubscription? _pinnedSub;

  static const String _catalogueKey = 'motivation_catalogue';

  late final String _uid;
  String get uid => _uid;

  CollectionReference get _pinnedRef =>
      _db.collection('users').doc(_uid).collection('pinned_quotes');

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    _loadCatalogue().then((_) {
      fetchNewQuote();
      _listenToPinnedQuotes();
    });
  }

  Future<void> _loadCatalogue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      selectedCatalogue.value = prefs.getString(_catalogueKey) ?? 'inspirational';
    } catch (_) {}
  }

  Future<void> setCatalogue(String catalogue) async {
    selectedCatalogue.value = catalogue;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_catalogueKey, catalogue);
    } catch (_) {}
    await fetchNewQuote();
  }

  Future<void> fetchNewQuote() async {
    isLoading.value = true;
    try {
      final quote = await QuoteService.fetchRandomQuote(selectedCatalogue.value);
      // Add old current to recent (max 3)
      if (currentQuote.value != null) {
        recentQuotes.insert(0, currentQuote.value!);
        if (recentQuotes.length > 3) recentQuotes.removeLast();
      }
      currentQuote.value = quote;
    } catch (e) {
      debugPrint('QuoteController fetchNewQuote error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    _pinnedSub?.cancel();
    super.onClose();
  }

  void _listenToPinnedQuotes() {
    _pinnedSub?.cancel();
    _pinnedSub = _pinnedRef.orderBy('pinnedAt', descending: true).snapshots().listen((snap) {
      pinnedQuotes.assignAll(
        snap.docs.map((d) => QuoteModel.fromFirestore(d)).toList(),
      );
    }, onError: (e) {
      debugPrint('Pinned quotes listen error: $e');
    });
  }

  Future<void> pinQuote(QuoteModel quote) async {
    final pinned = quote.copyWith(pinnedAt: DateTime.now());
    try {
      await _pinnedRef.doc(quote.id).set(pinned.toFirestore());
    } catch (e) {
      debugPrint('Pin error: $e');
    }
  }

  Future<void> pinCurrentQuote() async {
    final q = currentQuote.value;
    if (q == null) return;
    await pinQuote(q);
  }

  Future<void> unpinQuote(String quoteId) async {
    try {
      await _pinnedRef.doc(quoteId).delete();
    } catch (e) {
      debugPrint('Unpin error: $e');
    }
  }

  bool isCurrentPinned() {
    final q = currentQuote.value;
    if (q == null) return false;
    return pinnedQuotes.any((p) => p.id == q.id);
  }
}
