import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/app_colors.dart';
import '../../data/controllers/tracker_controller.dart';
import '../../data/models/tracker_model.dart';
import 'create_tracker_screen.dart';
import 'tracker_detail_screen.dart';
import 'revision_detail_screen.dart';

class TrackersListScreen extends StatelessWidget {
  const TrackersListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<TrackerController>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Trackers', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.loading.value) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }

          if (controller.trackers.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.table_chart_outlined,
                      size: 80,
                      color: Colors.white24,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No Trackers Created Yet',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Create custom daily, log, or revision templates to track your progress just like an Excel sheet.',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 14,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () => Get.to(() => const CreateTrackerScreen()),
                      icon: const Icon(Icons.add),
                      label: const Text('Create First Tracker'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: controller.trackers.length,
            itemBuilder: (context, index) {
              final tracker = controller.trackers[index];
              return _buildTrackerCard(context, controller, tracker);
            },
          );
        }),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'trackers_fab',
        onPressed: () => Get.to(() => const CreateTrackerScreen()),
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildTrackerCard(
    BuildContext context,
    TrackerController controller,
    TrackerModel tracker,
  ) {
    Color typeColor;
    IconData typeIcon;
    switch (tracker.type) {
      case TrackerType.daily:
        typeColor = Colors.lightGreenAccent;
        typeIcon = Icons.today;
        break;
      case TrackerType.log:
        typeColor = Colors.lightBlueAccent;
        typeIcon = Icons.assignment_outlined;
        break;
      case TrackerType.revision:
        typeColor = Colors.orangeAccent;
        typeIcon = Icons.loop;
        break;
    }

    return Card(
      color: AppColors.card,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Colors.white12),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        onTap: () {
          if (tracker.type == TrackerType.revision) {
            Get.to(() => RevisionDetailScreen(tracker: tracker));
          } else {
            Get.to(() => TrackerDetailScreen(tracker: tracker));
          }
        },
        onLongPress: () => _showOptionsBottomSheet(context, controller, tracker),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: typeColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(typeIcon, color: typeColor),
        ),
        title: Text(
          tracker.name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              tracker.description.isEmpty ? 'Custom Tracker Database' : tracker.description,
              style: const TextStyle(color: Colors.white54, fontSize: 13),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: typeColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                tracker.type.name.toUpperCase(),
                style: TextStyle(
                  color: typeColor,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        trailing: const Icon(
          Icons.chevron_right,
          color: Colors.white24,
        ),
      ),
    );
  }

  void _showOptionsBottomSheet(
    BuildContext context,
    TrackerController controller,
    TrackerModel tracker,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color.fromRGBO(30, 26, 78, 1),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
              title: const Text('Delete Tracker', style: TextStyle(color: Colors.redAccent)),
              subtitle: const Text('This will delete all logs & revision notifications.', style: TextStyle(color: Colors.white30, fontSize: 12)),
              onTap: () {
                Navigator.pop(context);
                _showDeleteConfirmationDialog(context, controller, tracker);
              },
            ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  void _showDeleteConfirmationDialog(
    BuildContext context,
    TrackerController controller,
    TrackerModel tracker,
  ) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color.fromRGBO(37, 32, 91, 1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Delete Tracker?', style: TextStyle(color: Colors.white)),
          content: Text(
            'Are you sure you want to delete "${tracker.name}"? This action is permanent and will delete all stored log data.',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            TextButton(
              onPressed: () {
                controller.deleteTracker(tracker.id);
                Navigator.pop(context);
              },
              child: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        );
      },
    );
  }
}
