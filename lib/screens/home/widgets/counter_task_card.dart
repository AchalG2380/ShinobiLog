import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/app_colors.dart';
import '../../../core/app_strings.dart';
import '../../../data/controllers/task_controller.dart';
import '../../../models/task_log.dart';
import '../../shared/ai_bottom_sheet.dart';

class CounterTaskCard extends StatelessWidget {
  final String taskId;
  final String title;

  const CounterTaskCard({super.key, required this.taskId, required this.title});

  static const Color _cardColor = AppColors.card;
  static const Color _activeColor = AppColors.activePurple;
  static const Color _borderColor = AppColors.primaryPurple;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<TaskController>();
    final today = DateTime.now();

    return StreamBuilder<TaskLog?>(
      stream: controller.watchLog(taskId),
      builder: (context, snapshot) {
        final int count = snapshot.data?.count ?? 0;
        final bool hasProgress = count > 0;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: hasProgress
                ? _activeColor.withValues(alpha: 0.3)
                : _cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: hasProgress
                  ? _borderColor
                  : _borderColor.withValues(alpha: 0.4),
              width: hasProgress ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
                // Title
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // Increment button on tap
                  onTap: () => controller.incrementCount(taskId, today),
                  // Pop up controls on long press/hold
                  onLongPress: () {
                    Get.dialog(
                      Dialog(
                        backgroundColor: Colors.transparent,
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(37, 32, 91, 1),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color.fromRGBO(156, 93, 227, 0.6),
                              width: 1.5,
                            ),
                          ),
                          child: StreamBuilder<TaskLog?>(
                            stream: controller.watchLog(taskId),
                            builder: (context, snapshot) {
                              final int currentCount =
                                  snapshot.data?.count ?? 0;
                              final bool hasCurrentProgress = currentCount > 0;

                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    title,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      // Decrement button
                                      IconButton(
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                          color: Colors.white70,
                                          size: 32,
                                        ),
                                        onPressed: () => controller
                                            .decrementCount(taskId, today),
                                      ),
                                      // Count display
                                      GestureDetector(
                                        onTap: () {
                                          final textController =
                                              TextEditingController(
                                                text: '$currentCount',
                                              );
                                          showDialog(
                                            context: context,
                                            builder: (ctx) => AlertDialog(
                                              backgroundColor:
                                                  const Color.fromRGBO(
                                                    37,
                                                    32,
                                                    91,
                                                    1,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                              title: const Text(
                                                AppStrings.setCount,
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              content: TextField(
                                                controller: textController,
                                                keyboardType:
                                                    TextInputType.number,
                                                autofocus: true,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                ),
                                                decoration: const InputDecoration(
                                                  hintText: AppStrings.enterCount,
                                                  hintStyle: TextStyle(
                                                    color: Colors.white38,
                                                  ),
                                                  enabledBorder:
                                                      UnderlineInputBorder(
                                                        borderSide: BorderSide(
                                                          color: Colors.white30,
                                                        ),
                                                      ),
                                                  focusedBorder:
                                                      UnderlineInputBorder(
                                                        borderSide: BorderSide(
                                                          color: Color.fromRGBO(
                                                            156,
                                                            93,
                                                            227,
                                                            1,
                                                          ),
                                                        ),
                                                      ),
                                                ),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(ctx),
                                                  child: const Text(
                                                    AppStrings.cancel,
                                                    style: TextStyle(
                                                      color: Colors.white54,
                                                    ),
                                                  ),
                                                ),
                                                TextButton(
                                                  onPressed: () {
                                                    final val =
                                                        int.tryParse(
                                                          textController.text,
                                                        ) ??
                                                        0;
                                                    if (val >= 0) {
                                                      controller.updateCount(
                                                        taskId,
                                                        today,
                                                        val,
                                                      );
                                                    }
                                                    Navigator.pop(ctx);
                                                  },
                                                  child: const Text(
                                                    AppStrings.save,
                                                    style: TextStyle(
                                                      color: Color.fromRGBO(
                                                        156,
                                                        93,
                                                        227,
                                                        1,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                        child: Container(
                                          width: 64,
                                          height: 64,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: hasCurrentProgress
                                                ? _activeColor
                                                : Colors.white10,
                                            border: Border.all(
                                              color: hasCurrentProgress
                                                  ? _borderColor
                                                  : Colors.white12,
                                            ),
                                          ),
                                          child: Center(
                                            child: Text(
                                              '$currentCount',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 24,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      // Increment button (corrected to add_circle_outline)
                                      IconButton(
                                        icon: const Icon(
                                          Icons.add_circle_outline,
                                          color: Colors.white70,
                                          size: 32,
                                        ),
                                        onPressed: () => controller
                                            .incrementCount(taskId, today),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  TextButton(
                                    onPressed: () => Get.back(),
                                    child: const Text(
                                      'Done',
                                      style: TextStyle(color: Colors.white54),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    );
                  },
                  child: Container(
                    padding: EdgeInsets.all(5),
                    margin: EdgeInsets.all(5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            GestureDetector(
                              onTap: () {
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
                              child: const Icon(
                                Icons.auto_awesome,
                                color: Colors.purpleAccent,
                                size: 14,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          count == 0 ? 'Not started' : '$count completed',
                          style: TextStyle(
                            color: hasProgress
                                ? Colors.white60
                                : Colors.white38,
                            fontSize: 12,
                          ),
                        ),
                        StreamBuilder<int>(
                          stream: controller.watchStreak(taskId),
                          builder: (context, streakSnap) {
                            final streak = streakSnap.data ?? 0;
                            if (streak == 0) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 2, bottom: 4),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.local_fire_department,
                                    color: Colors.orange,
                                    size: 13,
                                  ),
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
                        // Count display
                        Container(
                          width: 52,
                          height: 52,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: hasProgress ? _activeColor : Colors.white10,
                            border: Border.all(
                              color: hasProgress
                                  ? _borderColor
                                  : Colors.white12,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '$count',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
      },
    );
  }
}
