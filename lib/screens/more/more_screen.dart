import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/app_colors.dart';
import '../widgets/app_widgets.dart';
import '../tasks/tasks_screen.dart';
import '../profile/profile_screen.dart';
import '../settings/settings_screen.dart';
import '../motivation/motivation_screen.dart';
import '../reminders/reminders_screen.dart';
import '../metrics/metrics_screen.dart';
import '../stats/stats_screen.dart';

import '../trackers/trackers_list_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              const CustomScreenHeader(title: 'More Features'),
              const SizedBox(height: 24),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 1.1,
                children: [
                  _buildMenuCard(
                    icon: Icons.table_chart_outlined,
                    title: 'Trackers',
                    subtitle: 'Study log & schedules',
                    iconColor: Colors.lightGreenAccent,
                    onTap: () => Get.to(() => const TrackersListScreen()),
                  ),
                  _buildMenuCard(
                    icon: Icons.checklist_rounded,
                    title: 'Tasks',
                    subtitle: 'Manage your tasks',
                    iconColor: Colors.tealAccent,
                    onTap: () => Get.to(() => const TasksScreen()),
                  ),
                  _buildMenuCard(
                    icon: Icons.bar_chart_rounded,
                    title: 'Habit Stats',
                    subtitle: 'Consistency & streaks',
                    iconColor: Colors.deepPurpleAccent,
                    onTap: () => Get.to(() => const StatsScreen()),
                  ),
                  _buildMenuCard(
                    icon: Icons.alarm_rounded,
                    title: 'Reminders',
                    subtitle: 'Set alerts & timers',
                    iconColor: Colors.purpleAccent,
                    onTap: () => Get.to(() => const RemindersScreen()),
                  ),
                  _buildMenuCard(
                    icon: Icons.lightbulb_outline_rounded,
                    title: 'Motivation',
                    subtitle: 'Inspiring quotes',
                    iconColor: Colors.amberAccent,
                    onTap: () => Get.to(() => const MotivationScreen()),
                  ),
                  _buildMenuCard(
                    icon: Icons.monitor_weight_outlined,
                    title: 'Body Metrics',
                    subtitle: 'Weight & height log',
                    iconColor: Colors.blueAccent,
                    onTap: () => Get.to(() => const MetricsScreen()),
                  ),
                  _buildMenuCard(
                    icon: Icons.person_outline_rounded,
                    title: 'My Profile',
                    subtitle: 'Account settings',
                    iconColor: Colors.orangeAccent,
                    onTap: () => Get.to(() => const ProfileScreen()),
                  ),
                  _buildMenuCard(
                    icon: Icons.settings_outlined,
                    title: 'Settings',
                    subtitle: 'App preferences',
                    iconColor: Colors.pinkAccent,
                    onTap: () => Get.to(() => const SettingsScreen()),
                  ),
                ],
              ),
              const SizedBox(height: 120),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white38,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
