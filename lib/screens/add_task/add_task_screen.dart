import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../data/controllers/task_controller.dart';
import '../../models/task_model.dart';

class AddTaskScreen extends StatefulWidget {
  final bool defaultShowOnHome;
  const AddTaskScreen({super.key, this.defaultShowOnHome = true});

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final TaskController _controller = Get.find<TaskController>();

  bool _isTaskType = false; // false = Habit, true = Task

  // Habit variables
  bool _isCounter = false;
  String _habitRecurrence = 'daily';

  // Task variables
  String _taskRecurrence = 'once';
  DateTime? _taskDueDate;
  bool _hasReminder = false;
  TimeOfDay? _reminderTime;

  bool _saving = false;

  // Colour constants matching app theme
  static const Color _bgColor = Color.fromRGBO(10, 9, 67, 1);
  static const Color _cardColor = Color.fromRGBO(37, 32, 91, 1);
  static const Color _accentColor = Color.fromRGBO(93, 19, 153, 1);
  static const Color _borderColor = Color.fromRGBO(156, 93, 227, 1);

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _taskDueDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: _borderColor,
              onPrimary: Colors.white,
              surface: _cardColor,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _taskDueDate = picked);
    }
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime ?? TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: _borderColor,
              onPrimary: Colors.white,
              surface: _cardColor,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _reminderTime = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    TaskModel task;

    if (_isTaskType) {
      // Create a Task
      String? formattedReminder;
      if (_hasReminder && _reminderTime != null) {
        final hour = _reminderTime!.hour.toString().padLeft(2, '0');
        final minute = _reminderTime!.minute.toString().padLeft(2, '0');
        formattedReminder = "$hour:$minute";
      }

      task = TaskModel(
        id: const Uuid().v4(),
        title: _titleController.text.trim(),
        type: 'checkbox', // Tasks are checkbox only
        recurrence: _taskRecurrence,
        createdAt: DateTime.now(),
        showOnHome: widget.defaultShowOnHome,
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        dueDate: _taskDueDate,
        reminderTime: formattedReminder,
        isTask: true,
      );
    } else {
      // Create a Habit
      task = TaskModel(
        id: const Uuid().v4(),
        title: _titleController.text.trim(),
        type: _isCounter ? 'counter' : 'checkbox',
        recurrence: _habitRecurrence,
        createdAt: DateTime.now(),
        showOnHome: widget.defaultShowOnHome,
        isTask: false,
      );
    }

    await _controller.addTask(task);
    setState(() => _saving = false);
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: _bgColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          _isTaskType ? 'New Task' : 'New Habit',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Get.back(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Option Selector (Habit / Task) ────────────────────
              _buildTypeSelector(),
              const SizedBox(height: 24),

              // ── Title field ──────────────────────────────────────
              _SectionLabel(label: _isTaskType ? 'Task Name' : 'Habit Name'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _titleController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: _isTaskType ? 'e.g. Finish project report' : 'e.g. Morning meditation',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: _cardColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _borderColor, width: 1),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _borderColor, width: 2),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return _isTaskType ? 'Please enter a task name' : 'Please enter a habit name';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 20),

              // ── Conditionally build layouts ──────────────────────
              if (!_isTaskType) ...[
                // HABIT LAYOUT
                _buildHabitLayout(),
              ] else ...[
                // TASK LAYOUT
                _buildTaskLayout(),
              ],

              const SizedBox(height: 36),

              // ── Save button ──────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accentColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 4,
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          _isTaskType ? 'Create Task' : 'Create Habit',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _isTaskType = false;
                _titleController.clear();
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: !_isTaskType ? _accentColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Center(
                  child: Text(
                    "Habit",
                    style: TextStyle(
                      color: !_isTaskType ? Colors.white : Colors.white60,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _isTaskType = true;
                _titleController.clear();
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: _isTaskType ? _accentColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Center(
                  child: Text(
                    "Task",
                    style: TextStyle(
                      color: _isTaskType ? Colors.white : Colors.white60,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHabitLayout() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Task Type ────────────────────────────────────────
        _SectionLabel(label: 'Tracking Type'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _TypeCard(
                icon: Icons.check_circle_outline,
                label: 'Checkbox',
                subtitle: 'Done or not done',
                selected: !_isCounter,
                onTap: () => setState(() => _isCounter = false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TypeCard(
                icon: Icons.add_circle_outline,
                label: 'Counter',
                subtitle: 'Count reps / units',
                selected: _isCounter,
                onTap: () => setState(() => _isCounter = true),
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),

        // ── Recurrence ───────────────────────────────────────
        _SectionLabel(label: 'How Often?'),
        const SizedBox(height: 12),
        Row(
          children: ['daily', 'weekly', 'monthly'].map((r) {
            final selected = _habitRecurrence == r;
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _habitRecurrence = r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: selected ? _accentColor : _cardColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? _borderColor : Colors.white12,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        r == 'daily'
                            ? Icons.today
                            : r == 'weekly'
                                ? Icons.date_range
                                : Icons.calendar_month,
                        color: selected ? Colors.white : Colors.white54,
                        size: 22,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r[0].toUpperCase() + r.substring(1),
                        style: TextStyle(
                          color: selected ? Colors.white : Colors.white54,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),

        // ── Recurrence hint ──────────────────────────────────
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline, color: Colors.white38, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _habitRecurrence == 'daily'
                      ? 'Appears every day on the home screen.'
                      : _habitRecurrence == 'weekly'
                          ? 'Appears once a week, on the same weekday you create it.'
                          : 'Appears once a month, on the same date you create it.',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTaskLayout() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Description ──────────────────────────────────────
        _SectionLabel(label: 'Description (Optional)'),
        const SizedBox(height: 8),
        TextFormField(
          controller: _descriptionController,
          maxLines: 3,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Add task details...',
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: _cardColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.white12, width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _borderColor, width: 2),
            ),
            contentPadding: const EdgeInsets.all(14),
          ),
        ),

        const SizedBox(height: 24),

        // ── Recurrence / How Often ───────────────────────────
        _SectionLabel(label: 'How Often?'),
        const SizedBox(height: 12),
        Row(
          children: ['once', 'daily', 'weekly', 'monthly'].map((r) {
            final selected = _taskRecurrence == r;
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _taskRecurrence = r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: selected ? _accentColor : _cardColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? _borderColor : Colors.white12,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        r == 'once'
                            ? Icons.looks_one_outlined
                            : r == 'daily'
                                ? Icons.today
                                : r == 'weekly'
                                    ? Icons.date_range
                                    : Icons.calendar_month,
                        color: selected ? Colors.white : Colors.white54,
                        size: 22,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r[0].toUpperCase() + r.substring(1),
                        style: TextStyle(
                          color: selected ? Colors.white : Colors.white54,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 24),

        // ── Due Date ─────────────────────────────────────────
        _SectionLabel(label: 'Target Date / Time (Optional)'),
        const SizedBox(height: 8),
        InkWell(
          onTap: _pickDueDate,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: _cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today, color: Colors.white54, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _taskDueDate == null
                        ? 'Set Date'
                        : "${_taskDueDate!.day}/${_taskDueDate!.month}/${_taskDueDate!.year}",
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ),
                if (_taskDueDate != null)
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white38, size: 18),
                    onPressed: () => setState(() => _taskDueDate = null),
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 24),

        // ── Reminder Toggle & Picker ─────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionLabel(label: 'Enable Reminder'),
                SizedBox(height: 2),
                Text(
                  'Alert me when task is due',
                  style: TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
            Switch(
              value: _hasReminder,
              activeThumbColor: _borderColor,
              onChanged: (val) => setState(() => _hasReminder = val),
            ),
          ],
        ),

        if (_hasReminder) ...[
          const SizedBox(height: 10),
          InkWell(
            onTap: _pickReminderTime,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.access_time, color: Colors.white54, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _reminderTime == null
                          ? 'Set Reminder Time'
                          : _reminderTime!.format(context),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ─── Helper widgets ──────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: Colors.white70,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _TypeCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  static const Color _accentColor = Color.fromRGBO(93, 19, 153, 1);
  static const Color _cardColor = Color.fromRGBO(37, 32, 91, 1);
  static const Color _borderColor = Color.fromRGBO(156, 93, 227, 1);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? _accentColor : _cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? _borderColor : Colors.white12,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.white, size: 26),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
