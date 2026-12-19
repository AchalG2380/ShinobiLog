import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/app_colors.dart';
import '../../data/controllers/tracker_controller.dart';
import '../../data/models/tracker_model.dart';
import '../../data/models/tracker_row_model.dart';

class RevisionDetailScreen extends StatefulWidget {
  final TrackerModel tracker;
  const RevisionDetailScreen({super.key, required this.tracker});

  @override
  State<RevisionDetailScreen> createState() => _RevisionDetailScreenState();
}

class _RevisionDetailScreenState extends State<RevisionDetailScreen> {
  late TrackerController _controller;
  final _topicController = TextEditingController();
  DateTime _learnedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _controller = Get.find<TrackerController>();
    _controller.listenToRows(widget.tracker.id);
  }

  @override
  void dispose() {
    _topicController.dispose();
    super.dispose();
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  int _countDueToday() {
    final now = DateTime.now();
    int count = 0;
    for (final row in _controller.activeRows) {
      if (!row.day3Done && row.day3Due != null && (_isSameDay(row.day3Due!, now) || row.day3Due!.isBefore(now))) count++;
      if (!row.day7Done && row.day7Due != null && (_isSameDay(row.day7Due!, now) || row.day7Due!.isBefore(now))) count++;
      if (!row.day21Done && row.day21Due != null && (_isSameDay(row.day21Due!, now) || row.day21Due!.isBefore(now))) count++;
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.tracker.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Revision Stats Header Widget
            Obx(() {
              final total = _controller.activeRows.length;
              final dueToday = _countDueToday();
              return Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatColumn('Total Topics', '$total', Colors.purpleAccent),
                    Container(width: 1, height: 40, color: Colors.white10),
                    _buildStatColumn('Tasks Due', '$dueToday', dueToday > 0 ? Colors.amberAccent : Colors.lightGreenAccent),
                  ],
                ),
              );
            }),
            Expanded(
              child: Obx(() {
                if (_controller.loadingRows.value) {
                  return const Center(child: CircularProgressIndicator(color: Colors.white));
                }

                if (_controller.activeRows.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: Text(
                        'No revision topics added yet. Tap (+) to schedule your first topic.',
                        style: TextStyle(color: Colors.white38),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  itemCount: _controller.activeRows.length,
                  itemBuilder: (context, index) {
                    final row = _controller.activeRows[index];
                    return _buildTopicCard(row);
                  },
                );
              }),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'revision_fab',
        onPressed: () => _showAddTopicBottomSheet(context),
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildStatColumn(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(color: color, fontSize: 24, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ],
    );
  }

  Widget _buildTopicCard(TrackerRow row) {
    final dateStr = row.firstLearnedDate != null
        ? '${row.firstLearnedDate!.day}/${row.firstLearnedDate!.month}/${row.firstLearnedDate!.year}'
        : '-';

    return Card(
      color: AppColors.card,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Colors.white10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    row.topic ?? 'Untitled Topic',
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.white30, size: 18),
                  onPressed: () => _controller.deleteRow(widget.tracker.id, row.id),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'Learned: $dateStr',
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _buildRevisionBadge(row, 3, row.day3Due, row.day3Done)),
                const SizedBox(width: 8),
                Expanded(child: _buildRevisionBadge(row, 7, row.day7Due, row.day7Done)),
                const SizedBox(width: 8),
                Expanded(child: _buildRevisionBadge(row, 21, row.day21Due, row.day21Done)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRevisionBadge(
    TrackerRow row,
    int dayIndex,
    DateTime? due,
    bool done,
  ) {
    if (due == null) return const SizedBox.shrink();
    
    final now = DateTime.now();
    Color statusColor;
    String statusText;

    if (done) {
      statusColor = Colors.lightGreenAccent;
      statusText = 'Done';
    } else if (_isSameDay(due, now)) {
      statusColor = Colors.amberAccent;
      statusText = 'Today';
    } else if (due.isBefore(now)) {
      statusColor = Colors.redAccent;
      statusText = 'Overdue';
    } else {
      statusColor = Colors.white38;
      statusText = '${due.day}/${due.month}';
    }

    return InkWell(
      onTap: () {
        _controller.toggleRevisionCheckpoint(
          trackerId: widget.tracker.id,
          row: row,
          dayIndex: dayIndex,
          done: !done,
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: done ? statusColor.withValues(alpha: 0.15) : Colors.white10,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: done ? statusColor : Colors.white12,
            width: done ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              'Day $dayIndex',
              style: TextStyle(
                color: done ? statusColor : Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              statusText,
              style: TextStyle(
                color: statusColor,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddTopicBottomSheet(BuildContext context) {
    setState(() {
      _learnedDate = DateTime.now();
      _topicController.clear();
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: EdgeInsets.fromLTRB(16, 20, 16, MediaQuery.of(context).viewInsets.bottom + 20),
              decoration: const BoxDecoration(
                color: Color.fromRGBO(30, 26, 78, 1),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(
                    child: Text(
                      'Schedule New Topic',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Topic Name', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _topicController,
                    autofocus: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'e.g. Calculus Integration by Parts',
                      hintStyle: const TextStyle(color: Colors.white30),
                      filled: true,
                      fillColor: AppColors.card,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('First Learned Date', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _learnedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                        builder: (context, child) => Theme(data: ThemeData.dark(), child: child!),
                      );
                      if (picked != null) {
                        setModalState(() => _learnedDate = picked);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today, color: Colors.white54, size: 16),
                          const SizedBox(width: 12),
                          Text(
                            '${_learnedDate.day}/${_learnedDate.month}/${_learnedDate.year}',
                            style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        final topic = _topicController.text.trim();
                        if (topic.isEmpty) return;
                        
                        await _controller.addRevisionTopic(
                          trackerId: widget.tracker.id,
                          topic: topic,
                          firstLearned: _learnedDate,
                        );
                        
                        if (context.mounted) {
                          Navigator.pop(context);
                        }
                        Get.snackbar(
                          'Scheduled',
                          'Topic scheduled! Notifications created for Day 3, 7, and 21.',
                          backgroundColor: Colors.green,
                          colorText: Colors.white,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Save & Schedule', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
