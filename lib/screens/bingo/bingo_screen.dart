import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// UI model for a single Bingo cell.
class BingoCellData {
  final String text;
  final bool isStarred;

  const BingoCellData({
    this.text = '',
    this.isStarred = false,
  });

  BingoCellData copyWith({String? text, bool? isStarred}) {
    return BingoCellData(
      text: text ?? this.text,
      isStarred: isStarred ?? this.isStarred,
    );
  }
}

class BingoScreen extends StatefulWidget {
  final int? initialYear;
  final DateTime? initialMonth;

  const BingoScreen({
    super.key,
    this.initialYear,
    this.initialMonth,
  });

  @override
  State<BingoScreen> createState() => _BingoScreenState();
}

class _BingoScreenState extends State<BingoScreen> {
  static const Color _paperColor = Color(0xFFFAF6EE);
  static const Color _deskColor = Color(0xFF8C6239);
  static const Color _inkColor = Color(0xFF1F1D1A);
  static const Color _dotColor = Color(0xFFD6CFC2);
  static const Color _yearlyStarColor = Color(0xFF9AC592); // sage green
  static const Color _monthlyStarColor = Color(0xFF9BB4EC); // periwinkle blue

  static const int _gridSize = 5;

  late int _selectedYear;
  late DateTime _selectedMonth;
  late PageController _mobilePageController;
  int _mobilePageIndex = 0;

  // Keyed by year string e.g. '2026'
  final Map<String, List<BingoCellData>> _yearlyBoards = {};
  // Keyed by 'yyyy-MM'
  final Map<String, List<BingoCellData>> _monthlyBoards = {};

  @override
  void initState() {
    super.initState();
    final now = widget.initialMonth ?? DateTime.now();
    _selectedYear = widget.initialYear ?? now.year;
    _selectedMonth = DateTime(now.year, now.month, 1);
    _mobilePageController = PageController();
  }

  @override
  void dispose() {
    _mobilePageController.dispose();
    super.dispose();
  }

  List<BingoCellData> _getYearlyCells() {
    final key = '$_selectedYear';
    return _yearlyBoards.putIfAbsent(key, () {
      final list = List<BingoCellData>.generate(
        _gridSize * _gridSize,
        (_) => const BingoCellData(),
      );
      // Starter examples so the board feels alive on first open
      list[0] = const BingoCellData(text: 'Learn Python language');
      list[6] = const BingoCellData(
        text: 'Go on a solo movie date',
        isStarred: true,
      );
      list[12] = const BingoCellData(text: 'Read 12 books');
      list[18] = const BingoCellData(text: 'Take a weekend trip');
      return list;
    });
  }

  List<BingoCellData> _getMonthlyCells() {
    final key = DateFormat('yyyy-MM').format(_selectedMonth);
    return _monthlyBoards.putIfAbsent(key, () {
      final list = List<BingoCellData>.generate(
        _gridSize * _gridSize,
        (_) => const BingoCellData(),
      );
      list[1] = const BingoCellData(
        text: 'Cook a new recipe',
        isStarred: true,
      );
      list[7] = const BingoCellData(text: 'Go on a solo movie date');
      list[11] = const BingoCellData(text: 'Finish a mini project');
      return list;
    });
  }

  int _countBingos(List<BingoCellData> cells) {
    int count = 0;
    // Rows
    for (int r = 0; r < _gridSize; r++) {
      if (List.generate(_gridSize, (c) => cells[r * _gridSize + c].isStarred)
          .every((v) => v)) {
        count++;
      }
    }
    // Columns
    for (int c = 0; c < _gridSize; c++) {
      if (List.generate(_gridSize, (r) => cells[r * _gridSize + c].isStarred)
          .every((v) => v)) {
        count++;
      }
    }
    // Diagonals
    if (List.generate(_gridSize, (i) => cells[i * _gridSize + i].isStarred)
        .every((v) => v)) {
      count++;
    }
    if (List.generate(
      _gridSize,
      (i) => cells[i * _gridSize + (_gridSize - 1 - i)].isStarred,
    ).every((v) => v)) {
      count++;
    }
    return count;
  }

  Future<void> _editCell({
    required List<BingoCellData> board,
    required int index,
  }) async {
    final current = board[index];
    final controller = TextEditingController(text: current.text);

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _paperColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _inkColor, width: 1.4),
        ),
        title: const Text(
          'BINGO GOAL',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.3,
            color: _inkColor,
          ),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          textInputAction: TextInputAction.done,
          onSubmitted: (val) => Navigator.pop(ctx, val),
          decoration: InputDecoration(
            hintText: 'e.g. Go on a solo movie date',
            hintStyle: TextStyle(color: _inkColor.withValues(alpha: 0.4)),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _inkColor),
            ),
          ),
        ),
        actions: [
          if (current.text.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.pop(ctx, ''),
              child: const Text(
                'Clear',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: _inkColor)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _inkColor,
              foregroundColor: _paperColor,
            ),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    controller.dispose();
    if (result == null) return;

    final trimmed = result.trim();
    setState(() {
      board[index] = BingoCellData(
        text: trimmed,
        isStarred: trimmed.isEmpty ? false : current.isStarred,
      );
    });
  }

  void _onCellTap({
    required List<BingoCellData> board,
    required int index,
  }) {
    final current = board[index];
    if (current.text.trim().isEmpty) {
      _editCell(board: board, index: index);
      return;
    }
    setState(() {
      board[index] = current.copyWith(isStarred: !current.isStarred);
    });
  }

  Future<void> _showYearScrollPicker() async {
    final int baseYear = DateTime.now().year - 5;
    final List<int> years = List.generate(11, (i) => baseYear + i);
    int tempYear = _selectedYear;
    final controller = FixedExtentScrollController(
      initialItem: years.indexOf(tempYear).clamp(0, years.length - 1),
    );

    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _paperColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _inkColor, width: 1.5),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'SELECT YEAR',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                    color: _inkColor,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 160,
                  child: ListWheelScrollView.useDelegate(
                    controller: controller,
                    itemExtent: 38,
                    physics: const FixedExtentScrollPhysics(),
                    onSelectedItemChanged: (idx) => tempYear = years[idx],
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: years.length,
                      builder: (_, idx) => Center(
                        child: Text(
                          '${years[idx]}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: _inkColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel',
                          style: TextStyle(color: _inkColor)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _inkColor,
                        foregroundColor: _paperColor,
                      ),
                      onPressed: () => Navigator.pop(ctx, tempYear),
                      child: const Text('Go'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    controller.dispose();
    if (picked != null) {
      setState(() => _selectedYear = picked);
    }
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
      builder: (ctx) => Dialog(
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
                const SizedBox(height: 14),
                SizedBox(
                  height: 165,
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
                            builder: (_, idx) => Center(
                              child: Text(
                                DateFormat('MMMM')
                                    .format(DateTime(2025, idx + 1))
                                    .toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _inkColor,
                                ),
                              ),
                            ),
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
                            builder: (_, idx) => Center(
                              child: Text(
                                '${years[idx]}',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _inkColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel',
                          style: TextStyle(color: _inkColor)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _inkColor,
                        foregroundColor: _paperColor,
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
      ),
    );

    yearController.dispose();
    monthController.dispose();
    if (picked != null) {
      setState(() => _selectedMonth = picked);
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

  /// Bigger screens: Yearly Bingo on the left page, Monthly Bingo on the right page.
  Widget _buildFlatLaySpread() {
    final yearlyCells = _getYearlyCells();
    final monthlyCells = _getMonthlyCells();

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100, maxHeight: 740),
          child: Container(
            decoration: BoxDecoration(
              color: _paperColor,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.34),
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
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // LEFT PAGE: Yearly Bingo
                      Expanded(
                        child: _buildBingoBoardPage(
                          title: '$_selectedYear BINGO',
                          onPickPeriod: _showYearScrollPicker,
                          cells: yearlyCells,
                          starColor: _yearlyStarColor,
                          compact: false,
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
                      // RIGHT PAGE: Monthly Bingo
                      Expanded(
                        child: _buildBingoBoardPage(
                          title:
                              '${DateFormat('MMMM').format(_selectedMonth).toUpperCase()} BINGO',
                          onPickPeriod: _showMonthScrollPicker,
                          cells: monthlyCells,
                          starColor: _monthlyStarColor,
                          compact: false,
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

  /// Mobile: Spiral notepad with Yearly & Monthly Bingo on separate swipeable pages.
  Widget _buildMobileNotepad() {
    final yearlyCells = _getYearlyCells();
    final monthlyCells = _getMonthlyCells();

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
                      const SizedBox(height: 12),
                      // Page toggle: Yearly vs Monthly
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: _inkColor.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                              color: _inkColor.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildMobilePageTab('Yearly', 0),
                            _buildMobilePageTab('Monthly', 1),
                          ],
                        ),
                      ),
                      Expanded(
                        child: PageView(
                          controller: _mobilePageController,
                          onPageChanged: (idx) =>
                              setState(() => _mobilePageIndex = idx),
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(14, 10, 14, 72),
                              child: _buildBingoBoardPage(
                                title: '$_selectedYear BINGO',
                                onPickPeriod: _showYearScrollPicker,
                                cells: yearlyCells,
                                starColor: _yearlyStarColor,
                                compact: true,
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(14, 10, 14, 72),
                              child: _buildBingoBoardPage(
                                title:
                                    '${DateFormat('MMMM').format(_selectedMonth).toUpperCase()} BINGO',
                                onPickPeriod: _showMonthScrollPicker,
                                cells: monthlyCells,
                                starColor: _monthlyStarColor,
                                compact: true,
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
        ],
      ),
    );
  }

  Widget _buildMobilePageTab(String label, int index) {
    final active = _mobilePageIndex == index;
    return GestureDetector(
      onTap: () {
        _mobilePageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: active ? _inkColor : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: active ? _paperColor : _inkColor,
          ),
        ),
      ),
    );
  }

  Widget _buildBingoBoardPage({
    required String title,
    required VoidCallback onPickPeriod,
    required List<BingoCellData> cells,
    required Color starColor,
    required bool compact,
  }) {
    final starredCount = cells.where((c) => c.isStarred).length;
    final bingoCount = _countBingos(cells);

    return Column(
      children: [
        // Scrapbook-style header + period scroll button
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.star, size: compact ? 16 : 20, color: starColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 18 : 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                  color: _inkColor,
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: onPickPeriod,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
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
        const SizedBox(height: 4),
        Text(
          bingoCount > 0
              ? '$starredCount/25 starred · $bingoCount ${bingoCount == 1 ? 'BINGO' : 'BINGOS'}!'
              : '$starredCount/25 starred · Tap to star, hold to edit',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: _inkColor.withValues(alpha: 0.58),
          ),
        ),
        const SizedBox(height: 10),
        // 5x5 Bingo Grid
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: _inkColor, width: 1.4),
                  color: Colors.white.withValues(alpha: 0.3),
                ),
                child: Column(
                  children: List.generate(_gridSize, (r) {
                    return Expanded(
                      child: Row(
                        children: List.generate(_gridSize, (c) {
                          final idx = r * _gridSize + c;
                          final cell = cells[idx];
                          return Expanded(
                            child: InkWell(
                              onTap: () => _onCellTap(board: cells, index: idx),
                              onLongPress: () =>
                                  _editCell(board: cells, index: idx),
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: _inkColor.withValues(alpha: 0.7),
                                    width: 0.7,
                                  ),
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (cell.isStarred)
                                      Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: CustomPaint(
                                          size: const Size.square(68),
                                          painter: _WatercolorStarPainter(
                                            color: starColor
                                                .withValues(alpha: 0.65),
                                          ),
                                        ),
                                      ),
                                    Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: cell.text.isEmpty
                                          ? Icon(
                                              Icons.add,
                                              size: compact ? 13 : 15,
                                              color: _inkColor
                                                  .withValues(alpha: 0.2),
                                            )
                                          : Text(
                                              cell.text,
                                              textAlign: TextAlign.center,
                                              maxLines: 4,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: compact ? 9.5 : 10.5,
                                                fontWeight: FontWeight.w700,
                                                height: 1.15,
                                                color: _inkColor,
                                              ),
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ],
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

/// Paints a soft hand-painted star behind achieved bingo goals.
class _WatercolorStarPainter extends CustomPainter {
  final Color color;
  const _WatercolorStarPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final outerR = math.min(cx, cy);
    final innerR = outerR * 0.42;

    final path = Path();
    for (int i = 0; i < 10; i++) {
      final angle = -math.pi / 2 + (i * math.pi / 5);
      final r = i.isEven ? outerR : innerR;
      final x = cx + r * math.cos(angle);
      final y = cy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WatercolorStarPainter oldDelegate) =>
      oldDelegate.color != color;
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
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) => false;
}
