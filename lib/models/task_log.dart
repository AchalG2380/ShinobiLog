import 'package:cloud_firestore/cloud_firestore.dart';

class TaskLog {
  final String taskId;
  final DateTime date;
  int count; // counter tasks: how many done today
  bool done; // checkbox tasks: true/false

  TaskLog({
    required this.taskId,
    required this.date,
    this.count = 0,
    this.done = false,
  });

  /// Unique Firestore doc ID — guarantees one log per task per day
  String get docId =>
      '${taskId}_${date.year}-${date.month}-${date.day}';

  factory TaskLog.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    
    DateTime parsedDate;
    if (data['date'] is Timestamp) {
      parsedDate = (data['date'] as Timestamp).toDate();
    } else {
      parsedDate = DateTime.now();
    }

    return TaskLog(
      taskId: data['taskId'] ?? '',
      date: parsedDate,
      count: data['count'] ?? 0,
      done: data['done'] ?? false,
    );
  }

  Map<String, dynamic> toFirestore() => {
    'taskId': taskId,
    'date': Timestamp.fromDate(date),
    'count': count,
    'done': done,
  };
}
