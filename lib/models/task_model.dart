import 'package:cloud_firestore/cloud_firestore.dart';

class TaskModel {
  final String id;
  final String title;
  final String type; // 'checkbox' | 'counter'
  final String recurrence; // 'once' | 'daily' | 'weekly' | 'monthly'
  final DateTime createdAt;
  final bool showOnHome;
  final String? description;
  final DateTime? dueDate;
  final String? reminderTime;
  final bool isTask;

  TaskModel({
    required this.id,
    required this.title,
    required this.type,
    required this.recurrence,
    required this.createdAt,
    this.showOnHome = true,
    this.description,
    this.dueDate,
    this.reminderTime,
    this.isTask = false,
  });

  factory TaskModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    // Safely parse createdAt field, fallback to older taskDateTime, or default to now
    DateTime parsedCreatedAt;
    if (data['createdAt'] is Timestamp) {
      parsedCreatedAt = (data['createdAt'] as Timestamp).toDate();
    } else if (data['taskDateTime'] is Timestamp) {
      parsedCreatedAt = (data['taskDateTime'] as Timestamp).toDate();
    } else {
      parsedCreatedAt = DateTime.now();
    }

    DateTime? parsedDueDate;
    if (data['dueDate'] is Timestamp) {
      parsedDueDate = (data['dueDate'] as Timestamp).toDate();
    }

    return TaskModel(
      id: doc.id,
      title: data['title'] ?? data['taskName'] ?? '',
      type: data['type'] ?? 'checkbox',
      recurrence: data['recurrence'] ?? data['taskFrequency'] ?? 'daily',
      createdAt: parsedCreatedAt,
      showOnHome: data['showOnHome'] ?? true,
      description: data['description'],
      dueDate: parsedDueDate,
      reminderTime: data['reminderTime'],
      isTask: data['isTask'] ?? false,
    );
  }

  Map<String, dynamic> toFirestore() => {
    'title': title,
    'type': type,
    'recurrence': recurrence,
    'createdAt': Timestamp.fromDate(createdAt),
    'showOnHome': showOnHome,
    if (description != null) 'description': description,
    if (dueDate != null) 'dueDate': Timestamp.fromDate(dueDate!),
    if (reminderTime != null) 'reminderTime': reminderTime,
    'isTask': isTask,
  };

  TaskModel copyWith({
    String? title,
    String? type,
    String? recurrence,
    bool? showOnHome,
    String? description,
    DateTime? dueDate,
    String? reminderTime,
    bool? isTask,
  }) {
    return TaskModel(
      id: id,
      title: title ?? this.title,
      type: type ?? this.type,
      recurrence: recurrence ?? this.recurrence,
      createdAt: createdAt,
      showOnHome: showOnHome ?? this.showOnHome,
      description: description ?? this.description,
      dueDate: dueDate ?? this.dueDate,
      reminderTime: reminderTime ?? this.reminderTime,
      isTask: isTask ?? this.isTask,
    );
  }

  /// Returns true if this task should appear on the home screen today
  bool get shouldShowToday {
    final now = DateTime.now();

    // One-time tasks
    if (recurrence == 'once') {
      if (dueDate != null) {
        return dueDate!.year == now.year &&
            dueDate!.month == now.month &&
            dueDate!.day == now.day;
      }
      return true; // if no due date, show on the home page today
    }

    switch (recurrence) {
      case 'daily':
        return true;
      case 'weekly':
        // Show on same weekday as created
        return now.weekday == createdAt.weekday;
      case 'monthly': {
        // Clamp to the last day of the current month so habits created on
        // the 29th–31st still appear in shorter months (e.g. Feb, Apr, Jun).
        final lastDay = DateTime(now.year, now.month + 1, 0).day;
        final targetDay = createdAt.day > lastDay ? lastDay : createdAt.day;
        return now.day == targetDay;
      }
      default:
        return false;
    }
  }
}
