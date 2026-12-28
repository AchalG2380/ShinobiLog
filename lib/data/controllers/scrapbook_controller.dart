import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/media_storage_service.dart';
import '../../core/user_session.dart';
import '../models/scrapbook_item_model.dart';
import '../models/scrapbook_page_model.dart';
import '../models/scrapbook_stroke_model.dart';

class ScrapbookController extends GetxController {
  static const int _batchLimit = 450;
  static const Duration _itemDebounce = Duration(milliseconds: 300);

  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  final RxList<ScrapbookPageModel> pages = <ScrapbookPageModel>[].obs;
  final RxString activePageId = ''.obs;
  final RxList<ScrapbookItemModel> activeItems = <ScrapbookItemModel>[].obs;
  final RxList<ScrapbookStrokeModel> activeStrokes = <ScrapbookStrokeModel>[].obs;
  final RxBool loading = true.obs;

  StreamSubscription? _pagesSub;
  StreamSubscription? _itemsSub;
  StreamSubscription? _strokesSub;
  final Map<String, Timer> _itemTimers = {};

  late final String _uid;
  String get uid => _uid;

  CollectionReference get _pagesRef =>
      _db.collection('users').doc(_uid).collection('scrapbook_pages');

  CollectionReference _itemsRefFor(String pageId) =>
      _pagesRef.doc(pageId).collection('items');

  CollectionReference _strokesRefFor(String pageId) =>
      _pagesRef.doc(pageId).collection('strokes');

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    _listenToPages();
  }

  @override
  void onClose() {
    _pagesSub?.cancel();
    _itemsSub?.cancel();
    _strokesSub?.cancel();
    for (final t in _itemTimers.values) {
      t.cancel();
    }
    _itemTimers.clear();
    super.onClose();
  }

  void _listenToPages() {
    _pagesSub?.cancel();
    _pagesSub = _pagesRef.orderBy('order').snapshots().listen(
      (snap) {
        final list = snap.docs.map(ScrapbookPageModel.fromFirestore).toList();
        pages.assignAll(list);
        loading.value = false;
        if (activePageId.value.isEmpty && list.isNotEmpty) {
          selectPage(list.first.id);
        } else if (activePageId.value.isNotEmpty &&
            !list.any((p) => p.id == activePageId.value)) {
          if (list.isNotEmpty) {
            selectPage(list.first.id);
          } else {
            _clearActivePageListeners();
          }
        }
      },
      onError: (e) {
        debugPrint('Scrapbook pages listen error: $e');
        loading.value = false;
      },
    );
  }

  void _clearActivePageListeners() {
    _itemsSub?.cancel();
    _strokesSub?.cancel();
    _itemsSub = null;
    _strokesSub = null;
    activePageId.value = '';
    activeItems.clear();
    activeStrokes.clear();
  }

  /// Attaches scoped listeners to only the active page's items and strokes.
  void selectPage(String pageId) {
    if (pageId == activePageId.value && _itemsSub != null) return;
    _itemsSub?.cancel();
    _strokesSub?.cancel();
    activePageId.value = pageId;

    _itemsSub = _itemsRefFor(pageId).orderBy('zIndex').snapshots().listen(
      (snap) => activeItems.assignAll(
        snap.docs.map(ScrapbookItemModel.fromFirestore),
      ),
      onError: (e) => debugPrint('Scrapbook items error [$pageId]: $e'),
    );

    _strokesSub = _strokesRefFor(pageId).orderBy('order').snapshots().listen(
      (snap) => activeStrokes.assignAll(
        snap.docs.map(ScrapbookStrokeModel.fromFirestore),
      ),
      onError: (e) => debugPrint('Scrapbook strokes error [$pageId]: $e'),
    );
  }

  // ── Page CRUD ─────────────────────────────────────────────────────────────

  Future<ScrapbookPageModel?> createPage({
    required String title,
    int textureIndex = 0,
  }) async {
    final now = DateTime.now();
    final id = _uuid.v4();
    final trimmed = title.trim();
    final page = ScrapbookPageModel(
      id: id,
      title: trimmed.isEmpty
          ? 'PAGE ${pages.length + 1}'
          : (trimmed.length > 120 ? trimmed.substring(0, 120) : trimmed),
      textureIndex: textureIndex,
      order: pages.length,
      createdAt: now,
      updatedAt: now,
    );
    try {
      await _pagesRef.doc(id).set(page.toFirestore());
      selectPage(id);
      return page;
    } catch (e) {
      UserSession.reportError('create scrapbook page', e);
      return null;
    }
  }

  Future<void> renamePage(String pageId, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    try {
      await _pagesRef.doc(pageId).update({
        'title': trimmed.length > 120 ? trimmed.substring(0, 120) : trimmed,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      UserSession.reportError('rename scrapbook page', e);
    }
  }

  Future<void> setPageTexture(String pageId, int textureIndex) async {
    try {
      await _pagesRef.doc(pageId).update({
        'textureIndex': textureIndex.clamp(0, 20),
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      UserSession.reportError('update scrapbook texture', e);
    }
  }

  Future<void> deletePage(String pageId) async {
    try {
      final itemsSnap = await _itemsRefFor(pageId).get();
      final strokesSnap = await _strokesRefFor(pageId).get();

      for (final doc in itemsSnap.docs) {
        final item = ScrapbookItemModel.fromFirestore(doc);
        if (item.storagePath != null && item.storagePath!.isNotEmpty) {
          await MediaStorageService.instance.deleteByPath(item.storagePath!);
        }
      }

      final refs = <DocumentReference>[
        ...itemsSnap.docs.map((d) => d.reference),
        ...strokesSnap.docs.map((d) => d.reference),
        _pagesRef.doc(pageId),
      ];

      for (int i = 0; i < refs.length; i += _batchLimit) {
        final batch = _db.batch();
        for (final ref in refs.skip(i).take(_batchLimit)) {
          batch.delete(ref);
        }
        await batch.commit();
      }
    } catch (e) {
      UserSession.reportError('delete scrapbook page', e);
    }
  }

  // ── Item CRUD ─────────────────────────────────────────────────────────────

  Future<ScrapbookItemModel?> addItem({
    required String pageId,
    String? id,
    required ScrapItemKind type,
    double x = 0.3,
    double y = 0.3,
    double scale = 1.0,
    double rotation = 0.0,
    String text = '',
    String? imageUrl,
    String? storagePath,
    int colorValue = 0xFFFFF3B0,
    String? iconKey,
  }) async {
    final docId = (id != null && id.isNotEmpty) ? id : _uuid.v4();
    final maxZ = (pageId == activePageId.value && activeItems.isNotEmpty)
        ? activeItems.map((e) => e.zIndex).reduce((a, b) => a > b ? a : b)
        : 0;
    final item = ScrapbookItemModel(
      id: docId,
      type: type,
      x: x,
      y: y,
      scale: scale,
      rotation: rotation,
      zIndex: maxZ + 1,
      text: text.length > 1000 ? text.substring(0, 1000) : text,
      imageUrl: imageUrl,
      storagePath: storagePath,
      colorValue: colorValue,
      iconKey: iconKey,
      updatedAt: DateTime.now(),
    );
    try {
      await _itemsRefFor(pageId).doc(docId).set(item.toFirestore());
      return item;
    } catch (e) {
      UserSession.reportError('add scrapbook item', e);
      return null;
    }
  }

  Future<ScrapbookItemModel?> uploadPhotoItem({
    required String pageId,
    required Uint8List bytes,
    String text = '',
    double x = 0.3,
    double y = 0.3,
    int colorValue = 0xFFE8D5B7,
    String contentType = 'image/jpeg',
  }) async {
    final docId = _uuid.v4();
    final uploaded = await MediaStorageService.instance.uploadImage(
      uid: _uid,
      folder: 'scrapbook/$pageId',
      fileName: '$docId.jpg',
      bytes: bytes,
      contentType: contentType,
    );
    return addItem(
      pageId: pageId,
      id: docId,
      type: ScrapItemKind.photo,
      x: x,
      y: y,
      text: text,
      imageUrl: uploaded.url,
      storagePath: uploaded.storagePath,
      colorValue: colorValue,
    );
  }

  void updateItem(
    String pageId,
    ScrapbookItemModel item, {
    bool debounce = false,
  }) {
    final updated = item.copyWith(updatedAt: DateTime.now());
    if (pageId == activePageId.value) {
      final idx = activeItems.indexWhere((e) => e.id == updated.id);
      if (idx != -1) activeItems[idx] = updated;
    }
    final timerKey = '${pageId}_${updated.id}';
    _itemTimers.remove(timerKey)?.cancel();
    if (debounce) {
      _itemTimers[timerKey] = Timer(
        _itemDebounce,
        () => _persistItem(pageId, timerKey, updated),
      );
    } else {
      _persistItem(pageId, timerKey, updated);
    }
  }

  Future<void> _persistItem(
    String pageId,
    String timerKey,
    ScrapbookItemModel item,
  ) async {
    _itemTimers.remove(timerKey);
    try {
      await _itemsRefFor(pageId).doc(item.id).set(item.toFirestore());
    } catch (e) {
      UserSession.reportError('update scrapbook item', e);
    }
  }

  Future<void> deleteItem(String pageId, String itemId) async {
    _itemTimers.remove('${pageId}_$itemId')?.cancel();
    ScrapbookItemModel? existing;
    if (pageId == activePageId.value) {
      final idx = activeItems.indexWhere((e) => e.id == itemId);
      if (idx != -1) existing = activeItems[idx];
    }
    try {
      if (existing?.storagePath != null && existing!.storagePath!.isNotEmpty) {
        await MediaStorageService.instance.deleteByPath(existing.storagePath!);
      }
      await _itemsRefFor(pageId).doc(itemId).delete();
    } catch (e) {
      UserSession.reportError('delete scrapbook item', e);
    }
  }

  // ── Stroke CRUD ───────────────────────────────────────────────────────────

  Future<void> addStroke({
    required String pageId,
    required List<NormalizedPoint> points,
    required int colorValue,
    required double strokeWidth,
  }) async {
    if (points.isEmpty) return;
    final id = _uuid.v4();
    final nextOrder = (pageId == activePageId.value && activeStrokes.isNotEmpty)
        ? activeStrokes.map((s) => s.order).reduce((a, b) => a > b ? a : b) + 1
        : 0;
    final stroke = ScrapbookStrokeModel(
      id: id,
      points: points,
      colorValue: colorValue,
      strokeWidth: strokeWidth,
      order: nextOrder,
      createdAt: DateTime.now(),
    );
    try {
      await _strokesRefFor(pageId).doc(id).set(stroke.toFirestore());
    } catch (e) {
      UserSession.reportError('save scrapbook stroke', e);
    }
  }

  Future<void> undoLastStroke(String pageId) async {
    try {
      if (pageId == activePageId.value && activeStrokes.isNotEmpty) {
        await _strokesRefFor(pageId).doc(activeStrokes.last.id).delete();
        return;
      }
      final snap = await _strokesRefFor(pageId)
          .orderBy('order', descending: true)
          .limit(1)
          .get();
      if (snap.docs.isNotEmpty) {
        await snap.docs.first.reference.delete();
      }
    } catch (e) {
      UserSession.reportError('undo scrapbook stroke', e);
    }
  }

  Future<void> clearStrokes(String pageId) async {
    try {
      final snap = await _strokesRefFor(pageId).get();
      for (int i = 0; i < snap.docs.length; i += _batchLimit) {
        final batch = _db.batch();
        for (final doc in snap.docs.skip(i).take(_batchLimit)) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (e) {
      UserSession.reportError('clear scrapbook strokes', e);
    }
  }
}
