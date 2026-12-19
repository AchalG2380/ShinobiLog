import 'package:cloud_firestore/cloud_firestore.dart';

class TrackerRow {
  final String id;
  final DateTime date;
  final Map<String, dynamic> values; // colId -> value
  final DateTime createdAt;

  // Revision-specific fields (nullable, only set for Revision trackers)
  final String? topic;
  final DateTime? firstLearnedDate;
  final DateTime? day3Due;
  final DateTime? day7Due;
  final DateTime? day21Due;
  final bool day3Done;
  final bool day7Done;
  final bool day21Done;
  final int? day3NotifId;
  final int? day7NotifId;
  final int? day21NotifId;

  TrackerRow({
    required this.id,
    required this.date,
    required this.values,
    required this.createdAt,
    this.topic,
    this.firstLearnedDate,
    this.day3Due,
    this.day7Due,
    this.day21Due,
    this.day3Done = false,
    this.day7Done = false,
    this.day21Done = false,
    this.day3NotifId,
    this.day7NotifId,
    this.day21NotifId,
  });

  factory TrackerRow.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return TrackerRow(
      id: doc.id,
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      values: (d['values'] as Map<String, dynamic>?) ?? {},
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      topic: d['topic'],
      firstLearnedDate: (d['firstLearnedDate'] as Timestamp?)?.toDate(),
      day3Due: (d['day3Due'] as Timestamp?)?.toDate(),
      day7Due: (d['day7Due'] as Timestamp?)?.toDate(),
      day21Due: (d['day21Due'] as Timestamp?)?.toDate(),
      day3Done: d['day3Done'] ?? false,
      day7Done: d['day7Done'] ?? false,
      day21Done: d['day21Done'] ?? false,
      day3NotifId: d['day3NotifId'],
      day7NotifId: d['day7NotifId'],
      day21NotifId: d['day21NotifId'],
    );
  }

  Map<String, dynamic> toFirestore() => {
        'date': Timestamp.fromDate(date),
        'values': values,
        'createdAt': Timestamp.fromDate(createdAt),
        if (topic != null) 'topic': topic,
        if (firstLearnedDate != null) 'firstLearnedDate': Timestamp.fromDate(firstLearnedDate!),
        if (day3Due != null) 'day3Due': Timestamp.fromDate(day3Due!),
        if (day7Due != null) 'day7Due': Timestamp.fromDate(day7Due!),
        if (day21Due != null) 'day21Due': Timestamp.fromDate(day21Due!),
        'day3Done': day3Done,
        'day7Done': day7Done,
        'day21Done': day21Done,
        if (day3NotifId != null) 'day3NotifId': day3NotifId,
        if (day7NotifId != null) 'day7NotifId': day7NotifId,
        if (day21NotifId != null) 'day21NotifId': day21NotifId,
      };
}
