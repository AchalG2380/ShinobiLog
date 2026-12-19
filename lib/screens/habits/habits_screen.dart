import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/app_colors.dart';
import '../../core/app_strings.dart';
import '../../data/controllers/task_controller.dart';
import '../add_task/add_task_screen.dart';
import '../home/widgets/checkbox_task_card.dart';
import '../home/widgets/counter_task_card.dart';
import '../shared/ai_bottom_sheet.dart';
import '../stats/stats_screen.dart';

class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});

  static const Color _bgColor = AppColors.background;

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning 🌅';
    if (hour < 17) return 'Good afternoon ☀️';
    return 'Good evening 🌙';
  }

  String _formatDate() {
    final now = DateTime.now();
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return '${days[now.weekday - 1]}, ${now.day} ${months[now.month]}';
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<TaskController>();

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Obx(() {
          if (controller.loading.value) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }

          final todayTasks = controller.tasks
              .where((t) => t.shouldShowToday && t.showOnHome)
              .toList();
          final checkboxTasks = todayTasks
              .where((t) => t.type == 'checkbox')
              .toList();
          final counterTasks = todayTasks
              .where((t) => t.type == 'counter')
              .toList();

          // Sort completed checkbox tasks/habits to the bottom
          checkboxTasks.sort((a, b) {
            final aDone = controller.todayLogs[a.id]?.done ?? false;
            final bDone = controller.todayLogs[b.id]?.done ?? false;
            if (aDone && !bDone) return 1;
            if (!aDone && bDone) return -1;
            return 0;
          });

          // Sort counter tasks with progress to the bottom
          counterTasks.sort((a, b) {
            final aCount = controller.todayLogs[a.id]?.count ?? 0;
            final bCount = controller.todayLogs[b.id]?.count ?? 0;
            final aHasProgress = aCount > 0;
            final bHasProgress = bCount > 0;
            if (aHasProgress && !bHasProgress) return 1;
            if (!aHasProgress && bHasProgress) return -1;
            return 0;
          });

          return RefreshIndicator(
            onRefresh: () async => controller.tasks.refresh(),
            color: Colors.purple,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),

                  // ── Header ─────────────────────────────────────
                  _HabitsHeader(greeting: _getGreeting(), dateStr: _formatDate()),
                  const SizedBox(height: 16),

                  // ── AI Shortcut Chip ──────────────────────────
                  GestureDetector(
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const AiBottomSheet(
                          pageContext: 'Habits',
                          prefillPrompt:
                              'Analyze my habit consistency for the last 30 days and give me 3 actionable suggestions.',
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF5D13A3), Color(0xFF9C5DE3)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome, color: Colors.white, size: 14),
                          SizedBox(width: 6),
                          Text(
                            'Analyze Habits with AI',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Today's summary card ───────────────────────
                  _TodaySummaryCard(
                    total: todayTasks.length,
                    checkboxCount: checkboxTasks.length,
                    counterCount: counterTasks.length,
                    onAddTap: () => Get.to(() => const AddTaskScreen()),
                  ),
                  const SizedBox(height: 24),

                  if (todayTasks.isEmpty) ...[
                    _EmptyState(
                      onAddTap: () => Get.to(() => const AddTaskScreen()),
                    ),
                  ] else ...[
                    // ── Counter tasks ──────────────────────────
                    if (counterTasks.isNotEmpty) ...[
                      _SectionTitle(
                        title: AppStrings.sectionHabits,
                        icon: Icons.add_circle_outline,
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 160,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: counterTasks.length,
                          itemBuilder: (context, index) {
                            final t = counterTasks[index];
                            return Container(
                              width: 145,
                              margin: const EdgeInsets.only(right: 12),
                              child: CounterTaskCard(taskId: t.id, title: t.title),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // ── Checkbox tasks ─────────────────────────
                    if (checkboxTasks.isNotEmpty) ...[
                      _SectionTitle(
                        title: AppStrings.sectionTasks,
                        icon: Icons.check_circle_outline,
                      ),
                      const SizedBox(height: 8),
                      ...checkboxTasks.map(
                        (t) => CheckboxTaskCard(taskId: t.id, title: t.title),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ],

                  const SizedBox(height: 120), // Bottom nav clearance
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ─── Sub-widgets ─────────────────────────────────────────────────────────────

class _HabitsHeader extends StatelessWidget {
  final String greeting;
  final String dateStr;
  const _HabitsHeader({required this.greeting, required this.dateStr});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<TaskController>();

    return Row(
      children: [
        if (Navigator.canPop(context)) ...[
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            tooltip: 'Back',
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                dateStr,
                style: const TextStyle(color: Colors.white54, fontSize: 14),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => Get.to(() => const StatsScreen()),
          child: StreamBuilder<int>(
            stream: controller.watchMaxStreak(),
            builder: (context, snapshot) {
              final maxStreak = snapshot.data ?? 0;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(37, 32, 91, 1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department,
                      color: Colors.orange,
                      size: 24,
                    ),
                    if (maxStreak > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        '$maxStreak',
                        style: const TextStyle(
                          color: Colors.orangeAccent,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TodaySummaryCard extends StatelessWidget {
  final int total;
  final int checkboxCount;
  final int counterCount;
  final VoidCallback onAddTap;

  const _TodaySummaryCard({
    required this.total,
    required this.checkboxCount,
    required this.counterCount,
    required this.onAddTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color.fromRGBO(93, 19, 153, 1),
            Color.fromRGBO(58, 18, 144, 1),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color.fromRGBO(156, 93, 227, 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Today's Tasks",
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$total ${total == 1 ? 'task' : 'tasks'} scheduled',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _Chip(
                      icon: Icons.check_circle_outline,
                      label: '$checkboxCount Task',
                    ),
                    const SizedBox(width: 8),
                    _Chip(
                      icon: Icons.add_circle_outline,
                      label: '$counterCount Habit',
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onAddTap,
            icon: const Icon(Icons.add_circle, color: Colors.white, size: 40),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Chip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white12,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white70, size: 14),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionTitle({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Colors.white54, size: 18),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAddTap;
  const _EmptyState({required this.onAddTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 60),
          const Icon(Icons.spa_outlined, color: Colors.white24, size: 72),
          const SizedBox(height: 16),
          const Text(
            'No habits today',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Start tracking your habits to build\nconsistency day by day.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white38, fontSize: 14),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: onAddTap,
            icon: const Icon(Icons.add),
            label: const Text('Add your first habit'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color.fromRGBO(93, 19, 153, 1),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
