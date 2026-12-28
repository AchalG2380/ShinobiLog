import 'package:cloud_firestore/cloud_firestore.dart';

class MovieModel {
  final String id;
  final String title;
  final bool isWatched;
  final int frameColorValue;
  final int order;
  final DateTime createdAt;
  final DateTime updatedAt;

  const MovieModel({
    required this.id,
    required this.title,
    required this.isWatched,
    required this.frameColorValue,
    this.order = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  factory MovieModel.fromMap(String id, Map<String, dynamic> d) {
    final createdAt = (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    return MovieModel(
      id: id,
      title: (d['title'] as String?) ?? '',
      isWatched: (d['isWatched'] as bool?) ?? false,
      frameColorValue: (d['frameColorValue'] as num?)?.toInt() ?? 0xFFE5B85C,
      order: (d['order'] as num?)?.toInt() ?? 0,
      createdAt: createdAt,
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? createdAt,
    );
  }

  factory MovieModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return MovieModel.fromMap(doc.id, d);
  }

  Map<String, dynamic> toFirestore() => {
    'title': title,
    'isWatched': isWatched,
    'frameColorValue': frameColorValue,
    'order': order,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  MovieModel copyWith({
    String? id,
    String? title,
    bool? isWatched,
    int? frameColorValue,
    int? order,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MovieModel(
      id: id ?? this.id,
      title: title ?? this.title,
      isWatched: isWatched ?? this.isWatched,
      frameColorValue: frameColorValue ?? this.frameColorValue,
      order: order ?? this.order,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
