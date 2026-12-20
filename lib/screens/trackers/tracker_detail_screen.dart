import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../core/app_colors.dart';
import '../../data/controllers/tracker_controller.dart';
import '../../data/models/tracker_model.dart';
import '../../data/models/tracker_row_model.dart';
import '../shared/ai_bottom_sheet.dart';

class TrackerDetailScreen extends StatefulWidget {
  final TrackerModel tracker;
  const TrackerDetailScreen({super.key, required this.tracker});

  @override
  State<TrackerDetailScreen> createState() => _TrackerDetailScreenState();
}

class _TrackerDetailScreenState extends State<TrackerDetailScreen> with SingleTickerProviderStateMixin {
  final _uuid = const Uuid();
  late TabController _tabController;
  late TrackerController _controller;

  // Form inputs state
  final Map<String, dynamic> _formValues = {};
  final Map<String, TextEditingController> _fieldControllers = {};
  int _formVersion = 0;
  DateTime _selectedLogDate = DateTime.now();
  String? _editingRowId; // Set if editing an existing row
  DateTime? _editingRowCreatedAt;
  Worker? _rowsWorker;

  TextEditingController _controllerForField(String colId, String initialText) {
    return _fieldControllers.putIfAbsent(
      colId,
      () => TextEditingController(text: initialText),
    );
  }

  void _syncControllersFromForm() {
    for (final col in widget.tracker.columns) {
      if (col.type == ColumnType.text) {
        final text = _formValues[col.id]?.toString() ?? '';
        final ctrl = _controllerForField(col.id, text);
        if (ctrl.text != text) ctrl.text = text;
      } else if (col.type == ColumnType.number) {
        final numVal = _formValues[col.id];
        final text = (numVal != null && numVal != 0 && numVal != 0.0)
            ? numVal.toString()
            : '';
        final ctrl = _controllerForField(col.id, text);
        if (ctrl.text != text) ctrl.text = text;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _controller = Get.find<TrackerController>();
    _controller.listenToRows(widget.tracker.id);
    _resetForm();

    // For daily trackers, if a row already exists for today, pre-fill it for editing
    _rowsWorker = ever(_controller.activeRows, (_) {
      if (!mounted) return;
      if (widget.tracker.type == TrackerType.daily && _editingRowId == null) {
        final todayRow = _controller.activeRows.firstWhereOrNull((r) => _isSameDay(r.date, DateTime.now()));
        if (todayRow != null) {
          setState(() {
            _editingRowId = todayRow.id;
            _editingRowCreatedAt = todayRow.createdAt;
            _selectedLogDate = todayRow.date;
            _formVersion++;
            for (final col in widget.tracker.columns) {
              _formValues[col.id] = _cloneInitialValue(col, todayRow.values[col.id]);
            }
            _syncControllersFromForm();
          });
        }
      }
    });
  }

  dynamic _cloneInitialValue(TrackerColumn col, dynamic raw) {
    if (col.type == ColumnType.sublist) {
      if (raw is List) {
        return raw
            .map((e) => e is Map
                ? Map<String, String>.from({
                    'word': e['word']?.toString() ?? '',
                    'definition': e['definition']?.toString() ?? '',
                  })
                : <String, String>{'word': e.toString(), 'definition': ''})
            .toList();
      }
      return <Map<String, String>>[];
    }
    if (col.type == ColumnType.toggle) return raw == true;
    if (col.type == ColumnType.rating) return (raw is num) ? raw.toInt() : 3;
    if (col.type == ColumnType.number) return (raw is num) ? raw.toDouble() : 0.0;
    return raw?.toString() ?? '';
  }

  @override
  void dispose() {
    _rowsWorker?.dispose();
    for (final c in _fieldControllers.values) {
      c.dispose();
    }
    _fieldControllers.clear();
    _tabController.dispose();
    super.dispose();
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  void _resetForm() {
    setState(() {
      _editingRowId = null;
      _editingRowCreatedAt = null;
      _selectedLogDate = DateTime.now();
      _formVersion++;
      _formValues.clear();
      for (final col in widget.tracker.columns) {
        if (col.type == ColumnType.toggle) {
          _formValues[col.id] = false;
        } else if (col.type == ColumnType.sublist) {
          _formValues[col.id] = <Map<String, String>>[];
        } else if (col.type == ColumnType.rating) {
          _formValues[col.id] = 3; // Default 3 stars
        } else if (col.type == ColumnType.number) {
          _formValues[col.id] = 0.0;
        } else {
          _formValues[col.id] = '';
        }
      }
      _syncControllersFromForm();
    });
  }

  void _loadRowForEditing(TrackerRow row) {
    setState(() {
      _editingRowId = row.id;
      _editingRowCreatedAt = row.createdAt;
      _selectedLogDate = row.date;
      _formVersion++;
      for (final col in widget.tracker.columns) {
        _formValues[col.id] = _cloneInitialValue(col, row.values[col.id]);
      }
      _syncControllersFromForm();
      _tabController.animateTo(0); // Switch to today/form tab
    });
  }

  Future<void> _submitForm() async {
    final rowId = _editingRowId ?? _uuid.v4();
    
    // For daily trackers, ensure we don't duplicate rows for the same day (unless editing)
    if (widget.tracker.type == TrackerType.daily && _editingRowId == null) {
      final duplicate = _controller.activeRows.firstWhereOrNull((r) => _isSameDay(r.date, _selectedLogDate));
      if (duplicate != null) {
        Get.snackbar(
          'Already Logged',
          'An entry already exists for this date. Go to History tab to edit it.',
          backgroundColor: Colors.orangeAccent,
          colorText: Colors.black,
        );
        return;
      }
    }

    final newRow = TrackerRow(
      id: rowId,
      date: _selectedLogDate,
      values: Map<String, dynamic>.from(_formValues),
      createdAt: _editingRowCreatedAt ?? DateTime.now(),
    );

    try {
      await _controller.saveRow(widget.tracker.id, newRow);
      Get.snackbar(
        'Success',
        _editingRowId != null ? 'Log entry updated!' : 'Log entry saved!',
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
      if (_editingRowId == null) {
        _resetForm();
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to save entry: $e',
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
      );
    }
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
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.accent,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white38,
          tabs: [
            Tab(text: widget.tracker.type == TrackerType.daily ? 'Today' : 'Log Entry'),
            const Tab(text: 'History'),
            const Tab(text: 'Insights'),
          ],
        ),
        actions: [
          // AI button to analyze this specific tracker
          IconButton(
            icon: const Icon(Icons.psychology, color: Colors.purpleAccent),
            tooltip: 'Ask AI about this tracker',
            onPressed: () => _showAiAnalysisDialog(),
          ),
        ],
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildTodayTab(),
            _buildHistoryTab(),
            _buildInsightsTab(),
          ],
        ),
      ),
    );
  }

  // ── Tab 1: Today / Entry Form ──────────────────────────────────────────────

  Widget _buildTodayTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _editingRowId != null ? 'Editing Entry' : 'New Entry',
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              if (_editingRowId != null)
                TextButton.icon(
                  onPressed: _resetForm,
                  icon: const Icon(Icons.clear, size: 16),
                  label: const Text('Cancel Edit'),
                  style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                ),
            ],
          ),
          const SizedBox(height: 16),
          // Date selection card
          Card(
            color: AppColors.card,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white10)),
            child: ListTile(
              leading: const Icon(Icons.calendar_today, color: AppColors.accent),
              title: Text(
                'Date: ${_selectedLogDate.day}/${_selectedLogDate.month}/${_selectedLogDate.year}',
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold),
              ),
              trailing: const Icon(Icons.edit, color: Colors.white38, size: 18),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedLogDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                  builder: (context, child) => Theme(data: ThemeData.dark(), child: child!),
                );
                if (picked != null) {
                  setState(() => _selectedLogDate = picked);
                }
              },
            ),
          ),
          const SizedBox(height: 20),
          // Dynamic fields
          ...widget.tracker.columns.map((col) => _buildDynamicField(col)),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _submitForm,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                _editingRowId != null ? 'Update Log' : 'Save Entry',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildDynamicField(TrackerColumn col) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(col.name, style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          _buildFieldWidget(col),
        ],
      ),
    );
  }

  Widget _buildFieldWidget(TrackerColumn col) {
    switch (col.type) {
      case ColumnType.text:
        return TextField(
          style: const TextStyle(color: Colors.white),
          decoration: _inputDecoration('Notes/Text details'),
          controller: _controllerForField(col.id, _formValues[col.id]?.toString() ?? ''),
          onChanged: (val) => _formValues[col.id] = val,
        );
      case ColumnType.number:
        final numVal = _formValues[col.id];
        final initialNumText = (numVal != null && numVal != 0 && numVal != 0.0) ? numVal.toString() : '';
        return TextField(
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: const TextStyle(color: Colors.white),
          decoration: _inputDecoration('Count or Value'),
          controller: _controllerForField(col.id, initialNumText),
          onChanged: (val) {
            _formValues[col.id] = double.tryParse(val) ?? 0.0;
          },
        );
      case ColumnType.toggle:
        final checked = _formValues[col.id] ?? false;
        return Row(
          children: [
            Switch(
              value: checked,
              activeThumbColor: AppColors.accent,
              onChanged: (val) => setState(() => _formValues[col.id] = val),
            ),
            const SizedBox(width: 8),
            Text(checked ? 'Yes / Completed' : 'No / Pending', style: const TextStyle(color: Colors.white54, fontSize: 13)),
          ],
        );
      case ColumnType.date:
        final dateVal = _formValues[col.id] != null
            ? DateTime.tryParse(_formValues[col.id].toString())
            : null;
        final displayStr = dateVal != null ? '${dateVal.day}/${dateVal.month}/${dateVal.year}' : 'Select Date';
        return InkWell(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: dateVal ?? DateTime.now(),
              firstDate: DateTime(2020),
              lastDate: DateTime.now().add(const Duration(days: 365)),
              builder: (context, child) => Theme(data: ThemeData.dark(), child: child!),
            );
            if (picked != null) {
              setState(() => _formValues[col.id] = picked.toIso8601String());
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today, color: Colors.white54, size: 16),
                const SizedBox(width: 12),
                Text(displayStr, style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        );
      case ColumnType.rating:
        final rating = _formValues[col.id] ?? 3;
        return Row(
          children: List.generate(5, (index) {
            return IconButton(
              icon: Icon(
                index < rating ? Icons.star : Icons.star_border,
                color: Colors.amberAccent,
                size: 28,
              ),
              onPressed: () => setState(() => _formValues[col.id] = index + 1),
            );
          }),
        );
      case ColumnType.sublist:
        final list = _formValues[col.id] as List<dynamic>? ?? [];
        return Column(
          children: [
            ...list.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value as Map<String, dynamic>;
              return Card(
                color: Colors.white10,
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            TextFormField(
                              key: ValueKey('${col.id}_${_formVersion}_w_$idx'),
                              initialValue: item['word']?.toString() ?? '',
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: const InputDecoration(hintText: 'Word / Term', hintStyle: TextStyle(color: Colors.white24), isDense: true),
                              onChanged: (val) => item['word'] = val,
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              key: ValueKey('${col.id}_${_formVersion}_d_$idx'),
                              initialValue: item['definition']?.toString() ?? '',
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: const InputDecoration(hintText: 'Definition / Context', hintStyle: TextStyle(color: Colors.white24), isDense: true),
                              onChanged: (val) => item['definition'] = val,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                        onPressed: () => setState(() => list.removeAt(idx)),
                      ),
                    ],
                  ),
                ),
              );
            }),
            ElevatedButton.icon(
              onPressed: () => setState(() => list.add({'word': '', 'definition': ''})),
              icon: const Icon(Icons.add, size: 14),
              label: const Text('Add Vocabulary Item', style: TextStyle(fontSize: 12)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white10,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        );
    }
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white24),
      filled: true,
      fillColor: AppColors.card,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    );
  }

  // ── Tab 2: History (Table View) ────────────────────────────────────────────

  Widget _buildHistoryTab() {
    return Obx(() {
      if (_controller.loadingRows.value) {
        return const Center(child: CircularProgressIndicator(color: Colors.white));
      }

      if (_controller.activeRows.isEmpty) {
        return const Center(
          child: Text('No historical logs found.', style: TextStyle(color: Colors.white38)),
        );
      }

      // Columns header: Date + defined columns
      final dataColumns = [
        const DataColumn(label: Text('DATE', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold))),
        ...widget.tracker.columns.map((col) => DataColumn(
              label: Text(
                col.name.toUpperCase(),
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold),
              ),
            )),
      ];

      // Rows mapper
      final dataRows = _controller.activeRows.map((row) {
        return DataRow(
          cells: [
            DataCell(
              Text(
                '${row.date.day}/${row.date.month}/${row.date.year}',
                style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold),
              ),
              onTap: () => _showRowOptionsBottomSheet(row),
            ),
            ...widget.tracker.columns.map((col) {
              final rawVal = row.values[col.id];
              String displayVal = '-';
              if (rawVal != null) {
                if (col.type == ColumnType.toggle) {
                  displayVal = rawVal == true ? '✅' : '❌';
                } else if (col.type == ColumnType.sublist && rawVal is List) {
                  displayVal = '${rawVal.length} item(s)';
                } else if (col.type == ColumnType.rating && rawVal is num) {
                  displayVal = '⭐' * rawVal.toInt().clamp(0, 5);
                } else {
                  displayVal = rawVal.toString();
                }
              }
              return DataCell(
                Text(displayVal, style: const TextStyle(color: Colors.white70)),
                onTap: () => _loadRowForEditing(row),
              );
            }),
          ],
        );
      }).toList();

      // Append Summary Footer Row
      dataRows.add(
        DataRow(
          color: WidgetStateProperty.all(Colors.white10),
          cells: [
            const DataCell(Text('SUMMARY', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
            ...widget.tracker.columns.map((col) {
              String footerText = '-';
              if (col.type == ColumnType.number && col.autoSum) {
                final sum = _controller.activeRows.fold<double>(
                  0.0,
                  (prev, r) => prev + ((r.values[col.id] as num?)?.toDouble() ?? 0.0),
                );
                footerText = 'Sum: ${sum.toStringAsFixed(0)}';
              } else if (col.type == ColumnType.toggle) {
                final trueCount = _controller.activeRows.where((r) => r.values[col.id] == true).length;
                final percentage = (_controller.activeRows.isEmpty)
                    ? 0.0
                    : (trueCount / _controller.activeRows.length) * 100;
                footerText = '${percentage.toStringAsFixed(0)}% Streak';
              }
              return DataCell(Text(footerText, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)));
            }),
          ],
        ),
      );

      return SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: dataColumns,
            rows: dataRows,
            columnSpacing: 24,
            horizontalMargin: 16,
            headingRowColor: WidgetStateProperty.all(Colors.black26),
          ),
        ),
      );
    });
  }

  void _showRowOptionsBottomSheet(TrackerRow row) {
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
              leading: const Icon(Icons.edit, color: Colors.blueAccent),
              title: const Text('Edit Entry', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _loadRowForEditing(row);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
              title: const Text('Delete Entry', style: TextStyle(color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(context);
                _controller.deleteRow(widget.tracker.id, row.id);
              },
            ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  // ── Tab 3: Insights & Charts ───────────────────────────────────────────────

  Widget _buildInsightsTab() {
    return Obx(() {
      if (_controller.loadingRows.value) {
        return const Center(child: CircularProgressIndicator(color: Colors.white));
      }

      final numericCols = widget.tracker.columns.where((c) => c.type == ColumnType.number).toList();
      if (_controller.activeRows.length < 2 || numericCols.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24.0),
            child: Text(
              'Please add at least 2 entries with numeric columns to generate insight charts.',
              style: TextStyle(color: Colors.white38),
              textAlign: TextAlign.center,
            ),
          ),
        );
      }

      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'LOGGED METRICS OVER TIME',
            style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          ...numericCols.map((col) => _buildNumericChartCard(col)),
        ],
      );
    });
  }

  Widget _buildNumericChartCard(TrackerColumn col) {
    // Collect last 10 entries to show in chart (sorted chronologically for charting)
    final entries = _controller.activeRows.take(10).toList().reversed.toList();
    final spots = <FlSpot>[];
    double maxVal = 0.0;

    for (int i = 0; i < entries.length; i++) {
      final val = (entries[i].values[col.id] as num?)?.toDouble() ?? 0.0;
      spots.add(FlSpot(i.toDouble(), val));
      if (val > maxVal) maxVal = val;
    }

    return Card(
      color: AppColors.card,
      margin: const EdgeInsets.only(bottom: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Colors.white10)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              col.name,
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 160,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: (maxVal * 1.2).clamp(5, double.infinity),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: const FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: true, reservedSize: 32),
                    ),
                    bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: AppColors.accent,
                      barWidth: 3,
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppColors.accent.withValues(alpha: 0.15),
                      ),
                      dotData: const FlDotData(show: true),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── AI Analysis Bottom Sheet ───────────────────────────────────────────────

  void _showAiAnalysisDialog() {
    final aiSummary = _controller.getSummaryForAI(widget.tracker.id);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color.fromRGBO(30, 26, 78, 1),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          minChildSize: 0.5,
          expand: false,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Row(
                    children: [
                      Icon(Icons.psychology, color: Colors.purpleAccent, size: 28),
                      SizedBox(width: 12),
                      Text(
                        'AI Data Analyst',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Here is the serialized data that your embedded Gemini AI assistant can read to answer questions about your performance:',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: SingleChildScrollView(
                        controller: scrollController,
                        child: Text(
                          aiSummary,
                          style: const TextStyle(color: Colors.white60, fontSize: 12, fontFamily: 'monospace'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        showModalBottomSheet(
                          context: this.context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => AiBottomSheet(
                            pageContext: 'Tracker: ${widget.tracker.name}',
                            skipTrackerContext: true,
                            prefillPrompt:
                                'Analyze my "${widget.tracker.name}" tracker data and give me concise, actionable insights:\n\n$aiSummary',
                          ),
                        );
                      },
                      icon: const Icon(Icons.auto_awesome, size: 18),
                      label: const Text('Ask AI to Analyze'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                      ),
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
