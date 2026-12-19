import 'package:cloud_firestore/cloud_firestore.dart';

class JournalEntry {
  final String id;
  final String title;
  final String body;
  final String? mood; // emoji string e.g. '😊'
  final DateTime date;
  final DateTime createdAt;
  final DateTime updatedAt;

  JournalEntry({
    required this.id,
    required this.title,
    required this.body,
    this.mood,
    required this.date,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Firestore doc id is yyyy-MM-dd
  static String docIdFor(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  factory JournalEntry.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return JournalEntry(
      id: doc.id,
      title: d['title'] ?? '',
      body: d['body'] ?? '',
      mood: d['mood'],
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'title': title,
    'body': body,
    'mood': mood,
    'date': Timestamp.fromDate(date),
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  JournalEntry copyWith({
    String? title,
    String? body,
    String? mood,
    DateTime? updatedAt,
  }) => JournalEntry(
    id: id,
    title: title ?? this.title,
    body: body ?? this.body,
    mood: mood ?? this.mood,
    date: date,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );
}

class MoneyTransaction {
  final String id;
  final double amount;
  final String type; // 'income' | 'expense' | 'investment'
  final String category;
  final String note;
  final DateTime date;

  MoneyTransaction({
    required this.id,
    required this.amount,
    required this.type,
    required this.category,
    required this.note,
    required this.date,
  });

  factory MoneyTransaction.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return MoneyTransaction(
      id: doc.id,
      amount: (d['amount'] as num?)?.toDouble() ?? 0,
      type: d['type'] ?? 'expense',
      category: d['category'] ?? '',
      note: d['note'] ?? '',
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'amount': amount,
    'type': type,
    'category': category,
    'note': note,
    'date': Timestamp.fromDate(date),
  };
}
