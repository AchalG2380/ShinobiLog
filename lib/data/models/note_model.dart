import 'package:cloud_firestore/cloud_firestore.dart';

class NoteModel {
  final String id;
  final String title;
  final String body; // plain text (or JSON for quill delta)
  final String folderId;
  final bool isPinned;
  final DateTime createdAt;
  final DateTime updatedAt;

  NoteModel({
    required this.id,
    required this.title,
    required this.body,
    required this.folderId,
    this.isPinned = false,
    required this.createdAt,
    required this.updatedAt,
  });

  factory NoteModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return NoteModel(
      id: doc.id,
      title: d['title'] ?? '',
      body: d['body'] ?? '',
      folderId: d['folderId'] ?? '',
      isPinned: d['isPinned'] ?? false,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'title': title,
    'body': body,
    'folderId': folderId,
    'isPinned': isPinned,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  NoteModel copyWith({
    String? title,
    String? body,
    String? folderId,
    bool? isPinned,
    DateTime? updatedAt,
  }) => NoteModel(
    id: id,
    title: title ?? this.title,
    body: body ?? this.body,
    folderId: folderId ?? this.folderId,
    isPinned: isPinned ?? this.isPinned,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  String get previewText {
    if (body.isEmpty) return 'No content';
    final clean = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return clean.length > 100 ? '${clean.substring(0, 100)}...' : clean;
  }
}
