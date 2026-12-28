import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/user_session.dart';
import '../models/book_model.dart';

class BookshelfController extends GetxController {
  static const int _batchLimit = 450;

  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  final RxList<BookModel> books = <BookModel>[].obs;
  final RxBool loading = true.obs;

  StreamSubscription? _sub;
  late final String _uid;
  String get uid => _uid;

  CollectionReference get _ref =>
      _db.collection('users').doc(_uid).collection('books');

  int get readCount => books.where((b) => b.isRead).length;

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
    _sub = _ref
        .orderBy('order')
        .orderBy('createdAt')
        .snapshots()
        .listen(
          (snap) {
            books.assignAll(snap.docs.map(BookModel.fromFirestore));
            loading.value = false;
          },
          onError: (e) {
            debugPrint('Bookshelf listen error: $e');
            loading.value = false;
          },
        );
  }

  Future<void> addBook({
    String? id,
    required String title,
    bool isRead = false,
    required int spineColorValue,
    double heightFactor = 0.9,
    double width = 28.0,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final now = DateTime.now();
    final docId = (id != null && id.isNotEmpty) ? id : _uuid.v4();
    final book = BookModel(
      id: docId,
      title: trimmed.length > 200 ? trimmed.substring(0, 200) : trimmed,
      isRead: isRead,
      spineColorValue: spineColorValue,
      heightFactor: heightFactor,
      width: width,
      order: books.length,
      createdAt: now,
      updatedAt: now,
    );
    try {
      await _ref.doc(docId).set(book.toFirestore());
    } catch (e) {
      UserSession.reportError('add book', e);
    }
  }

  Future<void> updateBook(BookModel book) async {
    try {
      await _ref
          .doc(book.id)
          .set(book.copyWith(updatedAt: DateTime.now()).toFirestore());
    } catch (e) {
      UserSession.reportError('update book', e);
    }
  }

  Future<void> toggleRead(String id) async {
    final idx = books.indexWhere((b) => b.id == id);
    if (idx == -1) return;
    final current = books[idx];
    try {
      await _ref.doc(id).update({
        'isRead': !current.isRead,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      UserSession.reportError('update book status', e);
    }
  }

  Future<void> deleteBook(String id) async {
    try {
      await _ref.doc(id).delete();
    } catch (e) {
      UserSession.reportError('delete book', e);
    }
  }

  /// Syncs a full list snapshot (matches `BookshelfScreen.onBooksChanged`).
  /// Upserts current entries with normalized `order` and deletes removed docs.
  Future<void> syncBooks(List<BookModel> nextBooks) async {
    final now = DateTime.now();
    final nextIds = nextBooks.map((b) => b.id).toSet();
    final toDelete = books
        .where((b) => !nextIds.contains(b.id))
        .map((b) => _ref.doc(b.id))
        .toList();

    final ops = <void Function(WriteBatch)>[];
    for (int i = 0; i < nextBooks.length; i++) {
      final b = nextBooks[i].copyWith(order: i, updatedAt: now);
      ops.add((batch) => batch.set(_ref.doc(b.id), b.toFirestore()));
    }
    for (final docRef in toDelete) {
      ops.add((batch) => batch.delete(docRef));
    }

    try {
      for (int i = 0; i < ops.length; i += _batchLimit) {
        final batch = _db.batch();
        for (final op in ops.skip(i).take(_batchLimit)) {
          op(batch);
        }
        await batch.commit();
      }
    } catch (e) {
      UserSession.reportError('sync bookshelf', e);
    }
  }
}
