import 'package:flutter_test/flutter_test.dart';
import 'package:shinobilog/core/notification_service.dart';
import 'package:shinobilog/data/models/journal_model.dart';
import 'package:shinobilog/data/models/reminder_model.dart';
import 'package:shinobilog/data/models/tracker_model.dart';
import 'package:shinobilog/models/task_log.dart';
import 'package:shinobilog/models/task_model.dart';

void main() {
  group('TaskModel.shouldShowToday', () {
    test('daily tasks always show today', () {
      final task = TaskModel(
        id: 't1',
        title: 'Drink water',
        type: 'counter',
        recurrence: 'daily',
        createdAt: DateTime(2025, 1, 1),
      );
      expect(task.shouldShowToday, isTrue);
    });

    test('once task with today dueDate shows today, past dueDate does not', () {
      final now = DateTime.now();
      final todayTask = TaskModel(
        id: 't2',
        title: 'Today task',
        type: 'checkbox',
        recurrence: 'once',
        createdAt: now,
        dueDate: now,
      );
      final pastTask = TaskModel(
        id: 't3',
        title: 'Old task',
        type: 'checkbox',
        recurrence: 'once',
        createdAt: now,
        dueDate: now.subtract(const Duration(days: 2)),
      );
      expect(todayTask.shouldShowToday, isTrue);
      expect(pastTask.shouldShowToday, isFalse);
    });

    test('weekly task matches current weekday', () {
      final now = DateTime.now();
      final sameWeekday = TaskModel(
        id: 't4',
        title: 'Weekly review',
        type: 'checkbox',
        recurrence: 'weekly',
        createdAt: now.subtract(const Duration(days: 7)),
      );
      final otherWeekday = TaskModel(
        id: 't5',
        title: 'Other day',
        type: 'checkbox',
        recurrence: 'weekly',
        createdAt: now.subtract(const Duration(days: 1)),
      );
      expect(sameWeekday.shouldShowToday, isTrue);
      expect(otherWeekday.shouldShowToday, isFalse);
    });

    test('monthly task created on 31st handles shorter months cleanly', () {
      final now = DateTime.now();
      final lastDayOfThisMonth = DateTime(now.year, now.month + 1, 0).day;
      final task = TaskModel(
        id: 't6',
        title: 'Monthly check',
        type: 'checkbox',
        recurrence: 'monthly',
        createdAt: DateTime(2025, 1, 31),
      );
      expect(task.shouldShowToday, now.day == lastDayOfThisMonth);
    });
  });

  group('Date key helpers', () {
    test('TaskLog.dateKey and JournalEntry.docIdFor produce zero-padded yyyy-MM-dd', () {
      final d = DateTime(2026, 3, 5);
      expect(TaskLog.dateKey(d), '2026-03-05');
      expect(JournalEntry.docIdFor(d), '2026-03-05');
    });
  });

  group('ReminderModel', () {
    test('daily recurring reminder advances past dateTime into the future', () {
      final past = DateTime.now().subtract(const Duration(days: 3, hours: 1));
      final r = ReminderModel(
        id: 'r1',
        title: 'Stand up',
        dateTime: past,
        recurrence: 'daily',
      );
      expect(r.isUpcoming, isTrue);
      expect(r.nextOccurrence.isAfter(DateTime.now()), isTrue);
    });

    test('completed one-time reminder is not upcoming', () {
      final future = DateTime.now().add(const Duration(hours: 2));
      final r = ReminderModel(
        id: 'r2',
        title: 'Call',
        dateTime: future,
        isCompleted: true,
      );
      expect(r.isUpcoming, isFalse);
    });
  });

  group('NotificationService.hashId', () {
    test('is deterministic, positive 31-bit, and separates namespaces', () {
      final a = NotificationService.hashId('task_abc');
      final b = NotificationService.hashId('task_abc');
      final c = NotificationService.hashId('abc');
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
      expect(a, greaterThanOrEqualTo(0));
      expect(a, lessThanOrEqualTo(0x7fffffff));
    });
  });

  group('TrackerColumn serialization', () {
    test('round-trips map fields cleanly', () {
      final col = TrackerColumn(
        id: 'c1',
        name: 'Problems solved',
        type: ColumnType.number,
        order: 2,
        showInSummary: true,
        autoSum: true,
      );
      final restored = TrackerColumn.fromMap(col.toMap());
      expect(restored.id, 'c1');
      expect(restored.name, 'Problems solved');
      expect(restored.type, ColumnType.number);
      expect(restored.order, 2);
      expect(restored.autoSum, isTrue);
    });
  });
}
