import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/user_session.dart';
import '../models/folder_model.dart';
import '../models/note_model.dart';

class NoteController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  RxList<FolderModel> folders = <FolderModel>[].obs;
  RxList<NoteModel> notes = <NoteModel>[].obs;
  // '__all__' = no folder filter (show all). '' = unfiled. Any other value = folder ID.
  static const String kAllFolders = '__all__';
  RxString selectedFolderId = kAllFolders.obs;
  RxBool loading = true.obs;
  RxString searchQuery = ''.obs;

  StreamSubscription? _foldersSub;
  StreamSubscription? _notesSub;

  late final String _uid;
  String get uid => _uid;

  CollectionReference get _foldersRef =>
      _db.collection('users').doc(_uid).collection('folders');
  CollectionReference get _notesRef =>
      _db.collection('users').doc(_uid).collection('notes');

  List<NoteModel> get filteredNotes {
    final q = searchQuery.value.trim().toLowerCase();
    final sel = selectedFolderId.value;

    // Build base list — always a plain copy to avoid mutating the RxList.
    final List<NoteModel> base;
    if (sel == kAllFolders) {
      // All notes
      base = List<NoteModel>.from(notes);
    } else if (sel.isEmpty) {
      // Unfiled notes only
      base = notes.where((n) => n.folderId.isEmpty).toList();
    } else {
      // Specific folder
      base = notes.where((n) => n.folderId == sel).toList();
    }

    final result = q.isEmpty
        ? base
        : base
            .where((n) =>
                n.title.toLowerCase().contains(q) ||
                n.body.toLowerCase().contains(q))
            .toList();

    result.sort((a, b) {
      if (a.isPinned && !b.isPinned) return -1;
      if (!a.isPinned && b.isPinned) return 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return result;
  }

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    _listenToFolders();
    _listenToNotes();
  }

  @override
  void onClose() {
    _foldersSub?.cancel();
    _notesSub?.cancel();
    super.onClose();
  }

  void _listenToFolders() {
    _foldersSub?.cancel();
    _foldersSub = _foldersRef.orderBy('createdAt').snapshots().listen((snap) {
      folders.assignAll(snap.docs.map((d) => FolderModel.fromFirestore(d)));
    }, onError: (e) => debugPrint('Folders listen error: $e'));
  }

  void _listenToNotes() {
    _notesSub?.cancel();
    _notesSub = _notesRef.orderBy('updatedAt', descending: true).snapshots().listen((snap) {
      notes.assignAll(snap.docs.map((d) => NoteModel.fromFirestore(d)));
      loading.value = false;
    }, onError: (e) {
      debugPrint('Notes listen error: $e');
      loading.value = false;
    });
  }

  // ── Folder CRUD ───────────────────────────────────────────────────────────

  Future<void> addFolder(String name, {int colorValue = 0xFF9C5DE3}) async {
    final id = _uuid.v4();
    final folder = FolderModel(
      id: id,
      name: name,
      colorValue: colorValue,
      createdAt: DateTime.now(),
    );
    try {
      await _foldersRef.doc(id).set(folder.toFirestore());
    } catch (e) {
      UserSession.reportError('create folder', e);
    }
  }

  Future<void> deleteFolder(String folderId) async {
    try {
      final snap = await _notesRef.where('folderId', isEqualTo: folderId).get();
      final refs = <DocumentReference>[
        _foldersRef.doc(folderId),
        ...snap.docs.map((d) => d.reference),
      ];
      for (var i = 0; i < refs.length; i += 450) {
        final batch = _db.batch();
        for (final ref in refs.skip(i).take(450)) {
          batch.delete(ref);
        }
        await batch.commit();
      }
      if (selectedFolderId.value == folderId) {
        selectedFolderId.value = kAllFolders;
      }
    } catch (e) {
      UserSession.reportError('delete folder', e);
    }
  }

  /// Deletes the folder but moves notes inside it to unfiled (folderId = '').
  /// Notes are preserved and appear in the "All" and "Unfiled" views.
  Future<void> deleteFolderOnly(String folderId) async {
    try {
      final snap = await _notesRef.where('folderId', isEqualTo: folderId).get();
      final firstBatch = _db.batch();
      firstBatch.delete(_foldersRef.doc(folderId));
      final firstChunk = snap.docs.take(449);
      for (final doc in firstChunk) {
        firstBatch.update(doc.reference, {
          'folderId': '',
          'updatedAt': Timestamp.fromDate(DateTime.now()),
        });
      }
      await firstBatch.commit();

      final remaining = snap.docs.skip(449).toList();
      for (var i = 0; i < remaining.length; i += 450) {
        final batch = _db.batch();
        for (final doc in remaining.skip(i).take(450)) {
          batch.update(doc.reference, {
            'folderId': '',
            'updatedAt': Timestamp.fromDate(DateTime.now()),
          });
        }
        await batch.commit();
      }
      if (selectedFolderId.value == folderId) {
        selectedFolderId.value = kAllFolders;
      }
    } catch (e) {
      UserSession.reportError('delete folder', e);
    }
  }

  // ── Note CRUD ─────────────────────────────────────────────────────────────

  Future<NoteModel> addNote({required String folderId, String title = 'Untitled'}) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    final note = NoteModel(
      id: id,
      title: title,
      body: '',
      folderId: folderId,
      createdAt: now,
      updatedAt: now,
    );
    try {
      await _notesRef.doc(id).set(note.toFirestore());
    } catch (e) {
      UserSession.reportError('create note', e);
    }
    return note;
  }

  Future<void> updateNote(NoteModel note) async {
    try {
      await _notesRef.doc(note.id).set(note.toFirestore(), SetOptions(merge: true));
    } catch (e) {
      UserSession.reportError('save note', e);
    }
  }

  Future<void> togglePin(NoteModel note) async {
    try {
      await _notesRef.doc(note.id).update({
        'isPinned': !note.isPinned,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      UserSession.reportError('pin note', e);
    }
  }

  Future<void> moveNote(String noteId, String newFolderId) async {
    try {
      await _notesRef.doc(noteId).update({
        'folderId': newFolderId,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      UserSession.reportError('move note', e);
    }
  }

  Future<void> deleteNote(String noteId) async {
    try {
      await _notesRef.doc(noteId).delete();
    } catch (e) {
      UserSession.reportError('delete note', e);
    }
  }

  Future<void> updateFolder(String folderId, String name, {int? colorValue}) async {
    final updates = <String, dynamic>{'name': name};
    if (colorValue != null) updates['colorValue'] = colorValue;
    try {
      await _foldersRef.doc(folderId).update(updates);
    } catch (e) {
      UserSession.reportError('update folder', e);
    }
  }
}
