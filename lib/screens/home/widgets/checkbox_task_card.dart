import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/app_colors.dart';
import '../../../data/controllers/task_controller.dart';
import '../../../models/task_log.dart';
import '../../shared/ai_bottom_sheet.dart';

class CheckboxTaskCard extends StatelessWidget {
  final String taskId;
  final String title;

  const CheckboxTaskCard({
    super.key,
    required this.taskId,
    required this.title,
  });

  static const Color _cardColor = AppColors.card;
  static const Color _doneColor = AppColors.activeGreen;
  static const Color _borderColor = AppColors.primaryPurple;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<TaskController>();
    final today = DateTime.now();
    final task = controller.tasks.firstWhereOrNull((t) => t.id == taskId);

    return StreamBuilder<TaskLog?>(
      stream: controller.watchLog(taskId),
      builder: (context, snapshot) {
        final bool isDone = snapshot.data?.done ?? false;

        return GestureDetector(
          onTap: () => controller.toggleDone(taskId, today),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            margin: const EdgeInsets.symmetric(vertical: 5),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: isDone ? _doneColor.withValues(alpha: 0.3) : _cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDone ? _doneColor : _borderColor.withValues(alpha: 0.4),
                width: isDone ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                // Done indicator icon
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDone ? _doneColor : Colors.transparent,
                    border: Border.all(
                      color: isDone ? _doneColor : Colors.white38,
                      width: 2,
                    ),
                  ),
                  child: isDone
                      ? const Icon(Icons.check, color: Colors.white, size: 14)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: isDone ? Colors.white60 : Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          decoration: isDone
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                          decorationColor: Colors.white60,
                        ),
                      ),
                      // Task details (Description / Target dates / Reminders)
                      if (task != null && task.isTask) ...[
                        if (task.description != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            task.description!,
                            style: TextStyle(
                              color: isDone ? Colors.white30 : Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        if (task.dueDate != null || task.reminderTime != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              if (task.dueDate != null) ...[
                                Icon(Icons.calendar_today,
                                    color: isDone ? Colors.white30 : Colors.white38,
                                    size: 11),
                                const SizedBox(width: 4),
                                Text(
                                  '${task.dueDate!.day}/${task.dueDate!.month}/${task.dueDate!.year}',
                                  style: TextStyle(
                                    color: isDone ? Colors.white30 : Colors.white38,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              if (task.reminderTime != null) ...[
                                Icon(Icons.alarm,
                                    color: isDone ? Colors.white30 : Colors.orangeAccent,
                                    size: 11),
                                const SizedBox(width: 4),
                                Text(
                                  task.reminderTime!,
                                  style: TextStyle(
                                    color: isDone ? Colors.white30 : Colors.orangeAccent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ] else ...[
                        // Habit Streak display
                        StreamBuilder<int>(
                          stream: controller.watchStreak(taskId),
                          builder: (context, streakSnap) {
                            final streak = streakSnap.data ?? 0;
                            if (streak == 0) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Row(
                                children: [
                                  const Icon(Icons.local_fire_department,
                                      color: Colors.orange, size: 13),
                                  const SizedBox(width: 2),
                                  Text(
                                    '$streak day streak',
                                    style: const TextStyle(
                                      color: Colors.orangeAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                if (task != null && !task.isTask) ...[
                  IconButton(
                    icon: const Icon(Icons.auto_awesome, color: Colors.purpleAccent, size: 18),
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => AiBottomSheet(
                          pageContext: 'Habit: $title',
                          prefillPrompt:
                              "Analyze my consistency for the habit '$title' over the last 30 days and give me 3 actionable suggestions to improve my streak.",
                        ),
                      );
                    },
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(4),
                    tooltip: 'Analyze Habit',
                  ),
                  const SizedBox(width: 8),
                ],
                // Type badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isDone ? _doneColor : Colors.white10,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isDone ? 'Done ✓' : 'Tap to check',
                    style: TextStyle(
                      color: isDone ? Colors.white : Colors.white38,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
