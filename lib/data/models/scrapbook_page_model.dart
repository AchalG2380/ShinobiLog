import 'package:cloud_firestore/cloud_firestore.dart';

class ScrapbookPageModel {
  final String id;
  final String title;
  final int textureIndex;
  final int order;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ScrapbookPageModel({
    required this.id,
    required this.title,
    this.textureIndex = 0,
    this.order = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ScrapbookPageModel.fromMap(String id, Map<String, dynamic> d) {
    final createdAt = (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    return ScrapbookPageModel(
      id: id,
      title: (d['title'] as String?) ?? 'PAGE',
      textureIndex: ((d['textureIndex'] as num?)?.toInt() ?? 0).clamp(0, 20),
      order: (d['order'] as num?)?.toInt() ?? 0,
      createdAt: createdAt,
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? createdAt,
    );
  }

  factory ScrapbookPageModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return ScrapbookPageModel.fromMap(doc.id, d);
  }

  Map<String, dynamic> toFirestore() => {
    'title': title,
    'textureIndex': textureIndex.clamp(0, 20),
    'order': order,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  ScrapbookPageModel copyWith({
    String? id,
    String? title,
    int? textureIndex,
    int? order,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ScrapbookPageModel(
      id: id ?? this.id,
      title: title ?? this.title,
      textureIndex: textureIndex ?? this.textureIndex,
      order: order ?? this.order,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
