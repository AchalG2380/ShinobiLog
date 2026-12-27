import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// UI model for a single win / achievement sticky note.
class AchievementNote {
  final String id;
  final String text;
  final DateTime createdAt;
  final Color color;
  final double tilt;

  const AchievementNote({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.color,
    this.tilt = 0,
  });
}

class AchievementCornerScreen extends StatefulWidget {
  final List<AchievementNote>? initialWins;
  final void Function(AchievementNote note)? onWinAdded;
  final void Function(String id)? onWinRemoved;

  const AchievementCornerScreen({
    super.key,
    this.initialWins,
    this.onWinAdded,
    this.onWinRemoved,
  });

  @override
  State<AchievementCornerScreen> createState() =>
      _AchievementCornerScreenState();
}

class _AchievementCornerScreenState extends State<AchievementCornerScreen>
    with SingleTickerProviderStateMixin {
  static const Color _paperColor = Color(0xFFFAF6EE);
  static const Color _deskColor = Color(0xFF8C6239);
  static const Color _inkColor = Color(0xFF1F1D1A);
  static const Color _dotColor = Color(0xFFD6CFC2);

  static const List<Color> _stickyColors = [
    Color(0xFFFFF3B0), // warm butter yellow
    Color(0xFFFFD6E0), // soft blush pink
    Color(0xFFD8F3DC), // mint green
    Color(0xFFE0D7FF), // soft lavender
    Color(0xFFFFDFC4), // peach
  ];

  late List<AchievementNote> _wins;
  late TextEditingController _noteController;
  late AnimationController _dropController;

  int _selectedColorIndex = 0;
  bool _isAnimatingDrop = false;
  Color _droppingColor = _stickyColors[0];
  String _droppingText = '';

  @override
  void initState() {
    super.initState();
    _wins = List<AchievementNote>.from(widget.initialWins ?? []);
    _noteController = TextEditingController();
    _dropController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
  }

  @override
  void dispose() {
    _noteController.dispose();
    _dropController.dispose();
    super.dispose();
  }

  Future<void> _submitAchievement() async {
    final text = _noteController.text.trim();
    if (text.isEmpty || _isAnimatingDrop) return;

    final color = _stickyColors[_selectedColorIndex];
    setState(() {
      _isAnimatingDrop = true;
      _droppingColor = color;
      _droppingText = text;
      _noteController.clear();
    });

    await _dropController.forward(from: 0);

    final rng = math.Random(_wins.length + text.hashCode);
    final newNote = AchievementNote(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      text: text,
      createdAt: DateTime.now(),
      color: color,
      tilt: (rng.nextDouble() - 0.5) * 0.28,
    );

    if (!mounted) return;
    setState(() {
      _wins.add(newNote);
      _isAnimatingDrop = false;
      _selectedColorIndex = (_selectedColorIndex + 1) % _stickyColors.length;
    });
    widget.onWinAdded?.call(newNote);
  }

  void _openReadWinsDialog() {
    if (_wins.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Dialog(
              backgroundColor: _paperColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: _inkColor, width: 1.5),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680, maxHeight: 560),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.auto_awesome, color: _inkColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'YOUR WINS (${_wins.length})',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.4,
                                color: _inkColor,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: _inkColor),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const Divider(color: Colors.black26),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _wins.isEmpty
                            ? const Center(
                                child: Text(
                                  'No wins left in the jar.',
                                  style: TextStyle(color: Colors.black54),
                                ),
                              )
                            : GridView.builder(
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 210,
                                  mainAxisSpacing: 14,
                                  crossAxisSpacing: 14,
                                  childAspectRatio: 1.0,
                                ),
                                itemCount: _wins.length,
                                itemBuilder: (_, idx) {
                                  // Show newest wins first
                                  final win = _wins[_wins.length - 1 - idx];
                                  return Transform.rotate(
                                    angle: win.tilt * 0.25,
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: win.color,
                                        borderRadius: BorderRadius.circular(4),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.14),
                                            blurRadius: 6,
                                            offset: const Offset(2, 4),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                DateFormat('MMM d')
                                                    .format(win.createdAt)
                                                    .toUpperCase(),
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  color: _inkColor
                                                      .withValues(alpha: 0.6),
                                                ),
                                              ),
                                              InkWell(
                                                onTap: () {
                                                  setState(() {
                                                    _wins.removeWhere(
                                                        (w) => w.id == win.id);
                                                  });
                                                  setDialogState(() {});
                                                  widget.onWinRemoved
                                                      ?.call(win.id);
                                                },
                                                child: Icon(
                                                  Icons.close,
                                                  size: 15,
                                                  color: _inkColor
                                                      .withValues(alpha: 0.55),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Expanded(
                                            child: SingleChildScrollView(
                                              child: Text(
                                                win.text,
                                                style: const TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w600,
                                                  height: 1.35,
                                                  color: _inkColor,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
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
            return isWide ? _buildFlatLaySpread() : _buildMobileLayout();
          },
        ),
      ),
    );
  }

  /// Wide screen: Journal laying flat on the table, sticky notepad on the left,
  /// glass jar placed on the right page.
  Widget _buildFlatLaySpread() {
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
                  padding: const EdgeInsets.fromLTRB(26, 20, 26, 20),
                  child: Column(
                    children: [
                      const Text(
                        'ACHIEVEMENT CORNER',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.0,
                          color: _inkColor,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // LEFT PAGE: "Add an Achievement" sticky-note pad
                            Expanded(
                              child: Center(
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 340),
                                  child: _buildStickyNotepad(compact: false),
                                ),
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
                            // RIGHT PAGE: Glass Jar + "Read your wins" button
                            Expanded(
                              child: Center(
                                child: _buildJarSection(compact: false),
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

  /// Mobile: Spiral journal laying flat, "Add an Achievement" notepad above the jar.
  Widget _buildMobileLayout() {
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
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 76),
                    child: Column(
                      children: [
                        const Text(
                          'ACHIEVEMENT CORNER',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.6,
                            color: _inkColor,
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Notepad above the jar on mobile
                        _buildStickyNotepad(compact: true),
                        const SizedBox(height: 22),
                        _buildJarSection(compact: true),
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

  Widget _buildStickyNotepad({required bool compact}) {
    final activeColor = _stickyColors[_selectedColorIndex];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'ADD AN ACHIEVEMENT',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            color: _inkColor,
          ),
        ),
        const SizedBox(height: 10),
        // Stacked sticky pad backing
        Stack(
          alignment: Alignment.center,
          children: [
            Transform.translate(
              offset: const Offset(4, 6),
              child: Container(
                height: compact ? 180 : 230,
                decoration: BoxDecoration(
                  color: activeColor.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                      color: _inkColor.withValues(alpha: 0.25), width: 1),
                ),
              ),
            ),
            Container(
              height: compact ? 180 : 230,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              decoration: BoxDecoration(
                color: activeColor,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: _inkColor.withValues(alpha: 0.35)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 10,
                    offset: const Offset(2, 5),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Color dots + subtle tape strip
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: List.generate(_stickyColors.length, (idx) {
                          final selected = idx == _selectedColorIndex;
                          return GestureDetector(
                            onTap: () =>
                                setState(() => _selectedColorIndex = idx),
                            child: Container(
                              margin: const EdgeInsets.only(right: 6),
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: _stickyColors[idx],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _inkColor,
                                  width: selected ? 2.0 : 0.8,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                      Text(
                        DateFormat('MMM d').format(DateTime.now()),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _inkColor.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: TextField(
                      controller: _noteController,
                      maxLines: null,
                      expands: true,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submitAchievement(),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                        color: _inkColor,
                      ),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Write a win, big or small...',
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color: _inkColor.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _inkColor,
                        foregroundColor: _paperColor,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      onPressed: _isAnimatingDrop ? null : _submitAchievement,
                      icon: const Icon(Icons.arrow_downward_rounded, size: 16),
                      label: const Text(
                        'Fold & Drop',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildJarSection({required bool compact}) {
    final double jarWidth = compact ? 200 : 240;
    final double jarHeight = compact ? 245 : 295;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: jarWidth + 30,
          height: jarHeight + 48,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // The glass jar sitting on the journal
              SizedBox(
                width: jarWidth,
                height: jarHeight,
                child: Stack(
                  children: [
                    // Folded sticky notes resting inside the jar
                    Positioned.fill(
                      top: 46,
                      bottom: 14,
                      left: 16,
                      right: 16,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: -6,
                          runSpacing: -8,
                          children: _wins.map((win) {
                            return Transform.rotate(
                              angle: win.tilt,
                              child: _FoldedMiniNote(color: win.color),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    // Glass jar outline & reflections
                    CustomPaint(
                      size: Size(jarWidth, jarHeight),
                      painter: _GlassJarPainter(inkColor: _inkColor),
                    ),
                  ],
                ),
              ),
              // Animated folding & dropping sticky note
              if (_isAnimatingDrop)
                AnimatedBuilder(
                  animation: _dropController,
                  builder: (context, _) {
                    final t = _dropController.value;
                    // Phase 1 (0.0 -> 0.4): fold in half & shrink
                    // Phase 2 (0.4 -> 1.0): drop down into the jar
                    final foldT = (t / 0.4).clamp(0.0, 1.0);
                    final dropT = ((t - 0.4) / 0.6).clamp(0.0, 1.0);
                    final easedDrop = Curves.bounceOut.transform(dropT);

                    final double scaleX = 1.0 - (0.68 * foldT);
                    final double scaleY = 1.0 - (0.72 * foldT);
                    final double topOffset = 8 + (easedDrop * (jarHeight - 95));
                    final double opacity =
                        dropT > 0.85 ? (1.0 - (dropT - 0.85) / 0.15) : 1.0;

                    return Positioned(
                      top: topOffset,
                      child: Opacity(
                        opacity: opacity.clamp(0.0, 1.0),
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..scaleByDouble(scaleX, scaleY, 1.0, 1.0)
                            ..rotateZ(foldT * 0.22),
                          child: Container(
                            width: 140,
                            height: 110,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _droppingColor,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                  color: _inkColor.withValues(alpha: 0.4)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.18),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Text(
                              _droppingText,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _inkColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _wins.isEmpty
              ? 'Your jar is waiting for your first win'
              : '${_wins.length} ${_wins.length == 1 ? 'win' : 'wins'} inside',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: _inkColor.withValues(alpha: 0.65),
          ),
        ),
        // Only show "Read your wins" when there is at least 1 sticky note in the jar
        if (_wins.isNotEmpty) ...[
          const SizedBox(height: 12),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _inkColor,
              foregroundColor: _paperColor,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            onPressed: _openReadWinsDialog,
            icon: const Icon(Icons.auto_awesome, size: 17),
            label: const Text(
              'Read Your Wins',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
          ),
        ],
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

/// Visual representation of a folded sticky note resting inside the jar.
class _FoldedMiniNote extends StatelessWidget {
  final Color color;
  const _FoldedMiniNote({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 22,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: Colors.black38, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 2,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Container(
          height: 1,
          width: 24,
          color: Colors.black26,
        ),
      ),
    );
  }
}

/// Draws a mason-style glass jar with subtle glass shine and rim.
class _GlassJarPainter extends CustomPainter {
  final Color inkColor;
  const _GlassJarPainter({required this.inkColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bodyPath = Path()
      ..moveTo(w * 0.24, h * 0.13)
      ..lineTo(w * 0.76, h * 0.13)
      ..quadraticBezierTo(w * 0.92, h * 0.18, w * 0.92, h * 0.30)
      ..lineTo(w * 0.92, h * 0.88)
      ..quadraticBezierTo(w * 0.92, h * 0.97, w * 0.80, h * 0.97)
      ..lineTo(w * 0.20, h * 0.97)
      ..quadraticBezierTo(w * 0.08, h * 0.97, w * 0.08, h * 0.88)
      ..lineTo(w * 0.08, h * 0.30)
      ..quadraticBezierTo(w * 0.08, h * 0.18, w * 0.24, h * 0.13)
      ..close();

    // Subtle glass tint
    final glassFill = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    canvas.drawPath(bodyPath, glassFill);

    // Jar outline
    final outline = Paint()
      ..color = inkColor.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(bodyPath, outline);

    // Glass rim / neck ring
    final rimRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.20, h * 0.06, w * 0.60, h * 0.07),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      rimRect,
      Paint()..color = const Color(0xFFD9C7A8).withValues(alpha: 0.7),
    );
    canvas.drawRRect(rimRect, outline);

    // Vertical glass highlight
    final shinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.16, h * 0.32),
      Offset(w * 0.16, h * 0.82),
      shinePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _GlassJarPainter oldDelegate) =>
      oldDelegate.inkColor != inkColor;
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
