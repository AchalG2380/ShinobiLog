import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/app_colors.dart';
import '../../core/app_strings.dart';
import '../../data/controllers/task_controller.dart';
import '../../models/task_model.dart';
import '../widgets/app_widgets.dart';
import '../shared/ai_bottom_sheet.dart';
import 'widgets/task_bar_chart.dart';
import 'widgets/stats_widgets.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int _days = 7;

  static const Color _bgColor = AppColors.background;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<TaskController>();

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ────────────────────────────────────────────
              CustomScreenHeader(title: AppStrings.headerPerformance),
              const SizedBox(height: 10),

              // ── Summary cards ─────────────────────────────────────
              Obx(() {
                final total = controller.tasks
                    .where((t) => !t.isTask && t.shouldShowToday)
                    .length;
                return Row(
                  children: [
                    StatsCard(title: AppStrings.totalHabits, value: '$total'),
                    StatsCard(
                      title: AppStrings.period,
                      value: '${_days}d',
                    ),
                    StatsCard(
                      title: AppStrings.typeMix,
                      value:
                          '${controller.tasks.where((t) => !t.isTask && t.type == "checkbox").length}✓ '
                          '${controller.tasks.where((t) => !t.isTask && t.type == "counter").length}#',
                    ),
                  ],
                );
              }),

              const SizedBox(height: 14),

              // ── Period toggle ─────────────────────────────────────
              Row(
                children: [
                  _PeriodButton(
                    label: '7 Days',
                    selected: _days == 7,
                    onTap: () => setState(() => _days = 7),
                  ),
                  const SizedBox(width: 8),
                  _PeriodButton(
                    label: '30 Days',
                    selected: _days == 30,
                    onTap: () => setState(() => _days = 30),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // ── AI Insights Button ────────────────────────
              GestureDetector(
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => const AiBottomSheet(
                      pageContext: 'Stats & Habits Analysis',
                      prefillPrompt:
                          'Analyze my habit consistency for the last 30 days and give me 3 actionable suggestions.',
                    ),
                  );
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color.fromRGBO(93, 19, 153, 1),
                        Color.fromRGBO(156, 93, 227, 1),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white12),
                    boxShadow: const [
                      BoxShadow(
                        color: Color.fromRGBO(156, 93, 227, 0.15),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.auto_awesome, color: Colors.white, size: 24),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Generate AI Performance Report',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Let AI analyze your habit consistency & streaks',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.arrow_forward_ios, color: Colors.white70, size: 14),
                    ],
                  ),
                ),
              ),

              // ── Insights & Records Section ────────────────────────
              const Text(
                AppStrings.sectionInsights,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              FutureBuilder<Map<String, dynamic>>(
                future: controller.getStatsInsights(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Container(
                      height: 100,
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primaryPurple,
                          strokeWidth: 2,
                        ),
                      ),
                    );
                  }

                  final data = snapshot.data ?? {};
                  final bestDay = data['bestDay'] ?? 'No data';
                  final bestDayCount = data['bestDayCount'] ?? 0;
                  final totalCompletions = data['totalCompletions'] ?? 0;
                  final remainingToday = data['remainingToday'] ?? 0;
                  final doneToday = data['doneToday'] ?? 0;

                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.border,
                      ),
                    ),
                    child: Column(
                      children: [
                        _buildInsightRow(
                          icon: Icons.check_circle_outline,
                          iconColor: Colors.greenAccent,
                          title: AppStrings.todayProgress,
                          value: "$doneToday completed, $remainingToday remaining",
                        ),
                        const Divider(color: Colors.white10, height: 24),
                        _buildInsightRow(
                          icon: Icons.star_border_rounded,
                          iconColor: Colors.amberAccent,
                          title: AppStrings.allTimePeak,
                          value: bestDayCount > 0
                              ? "$bestDay ($bestDayCount completions)"
                              : "No completions logged yet",
                        ),
                        const Divider(color: Colors.white10, height: 24),
                        _buildInsightRow(
                          icon: Icons.bar_chart_rounded,
                          iconColor: Colors.blueAccent,
                          title: AppStrings.activityVolume,
                          value: "$totalCompletions ticks/reps completed",
                        ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 24),

              // ── Per-task charts ───────────────────────────────────
              const Text(
                AppStrings.sectionCharts,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Obx(() {
                if (controller.loading.value) {
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  );
                }

                final habits = controller.tasks.where((t) => !t.isTask).toList();

                if (habits.isEmpty) {
                  return const Center(
                    child: Text(
                      AppStrings.emptyStats,
                      style: TextStyle(color: Colors.white38),
                    ),
                  );
                }

                return Column(
                  children: habits.map((task) {
                    return _TaskChartCard(task: task, days: _days);
                  }).toList(),
                );
              }),
              const SizedBox(height: 100), // Bottom nav clearance
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInsightRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Period toggle button ────────────────────────────────────────────────────

class _PeriodButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PeriodButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? const Color.fromRGBO(93, 19, 153, 1)
              : const Color.fromRGBO(37, 32, 91, 1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? const Color.fromRGBO(156, 93, 227, 1)
                : Colors.white12,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white54,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

// ─── Chart card per task ─────────────────────────────────────────────────────

class _TaskChartCard extends StatelessWidget {
  final TaskModel task;
  final int days;
  const _TaskChartCard({required this.task, required this.days});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(37, 32, 91, 1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color.fromRGBO(156, 93, 227, 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                task.type == 'checkbox'
                    ? Icons.check_circle_outline
                    : Icons.add_circle_outline,
                color: Colors.white54,
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  task.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  task.recurrence,
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TaskBarChart(task: task, days: days),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$days days ago',
                style: const TextStyle(color: Colors.white24, fontSize: 11),
              ),
              const Text(
                'Today',
                style: TextStyle(color: Colors.white24, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
