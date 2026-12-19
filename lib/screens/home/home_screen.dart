import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/app_colors.dart';
import '../../data/controllers/home_controller.dart';
import '../../data/controllers/quote_controller.dart';
import '../../data/controllers/reminder_controller.dart';
import '../../data/controllers/task_controller.dart';
import '../../data/controllers/news_controller.dart';
import '../../data/controllers/note_controller.dart';
import '../../data/models/reminder_model.dart';
import '../../data/models/news_item.dart';
import '../../data/controllers/tracker_controller.dart';
import '../../data/models/tracker_model.dart';
import '../../data/models/tracker_row_model.dart';
import '../widgets/app_widgets.dart';
import '../habits/habits_screen.dart';
import '../motivation/motivation_screen.dart';
import '../notes/note_editor.dart';
import '../notes/notes_screen.dart';
import '../reminders/reminders_screen.dart';
import '../settings/settings_screen.dart';
import '../trackers/trackers_list_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final homeCtrl = Get.find<HomeController>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Obx(() {
          if (homeCtrl.loading.value) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: CustomScreenHeader(title: 'ShinobiLog'),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primaryPurple,
                  backgroundColor: AppColors.card,
                  onRefresh: () async {
                    await Future.wait([
                      Get.find<NewsController>().refresh(force: true),
                      Get.find<QuoteController>().fetchNewQuote(),
                    ]);
                  },
                  child: ReorderableListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    onReorder: (oldIndex, newIndex) {
                      final newOrder = List<String>.from(homeCtrl.widgetOrder);
                      if (newIndex > oldIndex) newIndex -= 1;
                      final item = newOrder.removeAt(oldIndex);
                      newOrder.insert(newIndex, item);
                      homeCtrl.saveOrder(newOrder);
                    },
                    children: homeCtrl.widgetOrder
                        .map((key) => _buildDashboardWidget(key))
                        .toList(),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildDashboardWidget(String key) {
    switch (key) {
      case 'motivation':
        return _MotivationWidget(key: ValueKey(key));
      case 'reminders':
        return _RemindersWidget(key: ValueKey(key));
      case 'tasks':
        return _TasksWidget(key: ValueKey(key));
      case 'notes':
        return _NotesWidget(key: ValueKey(key));
      case 'news':
        return _NewsWidget(key: ValueKey(key));
      case 'trackers':
        return _TrackersWidget(key: ValueKey(key));
      default:
        return SizedBox(key: ValueKey(key));
    }
  }
}

// ── Dashboard card shell ──────────────────────────────────────────────────────

class _DashboardCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final Widget child;
  final VoidCallback? onTap;

  const _DashboardCard({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.child,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: iconColor, size: 20),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                const Icon(
                  Icons.drag_indicator_rounded,
                  color: Colors.white24,
                  size: 20,
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

// ── Live home widgets ─────────────────────────────────────────────────────────

class _MotivationWidget extends StatelessWidget {
  const _MotivationWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<QuoteController>();
    return Obx(() {
      final q = ctrl.currentQuote.value;
      return _DashboardCard(
        title: 'Daily Motivation',
        icon: Icons.lightbulb_outline_rounded,
        iconColor: Colors.amberAccent,
        onTap: () => Get.to(() => const MotivationScreen()),
        child: Text(
          q != null
              ? '"${q.content}"\n— ${q.author}'
              : 'Loading quote...',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            fontStyle: FontStyle.italic,
            height: 1.4,
          ),
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
      );
    });
  }
}

class _RemindersWidget extends StatelessWidget {
  const _RemindersWidget({super.key});

  String _formatDateTime(DateTime dt) {
    const months = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month]}  $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ReminderController>();
    return Obx(() {
      final upcoming = ctrl.upcomingReminders.take(2).toList();
      return _DashboardCard(
        title: 'Upcoming Reminders',
        icon: Icons.alarm_rounded,
        iconColor: Colors.purpleAccent,
        onTap: () => Get.to(() => const RemindersScreen()),
        child: upcoming.isEmpty
            ? const Text(
                'No upcoming reminders.',
                style: TextStyle(color: Colors.white38, fontSize: 13),
              )
            : Column(
                children: upcoming
                    .map((r) => _ReminderRow(reminder: r, fmt: _formatDateTime))
                    .toList(),
              ),
      );
    });
  }
}

class _ReminderRow extends StatelessWidget {
  final ReminderModel reminder;
  final String Function(DateTime) fmt;
  const _ReminderRow({required this.reminder, required this.fmt});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          const Icon(Icons.circle, color: Colors.purpleAccent, size: 7),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              reminder.title,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            fmt(reminder.dateTime),
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _TasksWidget extends StatelessWidget {
  const _TasksWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<TaskController>();
    return Obx(() {
      final today = ctrl.tasks.where((t) => t.shouldShowToday && t.showOnHome).toList();
      return _DashboardCard(
        title: "Today's Focus",
        icon: Icons.checklist_rounded,
        iconColor: Colors.greenAccent,
        onTap: () => Get.to(() => const HabitsScreen()),
        child: today.isEmpty
            ? const Text(
                'No tasks scheduled for today.',
                style: TextStyle(color: Colors.white38, fontSize: 13),
              )
            : Column(
                children: today.take(4).map((t) {
                  final log = ctrl.todayLogs[t.id];
                  final done = log?.done == true ||
                      (t.type == 'counter' && (log?.count ?? 0) > 0);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      children: [
                        Icon(
                          done ? Icons.check_circle : Icons.radio_button_unchecked,
                          color: done ? AppColors.activePurple : Colors.white30,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            t.title,
                            style: TextStyle(
                              color: done ? Colors.white38 : Colors.white70,
                              decoration: done ? TextDecoration.lineThrough : null,
                              fontSize: 13,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
      );
    });
  }
}

class _NotesWidget extends StatelessWidget {
  const _NotesWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<NoteController>();
    return Obx(() {
      final recent = List.of(ctrl.notes)
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      final shown = recent.take(3).toList();

      return _DashboardCard(
        title: 'Recent Notes',
        icon: Icons.note_alt_outlined,
        iconColor: Colors.blueAccent,
        onTap: () => Get.to(() => const NotesScreen()),
        child: shown.isEmpty
            ? const Text(
                'No notes yet. Tap to start writing in your folders.',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              )
            : Column(
                children: shown.map((note) {
                  final folder = ctrl.folders
                      .firstWhereOrNull((f) => f.id == note.folderId);
                  final folderColor =
                      folder != null ? Color(folder.colorValue) : null;
                  final badgeTextColor = folderColor != null
                      ? (ThemeData.estimateBrightnessForColor(folderColor) ==
                              Brightness.dark
                          ? Colors.white
                          : const Color(0xFF14122B))
                      : Colors.white;

                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () =>
                        Get.to(() => NoteEditor(note: note, controller: ctrl)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Container(
                            width: 4,
                            height: 20,
                            decoration: BoxDecoration(
                              color: folderColor ?? Colors.white24,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              note.title.isEmpty ? 'Untitled' : note.title,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (folder != null && folderColor != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: folderColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                folder.name,
                                style: TextStyle(
                                  color: badgeTextColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
      );
    });
  }
}

class _NewsWidget extends StatelessWidget {
  const _NewsWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<NewsController>();
    return Obx(() {
      final items = ctrl.headlines.take(3).toList();
      return _DashboardCard(
        title: 'News Brief',
        icon: Icons.newspaper_rounded,
        iconColor: Colors.orangeAccent,
        onTap: () => Get.to(() => const SettingsScreen()),
        child: ctrl.isLoading.value
            ? const Text(
                'Loading headlines...',
                style: TextStyle(color: Colors.white38, fontSize: 13),
              )
            : items.isEmpty
                ? const Text(
                    'No headlines loaded. Pull to refresh.',
                    style: TextStyle(color: Colors.white38, fontSize: 13),
                  )
                : Column(
                    children: items
                        .map((n) => _NewsHeadline(item: n))
                        .toList(),
                  ),
      );
    });
  }
}

class _NewsHeadline extends StatelessWidget {
  final NewsItem item;
  const _NewsHeadline({required this.item});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•', style: TextStyle(color: Colors.orangeAccent, fontSize: 14)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 13, height: 1.3),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (item.source.isNotEmpty)
                  Text(
                    item.source,
                    style: const TextStyle(color: Colors.white30, fontSize: 10),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackersWidget extends StatelessWidget {
  const _TrackersWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<TrackerController>();
    return Obx(() {
      final items = ctrl.dueRevisions.take(3).toList();
      return _DashboardCard(
        title: 'Spaced Revisions',
        icon: Icons.loop_rounded,
        iconColor: Colors.orangeAccent,
        onTap: () => Get.to(() => const TrackersListScreen()),
        child: items.isEmpty
            ? const Text(
                'No pending spaced revisions today. Great job!',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              )
            : Column(
                children: items.map((item) {
                  final tracker = item['tracker'] as TrackerModel;
                  final row = item['row'] as TrackerRow;
                  final dueDays = item['dueDays'] as List<int>;
                  final firstDue = dueDays.first;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      children: [
                        const Icon(Icons.alarm_on, color: Colors.orangeAccent, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${row.topic} (Day $firstDue)',
                            style: const TextStyle(color: Colors.white70, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.check_circle_outline, color: Colors.lightGreenAccent, size: 18),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () {
                            ctrl.toggleRevisionCheckpoint(
                              trackerId: tracker.id,
                              row: row,
                              dayIndex: firstDue,
                              done: true,
                            );
                          },
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
      );
    });
  }
}
