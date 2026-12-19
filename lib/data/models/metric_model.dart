import 'package:cloud_firestore/cloud_firestore.dart';

class BodyMetric {
  final String id;
  final double weight; // kg
  final double? height; // cm, optional
  final DateTime date;
  final String? note;

  BodyMetric({
    required this.id,
    required this.weight,
    this.height,
    required this.date,
    this.note,
  });

  factory BodyMetric.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return BodyMetric(
      id: doc.id,
      weight: (d['weight'] as num?)?.toDouble() ?? 0,
      height: (d['height'] as num?)?.toDouble(),
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      note: d['note'],
    );
  }

  Map<String, dynamic> toFirestore() => {
    'weight': weight,
    'height': height,
    'date': Timestamp.fromDate(date),
    'note': note,
  };
}
