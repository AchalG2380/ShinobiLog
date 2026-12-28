import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/media_storage_service.dart';
import '../../core/user_session.dart';
import '../models/vision_board_item_model.dart';

class VisionBoardController extends GetxController {
  static const Duration _transformDebounce = Duration(milliseconds: 300);

  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  final RxList<VisionBoardItemModel> items = <VisionBoardItemModel>[].obs;
  final RxInt themeIndex = 0.obs;
  final RxBool showDots = true.obs;
  final RxBool loading = true.obs;

  StreamSubscription? _itemsSub;
  StreamSubscription? _settingsSub;
  final Map<String, Timer> _updateTimers = {};

  late final String _uid;
  String get uid => _uid;

  CollectionReference get _itemsRef =>
      _db.collection('users').doc(_uid).collection('vision_board_items');
  DocumentReference get _settingsRef =>
      _db.collection('users').doc(_uid).collection('settings').doc('vision_board');

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    _listen();
  }

  @override
  void onClose() {
    _itemsSub?.cancel();
    _settingsSub?.cancel();
    for (final t in _updateTimers.values) {
      t.cancel();
    }
    _updateTimers.clear();
    super.onClose();
  }

  void _listen() {
    _itemsSub?.cancel();
    _itemsSub = _itemsRef.orderBy('zIndex').snapshots().listen(
      (snap) {
        items.assignAll(snap.docs.map(VisionBoardItemModel.fromFirestore));
        loading.value = false;
      },
      onError: (e) {
        debugPrint('Vision board listen error: $e');
        loading.value = false;
      },
    );

    _settingsSub?.cancel();
    _settingsSub = _settingsRef.snapshots().listen(
      (snap) {
        if (!snap.exists) return;
        final d = snap.data() as Map<String, dynamic>? ?? {};
        final settings = VisionBoardSettings.fromMap(d);
        themeIndex.value = settings.themeIndex;
        showDots.value = settings.showDots;
      },
      onError: (e) => debugPrint('Vision board settings error: $e'),
    );
  }

  Future<VisionBoardItemModel?> addItem({
    String? id,
    required VisionItemKind type,
    double x = 0.32,
    double y = 0.32,
    double scale = 1.0,
    double rotation = 0.0,
    String text = '',
    String? imageUrl,
    String? storagePath,
    int colorValue = 0xFFFFF3B0,
    String? iconKey,
  }) async {
    final docId = (id != null && id.isNotEmpty) ? id : _uuid.v4();
    final maxZ = items.isEmpty
        ? 0
        : items.map((e) => e.zIndex).reduce((a, b) => a > b ? a : b);
    final item = VisionBoardItemModel(
      id: docId,
      type: type,
      x: x,
      y: y,
      scale: scale,
      rotation: rotation,
      zIndex: maxZ + 1,
      text: text.length > 500 ? text.substring(0, 500) : text,
      imageUrl: imageUrl,
      storagePath: storagePath,
      colorValue: colorValue,
      iconKey: iconKey,
      updatedAt: DateTime.now(),
    );
    try {
      await _itemsRef.doc(docId).set(item.toFirestore());
      return item;
    } catch (e) {
      UserSession.reportError('add vision board item', e);
      return null;
    }
  }

  /// Uploads an image via [MediaStorageService] and creates a photo card item.
  Future<VisionBoardItemModel?> uploadItemPhoto({
    required Uint8List bytes,
    String text = '',
    double x = 0.32,
    double y = 0.32,
    int colorValue = 0xFFFFF3B0,
    String contentType = 'image/jpeg',
  }) async {
    final docId = _uuid.v4();
    final uploaded = await MediaStorageService.instance.uploadImage(
      uid: _uid,
      folder: 'vision_board',
      fileName: '$docId.jpg',
      bytes: bytes,
      contentType: contentType,
    );
    return addItem(
      id: docId,
      type: VisionItemKind.photo,
      x: x,
      y: y,
      text: text,
      imageUrl: uploaded.url,
      storagePath: uploaded.storagePath,
      colorValue: colorValue,
    );
  }

  /// Updates an item, optionally debounced for smooth drag/pinch/rotate gestures.
  void updateItem(VisionBoardItemModel item, {bool debounce = false}) {
    final updated = item.copyWith(updatedAt: DateTime.now());
    final idx = items.indexWhere((e) => e.id == updated.id);
    if (idx != -1) items[idx] = updated;

    _updateTimers.remove(updated.id)?.cancel();
    if (debounce) {
      _updateTimers[updated.id] = Timer(
        _transformDebounce,
        () => _persistItem(updated),
      );
    } else {
      _persistItem(updated);
    }
  }

  Future<void> _persistItem(VisionBoardItemModel item) async {
    _updateTimers.remove(item.id);
    try {
      await _itemsRef.doc(item.id).set(item.toFirestore());
    } catch (e) {
      UserSession.reportError('update vision board item', e);
    }
  }

  Future<void> bringToFront(String id) async {
    final idx = items.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final maxZ = items.map((e) => e.zIndex).reduce((a, b) => a > b ? a : b);
    final updated = items[idx].copyWith(zIndex: maxZ + 1, updatedAt: DateTime.now());
    try {
      await _itemsRef.doc(id).update({
        'zIndex': updated.zIndex,
        'updatedAt': Timestamp.fromDate(updated.updatedAt),
      });
    } catch (e) {
      UserSession.reportError('reorder vision board item', e);
    }
  }

  Future<void> deleteItem(String id) async {
    _updateTimers.remove(id)?.cancel();
    final idx = items.indexWhere((e) => e.id == id);
    final existing = idx != -1 ? items[idx] : null;
    try {
      if (existing?.storagePath != null && existing!.storagePath!.isNotEmpty) {
        await MediaStorageService.instance.deleteByPath(existing.storagePath!);
      }
      await _itemsRef.doc(id).delete();
    } catch (e) {
      UserSession.reportError('delete vision board item', e);
    }
  }

  Future<void> saveBoardSettings({
    required int themeIndex,
    required bool showDots,
  }) async {
    this.themeIndex.value = themeIndex;
    this.showDots.value = showDots;
    final settings = VisionBoardSettings(
      themeIndex: themeIndex,
      showDots: showDots,
      updatedAt: DateTime.now(),
    );
    try {
      await _settingsRef.set(settings.toFirestore());
    } catch (e) {
      UserSession.reportError('save vision board settings', e);
    }
  }

  /// Uploads an exported PNG wallpaper if cloud storage is configured.
  Future<UploadedMedia> saveExportedWallpaper(
    Uint8List pngBytes,
    String preset,
  ) async {
    final safePreset = preset.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final fileName = '${safePreset}_${DateTime.now().millisecondsSinceEpoch}.png';
    return MediaStorageService.instance.uploadImage(
      uid: _uid,
      folder: 'vision_board/exports',
      fileName: fileName,
      bytes: pngBytes,
      contentType: 'image/png',
    );
  }
}
