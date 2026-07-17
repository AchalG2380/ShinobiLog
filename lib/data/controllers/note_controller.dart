import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/auth_service.dart';
import '../models/folder_model.dart';
import '../models/note_model.dart';

class NoteController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _uuid = const Uuid();

  RxList<FolderModel> folders = <FolderModel>[].obs;
  RxList<NoteModel> notes = <NoteModel>[].obs;
  // '__all__' = no folder filter (show all). '' = unfiled. Any other value = folder ID.
  static const String kAllFolders = '__all__';
  RxString selectedFolderId = kAllFolders.obs;
  RxBool loading = true.obs;
  RxString searchQuery = ''.obs;


  String get uid {
    if (AuthService.isLocalGuest.value) return 'guest_user';
    return _auth.currentUser?.uid ?? 'guest_user';
  }

  CollectionReference get _foldersRef =>
      _db.collection('users').doc(uid).collection('folders');
  CollectionReference get _notesRef =>
      _db.collection('users').doc(uid).collection('notes');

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

    if (q.isEmpty) {
      base.sort((a, b) {
        if (a.isPinned && !b.isPinned) return -1;
        if (!a.isPinned && b.isPinned) return 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });
      return base;
    }
    return base
        .where((n) =>
            n.title.toLowerCase().contains(q) ||
            n.body.toLowerCase().contains(q))
        .toList();
  }

  @override
  void onInit() {
    super.onInit();
    _listenToFolders();
    _listenToNotes();
  }

  void _listenToFolders() {
    _foldersRef.orderBy('createdAt').snapshots().listen((snap) {
      folders.assignAll(snap.docs.map((d) => FolderModel.fromFirestore(d)));
    }, onError: (e) => debugPrint('Folders listen error: $e'));
  }

  void _listenToNotes() {
    _notesRef.orderBy('updatedAt', descending: true).snapshots().listen((snap) {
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
    await _foldersRef.doc(id).set(folder.toFirestore());
  }

  Future<void> deleteFolder(String folderId) async {
    // Delete folder and all notes inside it
    await _foldersRef.doc(folderId).delete();
    final notesInFolder = notes.where((n) => n.folderId == folderId);
    for (final n in notesInFolder) {
      await _notesRef.doc(n.id).delete();
    }
    if (selectedFolderId.value == folderId) {
      selectedFolderId.value = kAllFolders;
    }
  }

  /// Deletes the folder but moves notes inside it to unfiled (folderId = '').
  /// Notes are preserved and appear in the "All" and "Unfiled" views.
  Future<void> deleteFolderOnly(String folderId) async {
    await _foldersRef.doc(folderId).delete();
    final notesInFolder = List<NoteModel>.from(
      notes.where((n) => n.folderId == folderId),
    );
    for (final n in notesInFolder) {
      await _notesRef.doc(n.id).update({'folderId': ''});
    }
    if (selectedFolderId.value == folderId) {
      selectedFolderId.value = kAllFolders;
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
    await _notesRef.doc(id).set(note.toFirestore());
    return note;
  }

  Future<void> updateNote(NoteModel note) async {
    // Use set(merge: true) instead of update() to handle the case where
    // the note was just created and may not yet exist in the local cache.
    await _notesRef.doc(note.id).set(note.toFirestore(), SetOptions(merge: true));
  }

  Future<void> togglePin(NoteModel note) async {
    await _notesRef.doc(note.id).update({'isPinned': !note.isPinned});
  }

  Future<void> moveNote(String noteId, String newFolderId) async {
    await _notesRef.doc(noteId).update({'folderId': newFolderId});
  }

  Future<void> deleteNote(String noteId) async {
    await _notesRef.doc(noteId).delete();
  }

  Future<void> updateFolder(String folderId, String name, {int? colorValue}) async {
    final updates = <String, dynamic>{'name': name};
    if (colorValue != null) updates['colorValue'] = colorValue;
    await _foldersRef.doc(folderId).update(updates);
  }
}
