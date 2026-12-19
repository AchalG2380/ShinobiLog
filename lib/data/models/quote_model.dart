import 'package:cloud_firestore/cloud_firestore.dart';

class QuoteModel {
  final String id;
  final String content;
  final String author;
  final String catalogue; // 'inspirational' | 'ceo' | 'wisdom' | 'anime'
  final DateTime? pinnedAt;

  QuoteModel({
    required this.id,
    required this.content,
    required this.author,
    this.catalogue = 'inspirational',
    this.pinnedAt,
  });

  factory QuoteModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return QuoteModel(
      id: doc.id,
      content: d['content'] ?? '',
      author: d['author'] ?? '',
      catalogue: d['catalogue'] ?? 'inspirational',
      pinnedAt: (d['pinnedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'content': content,
    'author': author,
    'catalogue': catalogue,
    'pinnedAt': pinnedAt != null ? Timestamp.fromDate(pinnedAt!) : null,
  };

  QuoteModel copyWith({DateTime? pinnedAt}) => QuoteModel(
    id: id,
    content: content,
    author: author,
    catalogue: catalogue,
    pinnedAt: pinnedAt ?? this.pinnedAt,
  );
}
