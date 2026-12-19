import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../data/controllers/task_controller.dart';
import '../../models/task_model.dart';
import '../../models/task_log.dart';
import '../add_task/add_task_screen.dart';
import '../widgets/app_widgets.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final List<String> _recurrences = ['all', 'once', 'daily', 'weekly', 'monthly'];

  static const Color _bgColor = Color.fromRGBO(10, 9, 67, 1);
  static const Color _accentColor = Color.fromRGBO(93, 19, 153, 1);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _recurrences.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<TaskController>();

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: CustomScreenHeader(title: 'My Tasks'),
            ),

            // ── Tab bar ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: _accentColor,
                indicatorWeight: 3,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white38,
                labelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                tabs: _recurrences.map((r) {
                  return Tab(text: r[0].toUpperCase() + r.substring(1));
                }).toList(),
              ),
            ),

            const SizedBox(height: 10),

            // ── Tab views ─────────────────────────────────────────
            Expanded(
              child: Obx(() {
                if (controller.loading.value) {
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  );
                }

                return TabBarView(
                  controller: _tabController,
                  children: _recurrences.map((r) {
                    final filtered = r == 'all'
                        ? controller.tasks.toList()
                        : controller.tasks
                              .where((t) => t.recurrence == r)
                              .toList();

                    // Sort completed tasks/habits to the bottom of the list
                    filtered.sort((a, b) {
                      final aDone = a.type == 'checkbox'
                          ? (controller.todayLogs[a.id]?.done ?? false)
                          : ((controller.todayLogs[a.id]?.count ?? 0) > 0);
                      final bDone = b.type == 'checkbox'
                          ? (controller.todayLogs[b.id]?.done ?? false)
                          : ((controller.todayLogs[b.id]?.count ?? 0) > 0);
                      if (aDone && !bDone) return 1;
                      if (!aDone && bDone) return -1;
                      return 0;
                    });

                    if (filtered.isEmpty) {
                      return _EmptyTab(recurrence: r);
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, i) {
                        final task = filtered[i];
                        return _TaskListItem(
                          task: task,
                          onDelete: () => _confirmDelete(context, controller, task),
                          onEdit: () => _showEditDialog(context, controller, task),
                        );
                      },
                    );
                  }).toList(),
                );
              }),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'tasks_fab',
        onPressed: () => Get.to(() => const AddTaskScreen(defaultShowOnHome: false)),
        backgroundColor: _accentColor,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    TaskController controller,
    TaskModel task,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color.fromRGBO(37, 32, 91, 1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          task.isTask ? 'Delete task?' : 'Delete habit?',
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          'Are you sure you want to delete "${task.title}"? All logs will also be removed.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      controller.deleteTask(task.id);
    }
  }

  void _showEditDialog(
    BuildContext context,
    TaskController controller,
    TaskModel task,
  ) {
    final titleController = TextEditingController(text: task.title);
    final descriptionController =
        TextEditingController(text: task.description ?? '');
    String selectedRecurrence = task.recurrence;
    bool showOnHome = task.showOnHome;
    DateTime? dueDate = task.dueDate;
    bool hasReminder = task.reminderTime != null;
    TimeOfDay? reminderTime;

    if (task.reminderTime != null) {
      final parts = task.reminderTime!.split(':');
      if (parts.length == 2) {
        reminderTime = TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 12,
          minute: int.tryParse(parts[1]) ?? 0,
        );
      }
    }

    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: const Color.fromRGBO(37, 32, 91, 1),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            task.isTask ? 'Edit Task' : 'Edit Habit',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: titleController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      labelStyle: TextStyle(color: Colors.white54),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: Colors.white30),
                      ),
                      focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(
                            color: Color.fromRGBO(156, 93, 227, 1)),
                      ),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? 'Title required'
                        : null,
                  ),
                  if (task.isTask) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descriptionController,
                      maxLines: 2,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Description (Optional)',
                        labelStyle: TextStyle(color: Colors.white54),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: Colors.white30),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                              color: Color.fromRGBO(156, 93, 227, 1)),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const Text(
                    'Frequency',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  DropdownButton<String>(
                    value: selectedRecurrence,
                    dropdownColor: const Color.fromRGBO(37, 32, 91, 1),
                    style: const TextStyle(color: Colors.white),
                    isExpanded: true,
                    underline: Container(height: 1, color: Colors.white30),
                    items: (task.isTask
                            ? ['once', 'daily', 'weekly', 'monthly']
                            : ['daily', 'weekly', 'monthly'])
                        .map((r) {
                      return DropdownMenuItem<String>(
                        value: r,
                        child: Text(r[0].toUpperCase() + r.substring(1)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => selectedRecurrence = val);
                    },
                  ),
                  if (task.isTask) ...[
                    const SizedBox(height: 16),
                    const Text('Target Date',
                        style: TextStyle(color: Colors.white54, fontSize: 12)),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: dueDate ?? DateTime.now(),
                          firstDate: DateTime.now()
                              .subtract(const Duration(days: 365)),
                          lastDate:
                              DateTime.now().add(const Duration(days: 365 * 5)),
                        );
                        if (picked != null) setState(() => dueDate = picked);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: const BoxDecoration(
                          border: Border(
                              bottom: BorderSide(color: Colors.white30)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              dueDate == null
                                  ? 'No target date set'
                                  : '${dueDate!.day}/${dueDate!.month}/${dueDate!.year}',
                              style: const TextStyle(color: Colors.white),
                            ),
                            if (dueDate != null)
                              IconButton(
                                icon: const Icon(Icons.close,
                                    color: Colors.white38, size: 16),
                                onPressed: () => setState(() => dueDate = null),
                                constraints: const BoxConstraints(),
                                padding: EdgeInsets.zero,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Reminder Alert',
                            style:
                                TextStyle(color: Colors.white, fontSize: 14)),
                        Switch(
                          value: hasReminder,
                          activeThumbColor:
                              const Color.fromRGBO(156, 93, 227, 1),
                          onChanged: (val) => setState(() => hasReminder = val),
                        ),
                      ],
                    ),
                    if (hasReminder) ...[
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: reminderTime ?? TimeOfDay.now(),
                          );
                          if (picked != null) {
                            setState(() => reminderTime = picked);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: const BoxDecoration(
                            border: Border(
                                bottom: BorderSide(color: Colors.white30)),
                        ),
                          child: Text(
                            reminderTime == null
                                ? 'Set reminder time'
                                : reminderTime!.format(context),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Show on Home Screen',
                        style: TextStyle(color: Colors.white, fontSize: 14),
                      ),
                      Switch(
                        value: showOnHome,
                        activeThumbColor: const Color.fromRGBO(156, 93, 227, 1),
                        onChanged: (val) => setState(() => showOnHome = val),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel',
                  style: TextStyle(color: Colors.white54)),
            ),
            TextButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  String? formattedReminder;
                  if (hasReminder && reminderTime != null) {
                    final hour = reminderTime!.hour.toString().padLeft(2, '0');
                    final minute =
                        reminderTime!.minute.toString().padLeft(2, '0');
                    formattedReminder = "$hour:$minute";
                  }

                  final updatedTask = task.copyWith(
                    title: titleController.text.trim(),
                    recurrence: selectedRecurrence,
                    showOnHome: showOnHome,
                    description: task.isTask &&
                            descriptionController.text.trim().isNotEmpty
                        ? descriptionController.text.trim()
                        : null,
                    dueDate: task.isTask ? dueDate : null,
                    reminderTime: task.isTask ? formattedReminder : null,
                  );
                  controller.updateTask(updatedTask);
                  Navigator.pop(ctx);
                }
              },
              child: const Text(
                'Save',
                style: TextStyle(
                  color: Color.fromRGBO(156, 93, 227, 1),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Task list item ──────────────────────────────────────────────────────────

class _TaskListItem extends StatelessWidget {
  final TaskModel task;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  const _TaskListItem({
    required this.task,
    required this.onDelete,
    required this.onEdit,
  });

  static const Color _cardColor = Color.fromRGBO(37, 32, 91, 1);
  static const Color _borderColor = Color.fromRGBO(156, 93, 227, 1);
  static const Color _doneColor = Color.fromRGBO(22, 120, 80, 1);

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<TaskController>();
    final today = DateTime.now();

    return Dismissible(
      key: Key(task.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        onDelete();
        return false; // We handle deletion in the controller
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.withValues(alpha: 0.5)),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.red, size: 24),
      ),
      child: GestureDetector(
        onLongPress: onEdit,
        onTap: onEdit,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              // Done toggle button / counter indicator
              StreamBuilder<TaskLog?>(
                stream: controller.watchLog(task.id),
                builder: (context, snapshot) {
                  final log = snapshot.data;
                  final isDone = log?.done ?? false;
                  final count = log?.count ?? 0;
                  final hasProgress = count > 0;

                  if (task.type == 'checkbox') {
                    return GestureDetector(
                      onTap: () => controller.toggleDone(task.id, today),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 26,
                        height: 26,
                        margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDone ? _doneColor : Colors.transparent,
                          border: Border.all(
                            color: isDone ? _doneColor : Colors.white38,
                            width: 2,
                          ),
                        ),
                        child: isDone
                            ? const Icon(Icons.check, color: Colors.white, size: 16)
                            : null,
                      ),
                    );
                  } else {
                    return GestureDetector(
                      onTap: () => controller.incrementCount(task.id, today),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 26,
                        height: 26,
                        margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hasProgress ? _borderColor : Colors.white10,
                          border: Border.all(
                            color: hasProgress ? _borderColor : Colors.white24,
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '$count',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                },
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (task.isTask && task.description != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        task.description!,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _Badge(
                          label: task.isTask ? '📝 Task' : '🌿 Habit',
                          color: task.isTask
                              ? const Color.fromRGBO(33, 150, 243, 0.3)
                              : const Color.fromRGBO(22, 120, 80, 0.4),
                        ),
                        if (!task.isTask)
                          _Badge(
                            label: task.type,
                            color: task.type == 'checkbox'
                                ? const Color.fromRGBO(22, 120, 80, 0.6)
                                : const Color.fromRGBO(93, 19, 153, 0.6),
                          ),
                        _Badge(label: task.recurrence, color: Colors.white10),
                        if (task.showOnHome)
                          const _Badge(
                            label: '🏠 Home',
                            color: Color.fromRGBO(156, 93, 227, 0.3),
                          )
                        else
                          const _Badge(
                            label: 'Hidden',
                            color: Colors.white12,
                          ),
                        if (task.isTask && task.dueDate != null)
                          _Badge(
                            label: '📅 ${task.dueDate!.day}/${task.dueDate!.month}/${task.dueDate!.year}',
                            color: Colors.white12,
                          ),
                        if (task.isTask && task.reminderTime != null)
                          _Badge(
                            label: '🔔 ${task.reminderTime}',
                            color: const Color.fromRGBO(255, 152, 0, 0.2),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.edit_note_outlined,
                  color: Colors.white38,
                  size: 22,
                ),
                onPressed: onEdit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white70, fontSize: 11),
      ),
    );
  }
}

class _EmptyTab extends StatelessWidget {
  final String recurrence;
  const _EmptyTab({required this.recurrence});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inbox_outlined, color: Colors.white24, size: 56),
          const SizedBox(height: 12),
          Text(
            recurrence == 'all' ? 'No tasks or habits yet' : 'No $recurrence items',
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tap + to add your first task or habit',
            style: TextStyle(color: Colors.white38, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
