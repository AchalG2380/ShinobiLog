import 'package:cloud_firestore/cloud_firestore.dart';

class ReminderModel {
  final String id;
  final String title;
  final DateTime dateTime;
  bool isCompleted;
  final String? recurrence; // null = one-time | 'daily' | 'weekly'

  ReminderModel({
    required this.id,
    required this.title,
    required this.dateTime,
    this.isCompleted = false,
    this.recurrence,
  });

  factory ReminderModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return ReminderModel(
      id: doc.id,
      title: d['title'] ?? '',
      dateTime: (d['dateTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isCompleted: d['isCompleted'] ?? false,
      recurrence: d['recurrence'],
    );
  }

  Map<String, dynamic> toFirestore() => {
    'title': title,
    'dateTime': Timestamp.fromDate(dateTime),
    'isCompleted': isCompleted,
    'recurrence': recurrence,
  };

  /// Returns the next future occurrence for recurring reminders, or [dateTime]
  /// for one-time reminders.
  DateTime get nextOccurrence {
    final now = DateTime.now();
    var target = dateTime;
    if (recurrence == 'daily') {
      while (!target.isAfter(now)) {
        target = target.add(const Duration(days: 1));
      }
    } else if (recurrence == 'weekly') {
      while (!target.isAfter(now)) {
        target = target.add(const Duration(days: 7));
      }
    }
    return target;
  }

  bool get isUpcoming {
    if (isCompleted) return false;
    if (recurrence == 'daily' || recurrence == 'weekly') return true;
    return dateTime.isAfter(DateTime.now());
  }

  String get recurrenceLabel {
    switch (recurrence) {
      case 'daily': return 'Daily';
      case 'weekly': return 'Weekly';
      default: return 'One-time';
    }
  }
}
