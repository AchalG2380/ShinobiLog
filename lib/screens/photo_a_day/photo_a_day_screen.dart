import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// UI model for a single day's photo entry.
/// Backend can map Firestore documents directly into this class later.
class PhotoDayEntry {
  final DateTime date;
  final String? imageUrl;
  final Color? placeholderColor;
  final IconData? placeholderIcon;
  final String? caption;

  const PhotoDayEntry({
    required this.date,
    this.imageUrl,
    this.placeholderColor,
    this.placeholderIcon,
    this.caption,
  });
}

class PhotoADayScreen extends StatefulWidget {
  /// Optional initial month (defaults to current month).
  final DateTime? initialMonth;

  /// Optional external entries keyed by `yyyy-MM-dd`.
  final Map<String, PhotoDayEntry>? initialEntries;

  /// Optional callbacks for backend integration.
  final void Function(DateTime date)? onAddPhotoRequested;
  final void Function(int year, int month, String notes)? onNotesChanged;

  const PhotoADayScreen({
    super.key,
    this.initialMonth,
    this.initialEntries,
    this.onAddPhotoRequested,
    this.onNotesChanged,
  });

  @override
  State<PhotoADayScreen> createState() => _PhotoADayScreenState();
}

class _PhotoADayScreenState extends State<PhotoADayScreen> {
  static const Color _paperColor = Color(0xFFFAF6EE);
  static const Color _deskColor = Color(0xFF8C6239);
  static const Color _inkColor = Color(0xFF1F1D1A);
  static const Color _dotColor = Color(0xFFD6CFC2);
  static const Color _lineColor = Color(0xFFE4DDD0);

  late DateTime _selectedMonth;
  late Map<String, PhotoDayEntry> _entries;
  final Map<String, String> _monthNotes = {};
  late TextEditingController _notesController;

  static const List<String> _weekdays = [
    'SUN',
    'MON',
    'TUE',
    'WED',
    'THU',
    'FRI',
    'SAT',
  ];

  // Sample swatches for UI testing before image_picker / storage is wired
  static const List<({Color color, IconData icon, String label})> _sampleMoments = [
    (color: Color(0xFFE8D5B7), icon: Icons.pets_rounded, label: 'Morning walk'),
    (color: Color(0xFFC9D8C5), icon: Icons.park_rounded, label: 'Park stroll'),
    (color: Color(0xFFF2C6B4), icon: Icons.local_cafe_rounded, label: 'Coffee break'),
    (color: Color(0xFFC5D5EA), icon: Icons.wb_twilight_rounded, label: 'Evening sky'),
    (color: Color(0xFFE5C9D7), icon: Icons.celebration_rounded, label: 'Hangout'),
    (color: Color(0xFFD9D2E9), icon: Icons.menu_book_rounded, label: 'Reading time'),
  ];

  @override
  void initState() {
    super.initState();
    final now = widget.initialMonth ?? DateTime.now();
    _selectedMonth = DateTime(now.year, now.month, 1);
    _entries = Map<String, PhotoDayEntry>.from(widget.initialEntries ?? {});
    _notesController = TextEditingController(
      text: _monthNotes[_monthKey(_selectedMonth)] ?? '',
    );
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  String _dayKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
  String _monthKey(DateTime date) => DateFormat('yyyy-MM').format(date);

  void _changeMonth(DateTime newMonth) {
    final normalized = DateTime(newMonth.year, newMonth.month, 1);
    if (normalized == _selectedMonth) return;
    setState(() {
      _monthNotes[_monthKey(_selectedMonth)] = _notesController.text;
      _selectedMonth = normalized;
      _notesController.text = _monthNotes[_monthKey(_selectedMonth)] ?? '';
    });
  }

  /// Opens a compact month & year scroll picker beside the month title.
  Future<void> _showMonthScrollPicker() async {
    int tempYear = _selectedMonth.year;
    int tempMonth = _selectedMonth.month;
    final int baseYear = DateTime.now().year - 5;
    final List<int> years = List.generate(11, (i) => baseYear + i);

    final yearController = FixedExtentScrollController(
      initialItem: years.indexOf(tempYear).clamp(0, years.length - 1),
    );
    final monthController = FixedExtentScrollController(
      initialItem: tempMonth - 1,
    );

    final picked = await showDialog<DateTime>(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: _paperColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _inkColor, width: 1.5),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'JUMP TO MONTH',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: _inkColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 170,
                    child: Row(
                      children: [
                        // Month wheel
                        Expanded(
                          flex: 3,
                          child: ListWheelScrollView.useDelegate(
                            controller: monthController,
                            itemExtent: 38,
                            physics: const FixedExtentScrollPhysics(),
                            onSelectedItemChanged: (idx) => tempMonth = idx + 1,
                            childDelegate: ListWheelChildBuilderDelegate(
                              childCount: 12,
                              builder: (_, idx) {
                                final name = DateFormat('MMMM')
                                    .format(DateTime(2025, idx + 1))
                                    .toUpperCase();
                                return Center(
                                  child: Text(
                                    name,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: _inkColor,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        // Year wheel
                        Expanded(
                          flex: 2,
                          child: ListWheelScrollView.useDelegate(
                            controller: yearController,
                            itemExtent: 38,
                            physics: const FixedExtentScrollPhysics(),
                            onSelectedItemChanged: (idx) => tempYear = years[idx],
                            childDelegate: ListWheelChildBuilderDelegate(
                              childCount: years.length,
                              builder: (_, idx) {
                                return Center(
                                  child: Text(
                                    '${years[idx]}',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: _inkColor,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(color: _inkColor),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _inkColor,
                          foregroundColor: _paperColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () => Navigator.pop(
                          ctx,
                          DateTime(tempYear, tempMonth, 1),
                        ),
                        child: const Text('Go'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    yearController.dispose();
    monthController.dispose();

    if (picked != null) {
      _changeMonth(picked);
    }
  }

  /// Returns calendar slots for the selected month, padded to full Sun–Sat weeks.
  List<DateTime?> _buildMonthSlots(DateTime month) {
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    // DateTime.weekday: Mon=1 .. Sun=7 -> convert so Sun=0 .. Sat=6
    final int leadingEmpty = month.weekday % 7;
    final int totalUsed = leadingEmpty + daysInMonth;
    final int totalRows = (totalUsed / 7).ceil();
    final int totalCells = totalRows * 7;

    return List<DateTime?>.generate(totalCells, (index) {
      final dayNum = index - leadingEmpty + 1;
      if (dayNum < 1 || dayNum > daysInMonth) return null;
      return DateTime(month.year, month.month, dayNum);
    });
  }

  void _onCellTap(DateTime date) {
    final key = _dayKey(date);
    final existing = _entries[key];
    if (existing != null) {
      _showEntryDetail(existing);
      return;
    }

    if (widget.onAddPhotoRequested != null) {
      widget.onAddPhotoRequested!(date);
      return;
    }

    _showAddPhotoSheet(date);
  }

  void _showAddPhotoSheet(DateTime date) {
    final captionCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      backgroundColor: _paperColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('EEEE, MMM d, yyyy').format(date).toUpperCase(),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: _inkColor,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: captionCtrl,
                decoration: InputDecoration(
                  hintText: 'Add a short memory caption (optional)...',
                  hintStyle: TextStyle(color: _inkColor.withValues(alpha: 0.45)),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.7),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _inkColor),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Pick a sample photo tile (camera/gallery hooks in next):',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _sampleMoments.map((sample) {
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _entries[_dayKey(date)] = PhotoDayEntry(
                          date: date,
                          placeholderColor: sample.color,
                          placeholderIcon: sample.icon,
                          caption: captionCtrl.text.trim().isEmpty
                              ? sample.label
                              : captionCtrl.text.trim(),
                        );
                      });
                      Navigator.pop(ctx);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 96,
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: sample.color,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _inkColor, width: 1),
                      ),
                      child: Column(
                        children: [
                          Icon(sample.icon, color: _inkColor, size: 22),
                          const SizedBox(height: 4),
                          Text(
                            sample.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _inkColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    ).whenComplete(captionCtrl.dispose);
  }

  void _showEntryDetail(PhotoDayEntry entry) {
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: _paperColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _inkColor, width: 1.5),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        DateFormat('MMM d, yyyy').format(entry.date).toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                          color: _inkColor,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: _inkColor),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: _inkColor, width: 1.2),
                      ),
                      child: _buildPhotoVisual(entry, iconSize: 56),
                    ),
                  ),
                  if (entry.caption != null && entry.caption!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      entry.caption!,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: _inkColor,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () {
                        setState(() => _entries.remove(_dayKey(entry.date)));
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                      label: const Text(
                        'Remove',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPhotoVisual(PhotoDayEntry entry, {double iconSize = 26}) {
    if (entry.imageUrl != null && entry.imageUrl!.isNotEmpty) {
      return Image.network(entry.imageUrl!, fit: BoxFit.cover);
    }
    return Container(
      color: entry.placeholderColor ?? const Color(0xFFE8DFD1),
      child: Center(
        child: Icon(
          entry.placeholderIcon ?? Icons.photo_outlined,
          size: iconSize,
          color: _inkColor.withValues(alpha: 0.75),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _deskColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth >= 720;
            return isWide
                ? _buildFlatLaySpread(constraints)
                : _buildMobileNotepad(constraints);
          },
        ),
      ),
    );
  }

  /// Header: Bold "SEPTEMBER 2025" + compact month scroll button right beside it.
  Widget _buildMonthHeader({required bool compact}) {
    final title = DateFormat('MMMM yyyy').format(_selectedMonth).toUpperCase();
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 22 : 30,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
              height: 1.05,
              color: _inkColor,
            ),
          ),
        ),
        const SizedBox(width: 10),
        // Little month scroll button beside the month title
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _showMonthScrollPicker,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _inkColor.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _inkColor.withValues(alpha: 0.35)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.unfold_more_rounded, size: 18, color: _inkColor),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Tablet / Laptop: Two-page flat-lay bullet journal spread matching the photo.
  Widget _buildFlatLaySpread(BoxConstraints constraints) {
    final slots = _buildMonthSlots(_selectedMonth);
    final int rowCount = slots.length ~/ 7;
    final int leftPageNum = (_selectedMonth.month * 2) + 34;
    final int rightPageNum = leftPageNum + 1;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080, maxHeight: 740),
          child: Container(
            decoration: BoxDecoration(
              color: _paperColor,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: CustomPaint(
                painter: _DotGridPainter(dotColor: _dotColor),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Title spanning across the top of the spread
                      Row(
                        children: [
                          if (Navigator.canPop(context))
                            IconButton(
                              icon: const Icon(Icons.arrow_back_ios_new,
                                  size: 18, color: _inkColor),
                              onPressed: () => Navigator.pop(context),
                            ),
                          Expanded(
                            child: Center(child: _buildMonthHeader(compact: false)),
                          ),
                          const SizedBox(width: 24),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Two-page spread body
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // LEFT PAGE: SUN MON TUE WED (4 columns)
                            Expanded(
                              flex: 4,
                              child: _buildSpreadGrid(
                                slots: slots,
                                rowCount: rowCount,
                                colStart: 0,
                                colCount: 4,
                              ),
                            ),
                            // Center spine crease
                            Container(
                              width: 18,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.09),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                            // RIGHT PAGE: THU FRI SAT (3 columns) + vertical notes strip
                            Expanded(
                              flex: 4,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: _buildSpreadGrid(
                                      slots: slots,
                                      rowCount: rowCount,
                                      colStart: 4,
                                      colCount: 3,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 1,
                                    child: _buildVerticalNotesStrip(),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Page numbers at bottom corners
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$leftPageNum',
                            style: TextStyle(
                              fontSize: 11,
                              color: _inkColor.withValues(alpha: 0.5),
                            ),
                          ),
                          Text(
                            '$rightPageNum',
                            style: TextStyle(
                              fontSize: 11,
                              color: _inkColor.withValues(alpha: 0.5),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpreadGrid({
    required List<DateTime?> slots,
    required int rowCount,
    required int colStart,
    required int colCount,
  }) {
    return Column(
      children: [
        // Weekday labels
        Row(
          children: List.generate(colCount, (c) {
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  _weekdays[colStart + c],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: _inkColor,
                  ),
                ),
              ),
            );
          }),
        ),
        // Rows of day cells
        Expanded(
          child: Column(
            children: List.generate(rowCount, (r) {
              return Expanded(
                child: Row(
                  children: List.generate(colCount, (c) {
                    final date = slots[r * 7 + (colStart + c)];
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(1.5),
                        child: _buildDayCell(date),
                      ),
                    );
                  }),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildVerticalNotesStrip() {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 4),
          child: Text(
            'NOTES',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: _inkColor,
            ),
          ),
        ),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              border: Border.all(color: _inkColor, width: 1.1),
              color: Colors.white.withValues(alpha: 0.25),
            ),
            child: TextField(
              controller: _notesController,
              maxLines: null,
              expands: true,
              style: const TextStyle(
                fontSize: 12,
                height: 1.45,
                color: _inkColor,
              ),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Month highlights...',
                hintStyle: TextStyle(
                  fontSize: 11,
                  color: _inkColor.withValues(alpha: 0.35),
                ),
              ),
              onChanged: (val) {
                _monthNotes[_monthKey(_selectedMonth)] = val;
                widget.onNotesChanged?.call(
                  _selectedMonth.year,
                  _selectedMonth.month,
                  val,
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  /// Mobile: Spiral-bound top-flip notepad layout.
  Widget _buildMobileNotepad(BoxConstraints constraints) {
    final slots = _buildMonthSlots(_selectedMonth);
    final int rowCount = slots.length ~/ 7;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      child: Column(
        children: [
          // Spiral wire binding across the top
          _buildSpiralRings(),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: _paperColor,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(14),
                  top: Radius.circular(4),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(14),
                  top: Radius.circular(4),
                ),
                child: CustomPaint(
                  painter: _DotGridPainter(dotColor: _dotColor),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (Navigator.canPop(context))
                              IconButton(
                                icon: const Icon(Icons.arrow_back_ios_new,
                                    size: 18, color: _inkColor),
                                onPressed: () => Navigator.pop(context),
                              ),
                            Expanded(
                              child: Center(
                                child: _buildMonthHeader(compact: true),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        // Weekday headers
                        Row(
                          children: _weekdays.map((day) {
                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  day,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: _inkColor,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        // 7-column calendar grid
                        ...List.generate(rowCount, (r) {
                          return Row(
                            children: List.generate(7, (c) {
                              final date = slots[r * 7 + c];
                              return Expanded(
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.all(1.2),
                                    child: _buildDayCell(date, compact: true),
                                  ),
                                ),
                              );
                            }),
                          );
                        }),
                        const SizedBox(height: 14),
                        // Monthly notes strip below on mobile
                        Container(
                          height: 110,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            border: Border.all(color: _inkColor, width: 1.1),
                            color: Colors.white.withValues(alpha: 0.3),
                          ),
                          child: TextField(
                            controller: _notesController,
                            maxLines: null,
                            expands: true,
                            style: const TextStyle(
                              fontSize: 13,
                              color: _inkColor,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: 'Monthly notes & highlights...',
                              hintStyle: TextStyle(
                                fontSize: 12,
                                color: _inkColor.withValues(alpha: 0.4),
                              ),
                            ),
                            onChanged: (val) {
                              _monthNotes[_monthKey(_selectedMonth)] = val;
                              widget.onNotesChanged?.call(
                                _selectedMonth.year,
                                _selectedMonth.month,
                                val,
                              );
                            },
                          ),
                        ),
                      ],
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

  Widget _buildSpiralRings() {
    return SizedBox(
      height: 18,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(11, (_) {
          return Container(
            width: 10,
            height: 18,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFB38728), Color(0xFFFBF5B7), Color(0xFFAA771C)],
              ),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: const Color(0xFF6B4C11), width: 0.8),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildDayCell(DateTime? date, {bool compact = false}) {
    if (date == null) {
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: _inkColor.withValues(alpha: 0.45), width: 0.9),
          color: _lineColor.withValues(alpha: 0.2),
        ),
      );
    }

    final entry = _entries[_dayKey(date)];
    final isToday = DateUtils.isSameDay(date, DateTime.now());

    return InkWell(
      onTap: () => _onCellTap(date),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(
            color: isToday ? const Color(0xFFB04A2F) : _inkColor,
            width: isToday ? 1.8 : 1.0,
          ),
          color: Colors.white.withValues(alpha: 0.35),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (entry != null)
              _buildPhotoVisual(entry, iconSize: compact ? 18 : 26)
            else
              Center(
                child: Icon(
                  Icons.add,
                  size: compact ? 14 : 18,
                  color: _inkColor.withValues(alpha: 0.22),
                ),
              ),
            Positioned(
              top: 2,
              left: 3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                decoration: BoxDecoration(
                  color: entry != null
                      ? _paperColor.withValues(alpha: 0.78)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '${date.day}',
                  style: TextStyle(
                    fontSize: compact ? 9 : 10,
                    fontWeight: FontWeight.w700,
                    color: isToday ? const Color(0xFFB04A2F) : _inkColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Subtle bullet-journal dot-grid painter.
class _DotGridPainter extends CustomPainter {
  final Color dotColor;
  const _DotGridPainter({required this.dotColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = dotColor;
    const double spacing = 16;
    for (double y = spacing; y < size.height; y += spacing) {
      for (double x = spacing; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 0.9, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) =>
      oldDelegate.dotColor != dotColor;
}
