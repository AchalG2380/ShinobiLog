import 'package:cloud_firestore/cloud_firestore.dart';

class PhotoDayMonthNoteModel {
  final String monthKey; // yyyy-MM (also used as Firestore doc ID)
  final int year;
  final int month;
  final String notes;
  final DateTime updatedAt;

  const PhotoDayMonthNoteModel({
    required this.monthKey,
    required this.year,
    required this.month,
    required this.notes,
    required this.updatedAt,
  });

  static String monthKeyFor(int year, int month) =>
      '$year-${month.toString().padLeft(2, '0')}';

  factory PhotoDayMonthNoteModel.fromMap(String docId, Map<String, dynamic> d) {
    final now = DateTime.now();
    return PhotoDayMonthNoteModel(
      monthKey: (d['monthKey'] as String?) ?? docId,
      year: (d['year'] as num?)?.toInt() ?? now.year,
      month: ((d['month'] as num?)?.toInt() ?? now.month).clamp(1, 12),
      notes: (d['notes'] as String?) ?? '',
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? now,
    );
  }

  factory PhotoDayMonthNoteModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return PhotoDayMonthNoteModel.fromMap(doc.id, d);
  }

  Map<String, dynamic> toFirestore() => {
    'monthKey': monthKey,
    'year': year,
    'month': month.clamp(1, 12),
    'notes': notes,
    'updatedAt': Timestamp.fromDate(updatedAt),
  };
}
