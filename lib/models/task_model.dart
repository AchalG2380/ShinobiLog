import 'package:cloud_firestore/cloud_firestore.dart';

class TaskModel {
  final String id;
  final String taskName;
  final String taskDescription;
  final bool isCompleted;
  final String taskFrequency;
  final String taskPriority;
  final DateTime taskDateTime;
  final String taskId;

  TaskModel({
    required this.id,
    required this.taskName,
    required this.taskDescription,
    required this.isCompleted,
    required this.taskFrequency,
    required this.taskPriority,
    required this.taskDateTime,
    required this.taskId,
  });

  factory TaskModel.fromMap(Map<String, dynamic> map) {
    return TaskModel(
      id: map['id'],
      taskName: map['taskName'],
      taskDescription: map['taskDescription'],
      isCompleted: map['isCompleted'],
      taskFrequency: map['taskFrequency'],
      taskPriority: map['taskPriority'],
      taskDateTime: map['taskDateTime'],
      taskId: map['taskId'],
    );
  }
}
