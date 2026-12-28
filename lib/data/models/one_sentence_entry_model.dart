import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class OneSentenceEntryModel {
  final String dateKey; // yyyy-MM-dd (also used as Firestore doc ID)
  final DateTime date;
  final String sentence;
  final DateTime updatedAt;

  const OneSentenceEntryModel({
    required this.dateKey,
    required this.date,
    required this.sentence,
    required this.updatedAt,
  });

  static String dateKeyFor(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  static DateTime normalizeDate(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  factory OneSentenceEntryModel.fromMap(String docId, Map<String, dynamic> d) {
    final date = (d['date'] as Timestamp?)?.toDate() ?? DateTime.now();
    return OneSentenceEntryModel(
      dateKey: (d['dateKey'] as String?) ?? docId,
      date: normalizeDate(date),
      sentence: (d['sentence'] as String?) ?? '',
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? date,
    );
  }

  factory OneSentenceEntryModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return OneSentenceEntryModel.fromMap(doc.id, d);
  }

  Map<String, dynamic> toFirestore() => {
    'dateKey': dateKey,
    'date': Timestamp.fromDate(normalizeDate(date)),
    'sentence': sentence,
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  OneSentenceEntryModel copyWith({
    String? dateKey,
    DateTime? date,
    String? sentence,
    DateTime? updatedAt,
  }) {
    return OneSentenceEntryModel(
      dateKey: dateKey ?? this.dateKey,
      date: date ?? this.date,
      sentence: sentence ?? this.sentence,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
