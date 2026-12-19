import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/app_colors.dart';
import '../../data/controllers/tracker_controller.dart';
import '../../data/models/tracker_model.dart';
import '../../data/models/tracker_templates.dart';

class CreateTrackerScreen extends StatefulWidget {
  const CreateTrackerScreen({super.key});

  @override
  State<CreateTrackerScreen> createState() => _CreateTrackerScreenState();
}

class _CreateTrackerScreenState extends State<CreateTrackerScreen> {
  final _uuid = const Uuid();
  int _currentStep = 0;

  // Form states
  String _trackerName = '';
  String _trackerDesc = '';
  TrackerType _trackerType = TrackerType.daily;
  List<TrackerColumn> _columns = [];

  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final Map<String, TextEditingController> _colNameControllers = {};

  TextEditingController _controllerForColumn(TrackerColumn col) {
    return _colNameControllers.putIfAbsent(
      col.id,
      () => TextEditingController(text: col.name),
    );
  }

  void _disposeColumnControllers() {
    for (final c in _colNameControllers.values) {
      c.dispose();
    }
    _colNameControllers.clear();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _disposeColumnControllers();
    super.dispose();
  }

  void _applyTemplate(TrackerModel template) {
    _disposeColumnControllers();
    setState(() {
      _trackerName = template.name;
      _nameController.text = template.name;
      _trackerDesc = template.description;
      _descController.text = template.description;
      _trackerType = template.type;
      
      // Make a fresh copy of columns with new IDs to prevent collisions
      _columns = template.columns
          .map((c) => TrackerColumn(
                id: _uuid.v4(),
                name: c.name,
                type: c.type,
                order: c.order,
                showInSummary: c.showInSummary,
                autoSum: c.autoSum,
              ))
          .toList();
      
      _currentStep = 1; // Proceed directly to details
    });
  }

  void _applyBlank() {
    _disposeColumnControllers();
    setState(() {
      _trackerName = '';
      _nameController.text = '';
      _trackerDesc = '';
      _descController.text = '';
      _trackerType = TrackerType.daily;
      _columns = [
        TrackerColumn(
          id: _uuid.v4(),
          name: 'Topic studied',
          type: ColumnType.text,
          order: 0,
        ),
      ];
      _currentStep = 1;
    });
  }

  void _addColumn() {
    setState(() {
      _columns.add(TrackerColumn(
        id: _uuid.v4(),
        name: 'New Column',
        type: ColumnType.text,
        order: _columns.length,
      ));
    });
  }

  void _removeColumn(int index) {
    setState(() {
      final removed = _columns.removeAt(index);
      _colNameControllers.remove(removed.id)?.dispose();
      // Re-assign orders
      for (int i = 0; i < _columns.length; i++) {
        final col = _columns[i];
        _columns[i] = TrackerColumn(
          id: col.id,
          name: col.name,
          type: col.type,
          order: i,
          showInSummary: col.showInSummary,
          autoSum: col.autoSum,
        );
      }
    });
  }

  Future<void> _submit() async {
    if (_trackerName.trim().isEmpty) {
      Get.snackbar('Error', 'Please enter a tracker name',
          backgroundColor: Colors.redAccent, colorText: Colors.white);
      return;
    }

    if (_trackerType != TrackerType.revision && _columns.isEmpty) {
      Get.snackbar('Error', 'Please define at least one column',
          backgroundColor: Colors.redAccent, colorText: Colors.white);
      return;
    }

    final controller = Get.find<TrackerController>();
    final newTracker = TrackerModel(
      id: _uuid.v4(),
      name: _trackerName.trim(),
      description: _trackerDesc.trim(),
      type: _trackerType,
      createdAt: DateTime.now(),
      columns: _trackerType == TrackerType.revision ? [] : _columns,
    );

    try {
      await controller.createTracker(newTracker);
      Get.back();
      Get.snackbar('Success', 'Tracker created successfully!',
          backgroundColor: Colors.green, colorText: Colors.white);
    } catch (e) {
      Get.snackbar('Error', 'Failed to create tracker: $e',
          backgroundColor: Colors.redAccent, colorText: Colors.white);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          _currentStep == 0
              ? 'Select Template'
              : _currentStep == 1
                  ? 'Tracker Details'
                  : 'Define Columns',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Linear Progress indicator for steps
            LinearProgressIndicator(
              value: (_currentStep + 1) / 3,
              backgroundColor: Colors.white12,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accent),
            ),
            Expanded(
              child: _buildStepContent(),
            ),
            _buildNavigationRow(),
          ],
        ),
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildTemplateStep();
      case 1:
        return _buildDetailsStep();
      case 2:
        return _buildColumnsStep();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildTemplateStep() {
    final templates = TrackerTemplates.allTemplates;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Choose a template to get started immediately, or build your custom layout from scratch.',
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
        const SizedBox(height: 16),
        ...templates.map((t) => _buildTemplateCard(t, false)),
        _buildTemplateCard(
          TrackerModel(
            id: 'blank',
            name: 'Start from Scratch (Blank)',
            description: 'Create a fully custom log or study tracker with your own columns.',
            type: TrackerType.daily,
            createdAt: DateTime.now(),
            columns: [],
          ),
          true,
        ),
      ],
    );
  }

  Widget _buildTemplateCard(TrackerModel template, bool isBlank) {
    return Card(
      color: AppColors.card,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Colors.white12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => isBlank ? _applyBlank() : _applyTemplate(template),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isBlank ? Colors.white10 : AppColors.primaryPurple.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isBlank ? Icons.edit_note : Icons.style_outlined,
                  color: isBlank ? Colors.white70 : AppColors.accent,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      template.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      template.description,
                      style: const TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailsStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Name of your tracker', style: TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'e.g. NIMCET Math Log',
              hintStyle: const TextStyle(color: Colors.white30),
              filled: true,
              fillColor: AppColors.card,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
            onChanged: (val) => _trackerName = val,
          ),
          const SizedBox(height: 20),
          const Text('Short Description', style: TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 8),
          TextField(
            controller: _descController,
            maxLines: 3,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'e.g. Log of weekly Math formulas, problems solved, and revision status.',
              hintStyle: const TextStyle(color: Colors.white30),
              filled: true,
              fillColor: AppColors.card,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
            onChanged: (val) => _trackerDesc = val,
          ),
          const SizedBox(height: 24),
          const Text('Tracker Logging Mode', style: TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 12),
          _buildTypeSelector(
            type: TrackerType.daily,
            title: 'Daily Tracker',
            desc: 'Auto-creates one entry per calendar day. Perfect for consistent habit/study logging.',
          ),
          const SizedBox(height: 10),
          _buildTypeSelector(
            type: TrackerType.log,
            title: 'Manual Log Tracker',
            desc: 'Add rows manually whenever an event happens. Best for error logs, diaries, or workouts.',
          ),
          const SizedBox(height: 10),
          _buildTypeSelector(
            type: TrackerType.revision,
            title: 'Spaced Repetition Scheduler',
            desc: 'Auto-schedules Day 3, 7, and 21 checkups + reminders from the start date of a topic.',
          ),
        ],
      ),
    );
  }

  Widget _buildTypeSelector({
    required TrackerType type,
    required String title,
    required String desc,
  }) {
    final isSelected = _trackerType == type;
    return GestureDetector(
      onTap: () => setState(() => _trackerType = type),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryPurple.withValues(alpha: 0.15) : AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.accent : Colors.white12,
            width: 1.5,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: isSelected ? AppColors.accent : Colors.white38,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isSelected ? AppColors.accent : Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(desc, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColumnsStep() {
    if (_trackerType == TrackerType.revision) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.auto_awesome, size: 64, color: Colors.amberAccent),
              SizedBox(height: 16),
              Text(
                'No Custom Columns Needed',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(
                'Spaced Repetition trackings automatically generate standardized checkpoints (Day 3, Day 7, Day 21) for all of your topics.',
                style: TextStyle(color: Colors.white54, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'Configure columns representing details you want to record. You can tap on a field to edit details.',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            itemCount: _columns.length,
            onReorder: (oldIndex, newIndex) {
              setState(() {
                if (newIndex > oldIndex) newIndex -= 1;
                final item = _columns.removeAt(oldIndex);
                _columns.insert(newIndex, item);
                // Re-sort orders
                for (int i = 0; i < _columns.length; i++) {
                  final col = _columns[i];
                  _columns[i] = TrackerColumn(
                    id: col.id,
                    name: col.name,
                    type: col.type,
                    order: i,
                    showInSummary: col.showInSummary,
                    autoSum: col.autoSum,
                  );
                }
              });
            },
            itemBuilder: (context, index) {
              final col = _columns[index];
              return _buildColumnEditorRow(col, index);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: ElevatedButton.icon(
            onPressed: _addColumn,
            icon: const Icon(Icons.add),
            label: const Text('Add Column'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white10,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 44),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildColumnEditorRow(TrackerColumn col, int index) {
    return Card(
      key: ValueKey(col.id),
      color: AppColors.card,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white10)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            const Icon(Icons.drag_indicator, color: Colors.white30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Column Name',
                      hintStyle: TextStyle(color: Colors.white24),
                      isDense: true,
                      border: InputBorder.none,
                    ),
                    controller: _controllerForColumn(col),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    onChanged: (val) {
                      _columns[index] = TrackerColumn(
                        id: col.id,
                        name: val,
                        type: col.type,
                        order: col.order,
                        showInSummary: col.showInSummary,
                        autoSum: col.autoSum,
                      );
                    },
                  ),
                  const Divider(color: Colors.white10, height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      DropdownButton<ColumnType>(
                        dropdownColor: const Color.fromRGBO(30, 26, 78, 1),
                        value: col.type,
                        underline: const SizedBox.shrink(),
                        icon: const Icon(Icons.arrow_drop_down, color: Colors.white38),
                        style: const TextStyle(color: Colors.white),
                        items: ColumnType.values
                            .map((t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(t.name.toUpperCase(), style: const TextStyle(fontSize: 12)),
                                ))
                            .toList(),
                        onChanged: (newType) {
                          if (newType == null) return;
                          setState(() {
                            _columns[index] = TrackerColumn(
                              id: col.id,
                              name: col.name,
                              type: newType,
                              order: col.order,
                              showInSummary: col.showInSummary,
                              autoSum: newType == ColumnType.number ? col.autoSum : false,
                            );
                          });
                        },
                      ),
                      // AutoSum option for numeric columns
                      if (col.type == ColumnType.number)
                        Row(
                          children: [
                            const Text('Auto-Sum', style: TextStyle(color: Colors.white38, fontSize: 11)),
                            Checkbox(
                              value: col.autoSum,
                              activeColor: AppColors.accent,
                              onChanged: (val) {
                                setState(() {
                                  _columns[index] = TrackerColumn(
                                    id: col.id,
                                    name: col.name,
                                    type: col.type,
                                    order: col.order,
                                    showInSummary: col.showInSummary,
                                    autoSum: val ?? false,
                                  );
                                });
                              },
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: () => _removeColumn(index),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationRow() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.black12,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (_currentStep > 0)
            ElevatedButton(
              onPressed: () => setState(() => _currentStep--),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white10,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Back'),
            )
          else
            const SizedBox.shrink(),
          ElevatedButton(
            onPressed: () {
              if (_currentStep < 2) {
                if (_currentStep == 1 && _trackerName.trim().isEmpty) {
                  Get.snackbar('Error', 'Please enter a name for the tracker',
                      backgroundColor: Colors.redAccent, colorText: Colors.white);
                  return;
                }
                setState(() => _currentStep++);
              } else {
                _submit();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPurple,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(_currentStep == 2 ? 'Save & Create' : 'Continue'),
          ),
        ],
      ),
    );
  }
}
