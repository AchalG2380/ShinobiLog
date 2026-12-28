import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/user_session.dart';
import '../models/movie_model.dart';

class MoviesController extends GetxController {
  static const int _batchLimit = 450;

  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  final RxList<MovieModel> movies = <MovieModel>[].obs;
  final RxBool loading = true.obs;

  StreamSubscription? _sub;
  late final String _uid;
  String get uid => _uid;

  CollectionReference get _ref =>
      _db.collection('users').doc(_uid).collection('movies');

  int get watchedCount => movies.where((m) => m.isWatched).length;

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
            movies.assignAll(snap.docs.map(MovieModel.fromFirestore));
            loading.value = false;
          },
          onError: (e) {
            debugPrint('Movies listen error: $e');
            loading.value = false;
          },
        );
  }

  Future<void> addMovie({
    String? id,
    required String title,
    bool isWatched = false,
    required int frameColorValue,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final now = DateTime.now();
    final docId = (id != null && id.isNotEmpty) ? id : _uuid.v4();
    final movie = MovieModel(
      id: docId,
      title: trimmed.length > 200 ? trimmed.substring(0, 200) : trimmed,
      isWatched: isWatched,
      frameColorValue: frameColorValue,
      order: movies.length,
      createdAt: now,
      updatedAt: now,
    );
    try {
      await _ref.doc(docId).set(movie.toFirestore());
    } catch (e) {
      UserSession.reportError('add movie', e);
    }
  }

  Future<void> updateMovie(MovieModel movie) async {
    try {
      await _ref
          .doc(movie.id)
          .set(movie.copyWith(updatedAt: DateTime.now()).toFirestore());
    } catch (e) {
      UserSession.reportError('update movie', e);
    }
  }

  Future<void> toggleWatched(String id) async {
    final idx = movies.indexWhere((m) => m.id == id);
    if (idx == -1) return;
    final current = movies[idx];
    try {
      await _ref.doc(id).update({
        'isWatched': !current.isWatched,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      UserSession.reportError('update movie status', e);
    }
  }

  Future<void> deleteMovie(String id) async {
    try {
      await _ref.doc(id).delete();
    } catch (e) {
      UserSession.reportError('delete movie', e);
    }
  }

  /// Syncs a full list snapshot (matches `MoviesScreen.onMoviesChanged`).
  Future<void> syncMovies(List<MovieModel> nextMovies) async {
    final now = DateTime.now();
    final nextIds = nextMovies.map((m) => m.id).toSet();
    final toDelete = movies
        .where((m) => !nextIds.contains(m.id))
        .map((m) => _ref.doc(m.id))
        .toList();

    final ops = <void Function(WriteBatch)>[];
    for (int i = 0; i < nextMovies.length; i++) {
      final m = nextMovies[i].copyWith(order: i, updatedAt: now);
      ops.add((batch) => batch.set(_ref.doc(m.id), m.toFirestore()));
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
      UserSession.reportError('sync movies', e);
    }
  }
}
