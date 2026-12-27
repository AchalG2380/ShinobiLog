import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// UI model for a sealed letter to the user's future self.
class FutureLetterEntry {
  final String id;
  final String body;
  final DateTime createdAt;
  final DateTime unlockDate;
  final bool isOpened;

  const FutureLetterEntry({
    required this.id,
    required this.body,
    required this.createdAt,
    required this.unlockDate,
    this.isOpened = false,
  });

  bool get isUnlocked => !DateTime.now().isBefore(
        DateTime(unlockDate.year, unlockDate.month, unlockDate.day),
      );
}

class FutureLetterScreen extends StatefulWidget {
  final List<FutureLetterEntry>? initialLetters;
  final void Function(FutureLetterEntry letter)? onLetterSealed;

  const FutureLetterScreen({
    super.key,
    this.initialLetters,
    this.onLetterSealed,
  });

  @override
  State<FutureLetterScreen> createState() => _FutureLetterScreenState();
}

class _FutureLetterScreenState extends State<FutureLetterScreen>
    with SingleTickerProviderStateMixin {
  static const Color _paperColor = Color(0xFFFAF6EE);
  static const Color _deskColor = Color(0xFF8C6239);
  static const Color _inkColor = Color(0xFF1F1D1A);
  static const Color _dotColor = Color(0xFFD6CFC2);
  static const Color _kraftColor = Color(0xFFB5855A);
  static const Color _kraftDark = Color(0xFF9C6D44);
  static const Color _washiPink = Color(0xFFF2B8C6);
  static const Color _waxRed = Color(0xFF9E2A2B);

  late List<FutureLetterEntry> _letters;
  int _activeIndex = 0;

  bool _isWriting = false;
  bool _isSealingAnimation = false;
  late TextEditingController _letterController;
  late AnimationController _sealController;

  @override
  void initState() {
    super.initState();
    _letters = List<FutureLetterEntry>.from(widget.initialLetters ?? []);
    _letterController = TextEditingController();
    _sealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
  }

  @override
  void dispose() {
    _letterController.dispose();
    _sealController.dispose();
    super.dispose();
  }

  FutureLetterEntry? get _activeLetter =>
      _letters.isEmpty ? null : _letters[_activeIndex];

  void _startWriting() {
    _letterController.clear();
    setState(() => _isWriting = true);
  }

  Future<void> _finishAndSeal() async {
    final text = _letterController.text.trim();
    if (text.isEmpty || _isSealingAnimation) return;

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final defaultDate = DateTime(DateTime.now().year + 1, DateTime.now().month, DateTime.now().day);

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: defaultDate,
      firstDate: DateTime(tomorrow.year, tomorrow.month, tomorrow.day),
      lastDate: DateTime(DateTime.now().year + 25),
      helpText: 'SET UNLOCK DATE (CANNOT BE CHANGED)',
      confirmText: 'LOCK & SEAL',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _inkColor,
              onPrimary: _paperColor,
              surface: _paperColor,
              onSurface: _inkColor,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate == null || !mounted) return;

    // Confirm immutability
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _paperColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _inkColor, width: 1.4),
        ),
        title: const Text(
          'Seal this letter?',
          style: TextStyle(fontWeight: FontWeight.w800, color: _inkColor),
        ),
        content: Text(
          'This letter will stay sealed until ${DateFormat('MMMM d, yyyy').format(pickedDate)}.\n\nOnce sealed, the unlock date cannot be changed.',
          style: const TextStyle(color: _inkColor, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: _inkColor)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _waxRed,
              foregroundColor: _paperColor,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Seal Forever'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isWriting = false;
      _isSealingAnimation = true;
    });

    await _sealController.forward(from: 0);

    final newLetter = FutureLetterEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      body: text,
      createdAt: DateTime.now(),
      unlockDate: pickedDate,
    );

    if (!mounted) return;
    setState(() {
      _letters.add(newLetter);
      _activeIndex = _letters.length - 1;
      _isSealingAnimation = false;
    });
    widget.onLetterSealed?.call(newLetter);
  }

  void _onEnvelopeTap() {
    if (_isWriting || _isSealingAnimation) return;
    final letter = _activeLetter;
    if (letter == null) {
      _startWriting();
      return;
    }

    if (!letter.isUnlocked) {
      final daysLeft = DateTime(
        letter.unlockDate.year,
        letter.unlockDate.month,
        letter.unlockDate.day,
      ).difference(DateTime(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
      )).inDays;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _paperColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: _inkColor, width: 1.4),
          ),
          title: const Row(
            children: [
              Icon(Icons.lock_outline, color: _waxRed),
              SizedBox(width: 8),
              Text(
                'SEALED LETTER',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                  color: _inkColor,
                ),
              ),
            ],
          ),
          content: Text(
            'Patience! This letter unlocks on ${DateFormat('MMMM d, yyyy').format(letter.unlockDate)} ($daysLeft ${daysLeft == 1 ? 'day' : 'days'} left).\n\nThe unlock date is locked and cannot be changed.',
            style: const TextStyle(color: _inkColor, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK', style: TextStyle(color: _inkColor)),
            ),
          ],
        ),
      );
      return;
    }

    // Unlocked: open and read the letter on stationery paper
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFFFFFCF5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _inkColor, width: 1.4),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460, maxHeight: 520),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'WRITTEN ${DateFormat('MMM d, yyyy').format(letter.createdAt).toUpperCase()}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: _inkColor.withValues(alpha: 0.6),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: _inkColor),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(color: Colors.black26),
                Expanded(
                  child: SingleChildScrollView(
                    child: Text(
                      letter.body,
                      style: const TextStyle(
                        fontSize: 15.5,
                        height: 1.65,
                        color: _inkColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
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
            return isWide ? _buildFlatLaySpread() : _buildMobileLayout();
          },
        ),
      ),
    );
  }

  /// Bigger screens: 2-page spread. Left page has the text/details,
  /// Right page has the taped kraft envelope (or writing paper when composing).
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
                  padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // LEFT PAGE: Text, status, unlock date, and actions
                      Expanded(
                        child: _buildLeftTextPage(),
                      ),
                      // Center spine crease
                      Container(
                        width: 24,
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
                      // RIGHT PAGE: Envelope (or writing sheet while composing)
                      Expanded(
                        child: Center(
                          child: _isWriting
                              ? _buildWritingPaper(compact: false)
                              : _buildEnvelopeStage(compact: false),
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

  Widget _buildLeftTextPage() {
    final letter = _activeLetter;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'OPEN IN\nFUTURE',
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              letterSpacing: 3.0,
              height: 1.12,
              color: _inkColor,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: 56,
            height: 2,
            color: _inkColor.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 18),
          Text(
            letter == null
                ? 'Write a letter to your future self. Once you finish, the paper folds into the envelope and seals with a locked unlock date.'
                : letter.isUnlocked
                    ? 'Your letter from ${DateFormat('MMM d, yyyy').format(letter.createdAt)} is ready to be opened!'
                    : 'Sealed on ${DateFormat('MMM d, yyyy').format(letter.createdAt)}.\nLocked until ${DateFormat('MMMM d, yyyy').format(letter.unlockDate)}.',
            style: TextStyle(
              fontSize: 15,
              height: 1.6,
              color: _inkColor.withValues(alpha: 0.8),
            ),
          ),
          if (letter != null) ...[
            const SizedBox(height: 22),
            Text(
              '${letter.unlockDate.year}',
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w300,
                letterSpacing: 10,
                color: _inkColor,
              ),
            ),
          ],
          const SizedBox(height: 28),
          if (!_isWriting && !_isSealingAnimation)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _inkColor,
                    foregroundColor: _paperColor,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  onPressed: _startWriting,
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: Text(
                    letter == null ? 'Write Letter' : 'Write Another',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (_letters.length > 1)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _inkColor,
                      side: const BorderSide(color: _inkColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        _activeIndex = (_activeIndex + 1) % _letters.length;
                      });
                    },
                    child: Text(
                      'Letter ${_activeIndex + 1}/${_letters.length}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// Mobile: Matches the photo — "OPEN IN FUTURE" on top, taped envelope in center,
  /// unlock year/date below, inside the spiral notepad.
  Widget _buildMobileLayout() {
    final letter = _activeLetter;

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
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 82),
                    child: Column(
                      children: [
                        const Text(
                          'OPEN IN\nFUTURE',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 3.0,
                            height: 1.15,
                            color: _inkColor,
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (_isWriting)
                          _buildWritingPaper(compact: true)
                        else
                          _buildEnvelopeStage(compact: true),
                        const SizedBox(height: 16),
                        if (letter != null && !_isWriting) ...[
                          Text(
                            '${letter.unlockDate.year}',
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w300,
                              letterSpacing: 9,
                              color: _inkColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            letter.isUnlocked
                                ? 'Tap envelope to open'
                                : 'Unlocks ${DateFormat('MMM d, yyyy').format(letter.unlockDate)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _inkColor.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                        if (!_isWriting && !_isSealingAnimation) ...[
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _inkColor,
                                  foregroundColor: _paperColor,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                ),
                                onPressed: _startWriting,
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                label: Text(
                                  letter == null
                                      ? 'Write Letter'
                                      : 'Write Another',
                                ),
                              ),
                              if (_letters.length > 1)
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: _inkColor,
                                    side: const BorderSide(color: _inkColor),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _activeIndex =
                                          (_activeIndex + 1) % _letters.length;
                                    });
                                  },
                                  child: Text(
                                      '${_activeIndex + 1}/${_letters.length}'),
                                ),
                            ],
                          ),
                        ],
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

  /// Lined piece of stationery paper for typing the letter.
  Widget _buildWritingPaper({required bool compact}) {
    return Container(
      width: compact ? double.infinity : 370,
      height: compact ? 340 : 420,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF5),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _inkColor.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 12,
            offset: const Offset(2, 6),
          ),
        ],
      ),
      child: CustomPaint(
        painter: const _LinedPaperPainter(lineColor: Color(0xFFE7DFD0)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Dear Future Me,',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontStyle: FontStyle.italic,
                    color: _inkColor.withValues(alpha: 0.75),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18, color: _inkColor),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => setState(() => _isWriting = false),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: TextField(
                controller: _letterController,
                maxLines: null,
                expands: true,
                autofocus: true,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.72,
                  color: _inkColor,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Write everything you want to remember...',
                  hintStyle: TextStyle(
                    fontSize: 13.5,
                    color: _inkColor.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.bottomRight,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _waxRed,
                  foregroundColor: _paperColor,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
                onPressed: _finishAndSeal,
                icon: const Icon(Icons.mail_lock_outlined, size: 16),
                label: const Text(
                  'Fold & Seal',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Kraft envelope taped onto the page with pink washi tape,
  /// plus the fold-and-seal animation when a letter is submitted.
  Widget _buildEnvelopeStage({required bool compact}) {
    final double envW = compact ? 230 : 280;
    final double envH = compact ? 300 : 360;
    final bool hasSealedLetter = _activeLetter != null;

    return GestureDetector(
      onTap: _onEnvelopeTap,
      child: SizedBox(
        width: envW + 20,
        height: envH + 36,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Kraft envelope
            Container(
              width: envW,
              height: envH,
              decoration: BoxDecoration(
                color: _kraftColor,
                borderRadius: BorderRadius.circular(4),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 12,
                    offset: const Offset(3, 6),
                  ),
                ],
              ),
              child: CustomPaint(
                painter: _KraftEnvelopePainter(
                  kraftDark: _kraftDark,
                  inkColor: _inkColor,
                  isSealed: hasSealedLetter && !_isSealingAnimation,
                ),
              ),
            ),
            // Top pink washi tape
            Positioned(
              top: 10,
              child: Container(
                width: envW * 0.62,
                height: 16,
                decoration: BoxDecoration(
                  color: _washiPink.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
            // Bottom pink washi tape
            Positioned(
              bottom: 10,
              child: Container(
                width: envW * 0.62,
                height: 16,
                decoration: BoxDecoration(
                  color: _washiPink.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
            // Wax seal when sealed
            if (hasSealedLetter && !_isSealingAnimation)
              Positioned(
                right: envW * 0.22,
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _waxRed,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF6B1819),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 6,
                        offset: const Offset(1, 3),
                      ),
                    ],
                  ),
                  child: Icon(
                    _activeLetter!.isUnlocked
                        ? Icons.mark_email_read_outlined
                        : Icons.lock_outline,
                    color: _paperColor,
                    size: 18,
                  ),
                ),
              ),
            // Prompt if no letter exists yet
            if (!hasSealedLetter && !_isSealingAnimation)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: _paperColor.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _inkColor, width: 1),
                ),
                child: const Text(
                  'Tap to write a letter',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: _inkColor,
                  ),
                ),
              ),
            // Folding & inserting paper animation
            if (_isSealingAnimation)
              AnimatedBuilder(
                animation: _sealController,
                builder: (context, _) {
                  final t = _sealController.value;
                  // 0.0 -> 0.45: paper folds; 0.45 -> 0.85: slides into envelope;
                  // 0.85 -> 1.0: wax seal stamps on
                  final foldT = (t / 0.45).clamp(0.0, 1.0);
                  final slideT = ((t - 0.45) / 0.4).clamp(0.0, 1.0);
                  final sealT = ((t - 0.85) / 0.15).clamp(0.0, 1.0);

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      if (slideT < 1.0)
                        Transform.translate(
                          offset: Offset(slideT * 45, 0),
                          child: Opacity(
                            opacity: (1.0 - slideT).clamp(0.0, 1.0),
                            child: Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()
                                ..scaleByDouble(
                                  1.0 - 0.45 * foldT,
                                  1.0 - 0.65 * foldT,
                                  1.0,
                                  1.0,
                                ),
                              child: Container(
                                width: envW * 0.78,
                                height: envH * 0.68,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFCF5),
                                  border: Border.all(color: _inkColor),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.18),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  _letterController.text,
                                  maxLines: 6,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: _inkColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (sealT > 0)
                        Transform.scale(
                          scale: 1.5 - (0.5 * sealT),
                          child: Opacity(
                            opacity: sealT,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                color: _waxRed,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.lock_outline,
                                color: _paperColor,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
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

class _KraftEnvelopePainter extends CustomPainter {
  final Color kraftDark;
  final Color inkColor;
  final bool isSealed;

  const _KraftEnvelopePainter({
    required this.kraftDark,
    required this.inkColor,
    required this.isSealed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Subtle dot/bunny-like minimal kraft speckles
    final specklePaint = Paint()..color = Colors.white.withValues(alpha: 0.32);
    for (double y = 26; y < h - 20; y += 44) {
      for (double x = 24; x < w - 20; x += 46) {
        canvas.drawCircle(Offset(x + ((y ~/ 44) % 2) * 18, y), 4.5, specklePaint);
      }
    }

    // Envelope pocket diagonal creases
    final linePaint = Paint()
      ..color = inkColor.withValues(alpha: 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // Top & bottom pocket lines
    canvas.drawLine(Offset(0, 0), Offset(w * 0.52, h * 0.5), linePaint);
    canvas.drawLine(Offset(0, h), Offset(w * 0.52, h * 0.5), linePaint);

    // Right flap (matching the vertical side-flap envelope in the photo)
    final flapPath = Path()
      ..moveTo(w, 0)
      ..lineTo(w * 0.42, h * 0.46)
      ..quadraticBezierTo(w * 0.36, h * 0.5, w * 0.42, h * 0.54)
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(
      flapPath,
      Paint()..color = kraftDark.withValues(alpha: isSealed ? 0.55 : 0.35),
    );
    canvas.drawPath(flapPath, linePaint);
  }

  @override
  bool shouldRepaint(covariant _KraftEnvelopePainter oldDelegate) =>
      oldDelegate.isSealed != isSealed;
}

class _LinedPaperPainter extends CustomPainter {
  final Color lineColor;
  const _LinedPaperPainter({required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    for (double y = 42; y < size.height - 46; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _LinedPaperPainter oldDelegate) => false;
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
