import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../core/user_session.dart';
import '../models/bingo_board_model.dart';

class BingoController extends GetxController {
  final _db = FirebaseFirestore.instance;

  /// Reactive maps keyed by periodKey (`'2026'` or `'2026-12'`).
  final RxMap<String, BingoBoardModel> yearlyBoards =
      <String, BingoBoardModel>{}.obs;
  final RxMap<String, BingoBoardModel> monthlyBoards =
      <String, BingoBoardModel>{}.obs;
  final RxBool loading = false.obs;

  final Map<String, StreamSubscription> _boardSubs = {};
  late final String _uid;
  String get uid => _uid;

  CollectionReference get _ref =>
      _db.collection('users').doc(_uid).collection('bingo_boards');

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    final now = DateTime.now();
    watchBoard(BingoBoardModel.kindYear, BingoBoardModel.yearKeyFor(now.year));
    watchBoard(BingoBoardModel.kindMonth, BingoBoardModel.monthKeyFor(now));
  }

  @override
  void onClose() {
    for (final sub in _boardSubs.values) {
      sub.cancel();
    }
    _boardSubs.clear();
    super.onClose();
  }

  /// Starts a live listener for a specific board if not already active.
  void watchBoard(String kind, String periodKey) {
    final docId = BingoBoardModel.docIdFor(kind, periodKey);
    if (_boardSubs.containsKey(docId)) return;

    loading.value = true;
    _boardSubs[docId] = _ref.doc(docId).snapshots().listen(
      (snap) {
        final board = snap.exists
            ? BingoBoardModel.fromFirestore(snap)
            : BingoBoardModel(
                id: docId,
                kind: kind,
                periodKey: periodKey,
                cells: BingoBoardModel.emptyCells(),
              );
        if (kind == BingoBoardModel.kindYear) {
          yearlyBoards[periodKey] = board;
        } else {
          monthlyBoards[periodKey] = board;
        }
        loading.value = false;
      },
      onError: (e) {
        debugPrint('Bingo board listen error [$docId]: $e');
        loading.value = false;
      },
    );
  }

  BingoBoardModel getBoard(String kind, String periodKey) {
    final existing = kind == BingoBoardModel.kindYear
        ? yearlyBoards[periodKey]
        : monthlyBoards[periodKey];
    return existing ??
        BingoBoardModel(
          id: BingoBoardModel.docIdFor(kind, periodKey),
          kind: kind,
          periodKey: periodKey,
          cells: BingoBoardModel.emptyCells(),
        );
  }

  int countBingos(List<BingoCellModel> cells) => BingoBoardModel(
    id: '_',
    kind: BingoBoardModel.kindYear,
    periodKey: '_',
    cells: cells,
  ).completedBingos;

  Future<void> saveBoard({
    required String kind,
    required String periodKey,
    required List<BingoCellModel> cells,
  }) async {
    final docId = BingoBoardModel.docIdFor(kind, periodKey);
    final board = BingoBoardModel(
      id: docId,
      kind: kind,
      periodKey: periodKey,
      cells: BingoBoardModel.normalizeCells(cells),
      updatedAt: DateTime.now(),
    );
    if (kind == BingoBoardModel.kindYear) {
      yearlyBoards[periodKey] = board;
    } else {
      monthlyBoards[periodKey] = board;
    }
    try {
      await _ref.doc(docId).set(board.toFirestore());
    } catch (e) {
      UserSession.reportError('save bingo board', e);
    }
  }

  Future<void> updateCell({
    required String kind,
    required String periodKey,
    required int index,
    required String text,
    required bool isStarred,
  }) async {
    if (index < 0 || index >= BingoBoardModel.cellCount) return;
    final board = getBoard(kind, periodKey);
    final updated = List<BingoCellModel>.from(board.cells);
    final trimmed = text.trim();
    updated[index] = BingoCellModel(
      text: trimmed,
      isStarred: trimmed.isEmpty ? false : isStarred,
    );
    await saveBoard(kind: kind, periodKey: periodKey, cells: updated);
  }

  Future<void> toggleStar({
    required String kind,
    required String periodKey,
    required int index,
  }) async {
    if (index < 0 || index >= BingoBoardModel.cellCount) return;
    final board = getBoard(kind, periodKey);
    final cell = board.cells[index];
    if (cell.text.trim().isEmpty) return;
    await updateCell(
      kind: kind,
      periodKey: periodKey,
      index: index,
      text: cell.text,
      isStarred: !cell.isStarred,
    );
  }
}
