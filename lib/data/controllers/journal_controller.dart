import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/auth_service.dart';
import '../models/journal_model.dart';

class JournalController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _uuid = const Uuid();

  RxList<JournalEntry> entries = <JournalEntry>[].obs;
  RxList<MoneyTransaction> transactions = <MoneyTransaction>[].obs;
  RxBool loading = true.obs;

  String get uid {
    if (AuthService.isLocalGuest.value) return 'guest_user';
    return _auth.currentUser?.uid ?? 'guest_user';
  }

  CollectionReference get _journalRef =>
      _db.collection('users').doc(uid).collection('journal');
  CollectionReference get _moneyRef =>
      _db.collection('users').doc(uid).collection('money');

  Set<String> get entryDateKeys =>
      entries.map((e) => JournalEntry.docIdFor(e.date)).toSet();

  @override
  void onInit() {
    super.onInit();
    _listenToEntries();
    _listenToTransactions();
  }

  void _listenToEntries() {
    _journalRef.orderBy('date', descending: true).snapshots().listen((snap) {
      entries.assignAll(snap.docs.map((d) => JournalEntry.fromFirestore(d)));
      loading.value = false;
    }, onError: (e) {
      debugPrint('Journal listen error: $e');
      loading.value = false;
    });
  }

  void _listenToTransactions() {
    _moneyRef.orderBy('date', descending: true).snapshots().listen((snap) {
      transactions.assignAll(
        snap.docs.map((d) => MoneyTransaction.fromFirestore(d)),
      );
    }, onError: (e) => debugPrint('Money listen error: $e'));
  }

  JournalEntry? getEntryForDate(DateTime date) {
    final key = JournalEntry.docIdFor(date);
    final matches = entries.where((e) => JournalEntry.docIdFor(e.date) == key);
    return matches.isEmpty ? null : matches.first;
  }

  /// Save or update a journal entry (upsert by date key)
  Future<JournalEntry> saveEntry({
    required DateTime date,
    required String title,
    required String body,
    String? mood,
  }) async {
    final docId = JournalEntry.docIdFor(date);
    final existing = getEntryForDate(date);
    final now = DateTime.now();
    final entry = JournalEntry(
      id: docId,
      title: title,
      body: body,
      mood: mood ?? existing?.mood,
      date: date,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    await _journalRef.doc(docId).set(entry.toFirestore());
    return entry;
  }

  Future<void> deleteEntry(String docId) async {
    await _journalRef.doc(docId).delete();
  }

  // ── Money CRUD ────────────────────────────────────────────────────────────

  List<MoneyTransaction> transactionsForDate(DateTime date) {
    final key = JournalEntry.docIdFor(date);
    return transactions
        .where((t) => JournalEntry.docIdFor(t.date) == key)
        .toList();
  }

  List<MoneyTransaction> transactionsForMonth(int year, int month) {
    return transactions
        .where((t) => t.date.year == year && t.date.month == month)
        .toList();
  }

  Future<void> addTransaction({
    required double amount,
    required String type,
    required String category,
    required String note,
    required DateTime date,
  }) async {
    final id = _uuid.v4();
    final tx = MoneyTransaction(
      id: id,
      amount: amount,
      type: type,
      category: category,
      note: note,
      date: date,
    );
    await _moneyRef.doc(id).set(tx.toFirestore());
  }

  Future<void> deleteTransaction(String txId) async {
    await _moneyRef.doc(txId).delete();
  }

  /// Monthly summary: total income, expense, investment
  Map<String, double> monthlySummary(int year, int month) {
    final txs = transactionsForMonth(year, month);
    double income = 0, expense = 0, investment = 0;
    for (final t in txs) {
      switch (t.type) {
        case 'income': income += t.amount; break;
        case 'expense': expense += t.amount; break;
        case 'investment': investment += t.amount; break;
      }
    }
    return {'income': income, 'expense': expense, 'investment': investment};
  }
}
