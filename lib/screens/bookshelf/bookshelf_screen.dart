import 'package:flutter/material.dart';

class BookEntry {
  final String id;
  final String title;
  final bool isRead;
  final Color spineColor;
  final double heightFactor; // 0.78 .. 1.0
  final double width;

  const BookEntry({
    required this.id,
    required this.title,
    required this.isRead,
    required this.spineColor,
    this.heightFactor = 0.9,
    this.width = 28,
  });

  BookEntry copyWith({
    String? title,
    bool? isRead,
    Color? spineColor,
  }) {
    return BookEntry(
      id: id,
      title: title ?? this.title,
      isRead: isRead ?? this.isRead,
      spineColor: spineColor ?? this.spineColor,
      heightFactor: heightFactor,
      width: width,
    );
  }
}

class BookshelfScreen extends StatefulWidget {
  final List<BookEntry>? initialBooks;
  final void Function(List<BookEntry> books)? onBooksChanged;

  const BookshelfScreen({
    super.key,
    this.initialBooks,
    this.onBooksChanged,
  });

  @override
  State<BookshelfScreen> createState() => _BookshelfScreenState();
}

class _BookshelfScreenState extends State<BookshelfScreen> {
  static const Color _paperColor = Color(0xFFFAF6EE);
  static const Color _deskColor = Color(0xFF8C6239);
  static const Color _inkColor = Color(0xFF1F1D1A);
  static const Color _dotColor = Color(0xFFD6CFC2);

  static const List<Color> _palette = [
    Color(0xFFA3B899), // sage green
    Color(0xFFE7B8B0), // dusty blush
    Color(0xFFE5B85C), // mustard gold
    Color(0xFF9FB4C7), // slate blue
    Color(0xFFD67A8C), // berry rose
    Color(0xFFC88A55), // warm terracotta
  ];

  late List<BookEntry> _books;

  @override
  void initState() {
    super.initState();
    _books = List<BookEntry>.from(
      widget.initialBooks ??
          [
            BookEntry(
              id: 'b1',
              title: 'Atomic Habits',
              isRead: true,
              spineColor: _palette[0],
              heightFactor: 0.94,
              width: 30,
            ),
            BookEntry(
              id: 'b2',
              title: 'Beach Read',
              isRead: true,
              spineColor: _palette[1],
              heightFactor: 0.85,
              width: 26,
            ),
            BookEntry(
              id: 'b3',
              title: 'Dune',
              isRead: false,
              spineColor: _palette[2],
              heightFactor: 0.98,
              width: 32,
            ),
            BookEntry(
              id: 'b4',
              title: 'The Midnight Library',
              isRead: true,
              spineColor: _palette[3],
              heightFactor: 0.88,
              width: 28,
            ),
            BookEntry(
              id: 'b5',
              title: 'Project Hail Mary',
              isRead: false,
              spineColor: _palette[4],
              heightFactor: 0.92,
              width: 29,
            ),
            BookEntry(
              id: 'b6',
              title: 'Little Women',
              isRead: true,
              spineColor: _palette[5],
              heightFactor: 0.82,
              width: 27,
            ),
          ],
    );
  }

  Future<void> _openBookDialog({BookEntry? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    bool isRead = existing?.isRead ?? false;
    Color chosenColor =
        existing?.spineColor ?? _palette[_books.length % _palette.length];

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: _paperColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _inkColor, width: 1.5),
          ),
          title: Text(
            existing == null ? 'ADD BOOK TO SHELF' : 'EDIT BOOK',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
              color: _inkColor,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Book title...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('To Be Read')),
                      selected: !isRead,
                      selectedColor: Colors.white,
                      side: const BorderSide(color: _inkColor),
                      onSelected: (_) => setDialogState(() => isRead = false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Already Read')),
                      selected: isRead,
                      selectedColor: chosenColor.withValues(alpha: 0.7),
                      side: const BorderSide(color: _inkColor),
                      onSelected: (_) => setDialogState(() => isRead = true),
                    ),
                  ),
                ],
              ),
              if (isRead) ...[
                const SizedBox(height: 14),
                const Text(
                  'Spine color:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _inkColor,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: _palette.map((c) {
                    return GestureDetector(
                      onTap: () => setDialogState(() => chosenColor = c),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _inkColor,
                            width: chosenColor == c ? 2.2 : 0.8,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () {
                  setState(() => _books.removeWhere((b) => b.id == existing.id));
                  widget.onBooksChanged?.call(_books);
                  Navigator.pop(ctx, false);
                },
                child: const Text(
                  'Remove',
                  style: TextStyle(color: Colors.redAccent),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel', style: TextStyle(color: _inkColor)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _inkColor,
                foregroundColor: _paperColor,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final title = titleCtrl.text.trim();
    titleCtrl.dispose();

    if (saved == true && title.isNotEmpty) {
      setState(() {
        if (existing != null) {
          final idx = _books.indexWhere((b) => b.id == existing.id);
          if (idx != -1) {
            _books[idx] = existing.copyWith(
              title: title,
              isRead: isRead,
              spineColor: chosenColor,
            );
          }
        } else {
          final heights = [0.84, 0.92, 0.97, 0.88, 0.95];
          final widths = [27.0, 30.0, 26.0, 32.0, 28.0];
          final i = _books.length;
          _books.add(
            BookEntry(
              id: 'b_${DateTime.now().microsecondsSinceEpoch}',
              title: title,
              isRead: isRead,
              spineColor: chosenColor,
              heightFactor: heights[i % heights.length],
              width: widths[i % widths.length],
            ),
          );
        }
      });
      widget.onBooksChanged?.call(_books);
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
    final readCount = _books.where((b) => b.isRead).length;
    final tbrCount = _books.length - readCount;

    return Row(
      children: [
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                'MY PERSONAL',
                style: TextStyle(
                  fontSize: compact ? 14 : 17,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                  color: _inkColor,
                ),
              ),
              Text(
                'Library',
                style: TextStyle(
                  fontSize: compact ? 24 : 30,
                  fontWeight: FontWeight.w600,
                  fontStyle: FontStyle.italic,
                  color: _inkColor,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _inkColor.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _inkColor.withValues(alpha: 0.2)),
          ),
          child: Text(
            '$readCount read · $tbrCount TBR',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: _inkColor,
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: () => _openBookDialog(),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: _inkColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, size: 15, color: _paperColor),
                SizedBox(width: 4),
                Text(
                  'Add Book',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _paperColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Wide screens: 2-page flat-lay library spread.
  Widget _buildFlatLaySpread() {
    const int booksPerShelf = 11;
    final List<List<BookEntry>> shelves = [];
    for (int i = 0; i < _books.length; i += booksPerShelf) {
      shelves.add(
        _books.sublist(i, (i + booksPerShelf).clamp(0, _books.length)),
      );
    }
    while (shelves.length < 6) {
      shelves.add([]);
    }

    final leftShelves = shelves.sublist(0, 3);
    final rightShelves = shelves.sublist(3, 6);

    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 68),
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
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
                  child: Column(
                    children: [
                      _buildHeader(compact: false),
                      const SizedBox(height: 10),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Column(
                                children: leftShelves
                                    .map((s) => Expanded(child: _buildShelf(s)))
                                    .toList(),
                              ),
                            ),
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
                            Expanded(
                              child: Column(
                                children: rightShelves
                                    .map((s) => Expanded(child: _buildShelf(s)))
                                    .toList(),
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

  /// Mobile: Spiral-bound notepad with scrollable bookshelves.
  Widget _buildMobileNotepad() {
    const int booksPerShelf = 8;
    final List<List<BookEntry>> shelves = [];
    for (int i = 0; i < _books.length; i += booksPerShelf) {
      shelves.add(
        _books.sublist(i, (i + booksPerShelf).clamp(0, _books.length)),
      );
    }
    while (shelves.length < 3) {
      shelves.add([]);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 68),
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
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    child: Column(
                      children: [
                        _buildHeader(compact: true),
                        const SizedBox(height: 12),
                        Expanded(
                          child: ListView.builder(
                            itemCount: shelves.length,
                            itemBuilder: (_, idx) => SizedBox(
                              height: 138,
                              child: _buildShelf(shelves[idx]),
                            ),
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

  Widget _buildShelf(List<BookEntry> books) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ...books.map(_buildBookSpine),
                // Ghost "+" book slot to quickly add a book onto the shelf
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: InkWell(
                    onTap: () => _openBookDialog(),
                    child: Container(
                      width: 24,
                      height: 86,
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                        border: Border.all(
                          color: _inkColor.withValues(alpha: 0.22),
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        Icons.add,
                        size: 14,
                        color: _inkColor.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Shelf plank line
        Container(
          height: 2.2,
          color: _inkColor,
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildBookSpine(BookEntry book) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxH = constraints.maxHeight.isFinite
            ? constraints.maxHeight - 8
            : 112.0;
        final spineHeight = (maxH * book.heightFactor).clamp(72.0, 128.0);

        return Padding(
          padding: const EdgeInsets.only(right: 2),
          child: InkWell(
            onTap: () => _openBookDialog(existing: book),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: book.width,
              height: spineHeight,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              decoration: BoxDecoration(
                // Read books get colored; To-Be-Read books stay blank!
                color: book.isRead ? book.spineColor : _paperColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4),
                ),
                border: Border.all(color: _inkColor, width: 1.2),
              ),
              child: Center(
                child: RotatedBox(
                  quarterTurns: 3,
                  child: Text(
                    book.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: _inkColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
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
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) => false;
}
