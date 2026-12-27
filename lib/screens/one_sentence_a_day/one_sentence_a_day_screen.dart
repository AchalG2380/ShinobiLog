import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class OneSentenceADayScreen extends StatefulWidget {
  final DateTime? initialMonth;

  /// Optional initial sentences keyed by `yyyy-MM-dd`.
  final Map<String, String>? initialEntries;

  /// Optional callback for backend persistence when a day's sentence changes.
  final void Function(DateTime date, String sentence)? onSentenceChanged;

  const OneSentenceADayScreen({
    super.key,
    this.initialMonth,
    this.initialEntries,
    this.onSentenceChanged,
  });

  @override
  State<OneSentenceADayScreen> createState() => _OneSentenceADayScreenState();
}

class _OneSentenceADayScreenState extends State<OneSentenceADayScreen> {
  static const Color _paperColor = Color(0xFFFAF6EE);
  static const Color _deskColor = Color(0xFF8C6239);
  static const Color _inkColor = Color(0xFF1F1D1A);
  static const Color _dotColor = Color(0xFFD6CFC2);
  static const Color _dayHighlight = Color(0xFFD3D2EE);
  static const Color _todayAccent = Color(0xFFB04A2F);

  late DateTime _selectedMonth;
  late Map<String, String> _entries;
  final Map<int, TextEditingController> _dayControllers = {};

  @override
  void initState() {
    super.initState();
    final now = widget.initialMonth ?? DateTime.now();
    _selectedMonth = DateTime(now.year, now.month, 1);
    _entries = Map<String, String>.from(widget.initialEntries ?? {});
    _syncControllersForMonth();
  }

  @override
  void dispose() {
    for (final ctrl in _dayControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  String _dayKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  void _syncControllersForMonth() {
    final daysInMonth =
        DateUtils.getDaysInMonth(_selectedMonth.year, _selectedMonth.month);
    for (final ctrl in _dayControllers.values) {
      ctrl.dispose();
    }
    _dayControllers.clear();

    for (int d = 1; d <= daysInMonth; d++) {
      final date = DateTime(_selectedMonth.year, _selectedMonth.month, d);
      _dayControllers[d] = TextEditingController(
        text: _entries[_dayKey(date)] ?? '',
      );
    }
  }

  void _changeMonth(DateTime newMonth) {
    final normalized = DateTime(newMonth.year, newMonth.month, 1);
    if (normalized == _selectedMonth) return;
    setState(() {
      _selectedMonth = normalized;
      _syncControllersForMonth();
    });
  }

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _deskColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth >= 720;
            return isWide ? _buildFlatLaySpread() : _buildMobileNotepad();
          },
        ),
      ),
    );
  }

  Widget _buildHeader({required bool compact}) {
    final monthLabel =
        DateFormat('MMMM yyyy').format(_selectedMonth).toUpperCase();

    return Column(
      crossAxisAlignment:
          compact ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          'ONE LINE A DAY',
          style: TextStyle(
            fontSize: compact ? 22 : 26,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.0,
            color: _inkColor,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              monthLabel,
              style: TextStyle(
                fontSize: compact ? 12 : 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                color: _inkColor.withValues(alpha: 0.72),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: _showMonthScrollPicker,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: _inkColor.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _inkColor.withValues(alpha: 0.35)),
                ),
                child: const Icon(
                  Icons.unfold_more_rounded,
                  size: 16,
                  color: _inkColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Tablet / Laptop: Two-page flat-lay bullet journal spread.
  Widget _buildFlatLaySpread() {
    final daysInMonth =
        DateUtils.getDaysInMonth(_selectedMonth.year, _selectedMonth.month);
    final int splitDay = (daysInMonth / 2).ceil(); // e.g., 15 for 30 days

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
                painter: const _DotGridPainter(dotColor: _dotColor),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // LEFT PAGE: Header + Days 1..splitDay
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (Navigator.canPop(context))
                                  IconButton(
                                    icon: const Icon(Icons.arrow_back_ios_new,
                                        size: 18, color: _inkColor),
                                    onPressed: () => Navigator.pop(context),
                                  ),
                                Expanded(child: _buildHeader(compact: false)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Expanded(
                              child: ListView.builder(
                                itemCount: splitDay,
                                itemBuilder: (_, idx) => _buildDayRow(idx + 1),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Center spine crease
                      Container(
                        width: 22,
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
                      // RIGHT PAGE: Days (splitDay + 1)..daysInMonth + subtle line-art footer
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 10),
                            Expanded(
                              child: ListView.builder(
                                itemCount: daysInMonth - splitDay,
                                itemBuilder: (_, idx) =>
                                    _buildDayRow(splitDay + idx + 1),
                              ),
                            ),
                            SizedBox(
                              height: 44,
                              child: CustomPaint(
                                painter: _MountainLinePainter(
                                  color: _inkColor.withValues(alpha: 0.55),
                                ),
                              ),
                            ),
                          ],
                        ),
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

  /// Mobile: Spiral-bound top-flip notepad layout.
  Widget _buildMobileNotepad() {
    final daysInMonth =
        DateUtils.getDaysInMonth(_selectedMonth.year, _selectedMonth.month);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      child: Column(
        children: [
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
                  painter: const _DotGridPainter(dotColor: _dotColor),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                        child: Row(
                          children: [
                            if (Navigator.canPop(context))
                              IconButton(
                                icon: const Icon(Icons.arrow_back_ios_new,
                                    size: 18, color: _inkColor),
                                onPressed: () => Navigator.pop(context),
                              ),
                            Expanded(
                              child: Center(child: _buildHeader(compact: true)),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
                          itemCount: daysInMonth,
                          itemBuilder: (_, idx) => _buildDayRow(idx + 1),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayRow(int day) {
    final date = DateTime(_selectedMonth.year, _selectedMonth.month, day);
    final isToday = DateUtils.isSameDay(date, DateTime.now());
    final controller = _dayControllers[day]!;

    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: _inkColor.withValues(alpha: 0.08),
            width: 0.8,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Pastel vertical highlight column with day number (matching photo)
          Container(
            width: 30,
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: isToday
                  ? _todayAccent.withValues(alpha: 0.22)
                  : _dayHighlight,
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(
              '$day',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isToday ? _todayAccent : _inkColor,
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Inline one-sentence input
          Expanded(
            child: TextField(
              controller: controller,
              maxLines: 1,
              textInputAction: TextInputAction.done,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: _inkColor,
              ),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 7),
                border: InputBorder.none,
                hintText: isToday ? 'Write today\'s sentence...' : '',
                hintStyle: TextStyle(
                  fontSize: 12.5,
                  color: _inkColor.withValues(alpha: 0.35),
                ),
              ),
              onChanged: (val) {
                _entries[_dayKey(date)] = val;
                widget.onSentenceChanged?.call(date, val);
              },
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
}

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

class _MountainLinePainter extends CustomPainter {
  final Color color;
  const _MountainLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(0, size.height * 0.85)
      ..lineTo(size.width * 0.14, size.height * 0.38)
      ..lineTo(size.width * 0.28, size.height * 0.78)
      ..lineTo(size.width * 0.46, size.height * 0.18)
      ..lineTo(size.width * 0.64, size.height * 0.75)
      ..lineTo(size.width * 0.80, size.height * 0.34)
      ..lineTo(size.width, size.height * 0.82);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MountainLinePainter oldDelegate) =>
      oldDelegate.color != color;
}
