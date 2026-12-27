import 'package:flutter/material.dart';

class MovieEntry {
  final String id;
  final String title;
  final bool isWatched;
  final Color frameColor;

  const MovieEntry({
    required this.id,
    required this.title,
    required this.isWatched,
    required this.frameColor,
  });

  MovieEntry copyWith({
    String? title,
    bool? isWatched,
    Color? frameColor,
  }) {
    return MovieEntry(
      id: id,
      title: title ?? this.title,
      isWatched: isWatched ?? this.isWatched,
      frameColor: frameColor ?? this.frameColor,
    );
  }
}

class MoviesScreen extends StatefulWidget {
  final List<MovieEntry>? initialMovies;
  final void Function(List<MovieEntry> movies)? onMoviesChanged;

  const MoviesScreen({
    super.key,
    this.initialMovies,
    this.onMoviesChanged,
  });

  @override
  State<MoviesScreen> createState() => _MoviesScreenState();
}

class _MoviesScreenState extends State<MoviesScreen> {
  static const Color _paperColor = Color(0xFFFAF6EE);
  static const Color _deskColor = Color(0xFF8C6239);
  static const Color _inkColor = Color(0xFF1F1D1A);
  static const Color _dotColor = Color(0xFFD6CFC2);

  static const List<Color> _palette = [
    Color(0xFFE5B85C), // vintage gold
    Color(0xFFE7B8B0), // dusty rose
    Color(0xFFA3B899), // sage green
    Color(0xFF9FB4C7), // slate blue
    Color(0xFFD9D2E9), // soft lavender
    Color(0xFFC88A55), // warm terracotta
  ];

  late List<MovieEntry> _movies;

  @override
  void initState() {
    super.initState();
    _movies = List<MovieEntry>.from(
      widget.initialMovies ??
          [
            MovieEntry(
              id: 'm1',
              title: 'Past Lives',
              isWatched: true,
              frameColor: _palette[0],
            ),
            MovieEntry(
              id: 'm2',
              title: 'Spirited Away',
              isWatched: true,
              frameColor: _palette[2],
            ),
            MovieEntry(
              id: 'm3',
              title: 'Interstellar',
              isWatched: false,
              frameColor: _palette[3],
            ),
            MovieEntry(
              id: 'm4',
              title: 'La La Land',
              isWatched: true,
              frameColor: _palette[1],
            ),
            MovieEntry(
              id: 'm5',
              title: 'Before Sunrise',
              isWatched: false,
              frameColor: _palette[4],
            ),
          ],
    );
  }

  Future<void> _openMovieDialog({MovieEntry? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    bool isWatched = existing?.isWatched ?? false;
    Color chosenColor =
        existing?.frameColor ?? _palette[_movies.length % _palette.length];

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
            existing == null ? 'ADD MOVIE' : 'EDIT MOVIE',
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
                  hintText: 'Movie title...',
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
                      label: const Center(child: Text('To Watch')),
                      selected: !isWatched,
                      selectedColor: Colors.white,
                      side: const BorderSide(color: _inkColor),
                      onSelected: (_) =>
                          setDialogState(() => isWatched = false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Watched')),
                      selected: isWatched,
                      selectedColor: chosenColor.withValues(alpha: 0.7),
                      side: const BorderSide(color: _inkColor),
                      onSelected: (_) => setDialogState(() => isWatched = true),
                    ),
                  ),
                ],
              ),
              if (isWatched) ...[
                const SizedBox(height: 14),
                const Text(
                  'Frame color:',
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
                  setState(
                      () => _movies.removeWhere((m) => m.id == existing.id));
                  widget.onMoviesChanged?.call(_movies);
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
          final idx = _movies.indexWhere((m) => m.id == existing.id);
          if (idx != -1) {
            _movies[idx] = existing.copyWith(
              title: title,
              isWatched: isWatched,
              frameColor: chosenColor,
            );
          }
        } else {
          _movies.add(
            MovieEntry(
              id: 'm_${DateTime.now().microsecondsSinceEpoch}',
              title: title,
              isWatched: isWatched,
              frameColor: chosenColor,
            ),
          );
        }
      });
      widget.onMoviesChanged?.call(_movies);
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
    final watchedCount = _movies.where((m) => m.isWatched).length;
    final toWatchCount = _movies.length - watchedCount;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'movies',
                style: TextStyle(
                  fontSize: compact ? 26 : 32,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  height: 0.95,
                  color: _inkColor,
                ),
              ),
              Text(
                'to watch',
                style: TextStyle(
                  fontSize: compact ? 11 : 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                  color: _inkColor.withValues(alpha: 0.72),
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
            '$watchedCount watched · $toWatchCount queued',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: _inkColor,
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: () => _openMovieDialog(),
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
                  'Add Movie',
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

  /// Wide screens: 2-page flat-lay spread with film strips across both pages.
  Widget _buildFlatLaySpread() {
    const int framesPerStrip = 4;
    final List<List<MovieEntry>> strips = [];
    for (int i = 0; i < _movies.length; i += framesPerStrip) {
      strips.add(
        _movies.sublist(i, (i + framesPerStrip).clamp(0, _movies.length)),
      );
    }
    while (strips.length < 8) {
      strips.add([]);
    }

    final leftStrips = strips.sublist(0, 4);
    final rightStrips = strips.sublist(4, 8);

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
                      const SizedBox(height: 12),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Column(
                                children: leftStrips
                                    .map((s) => Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 6),
                                            child: _buildFilmStrip(
                                                s, framesPerStrip),
                                          ),
                                        ))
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
                                children: rightStrips
                                    .map((s) => Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 6),
                                            child: _buildFilmStrip(
                                                s, framesPerStrip),
                                          ),
                                        ))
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

  /// Mobile: Spiral-bound notepad with scrollable film strips.
  Widget _buildMobileNotepad() {
    const int framesPerStrip = 3;
    final List<List<MovieEntry>> strips = [];
    for (int i = 0; i < _movies.length; i += framesPerStrip) {
      strips.add(
        _movies.sublist(i, (i + framesPerStrip).clamp(0, _movies.length)),
      );
    }
    while (strips.length < 4) {
      strips.add([]);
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
                        const SizedBox(height: 14),
                        Expanded(
                          child: ListView.builder(
                            itemCount: strips.length,
                            itemBuilder: (_, idx) => Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: SizedBox(
                                height: 108,
                                child: _buildFilmStrip(
                                    strips[idx], framesPerStrip),
                              ),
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

  /// Draws a single horizontal film strip with top/bottom sprocket holes
  /// and N movie frames inside.
  Widget _buildFilmStrip(List<MovieEntry> movies, int slotCount) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: _inkColor, width: 1.4),
        color: _paperColor,
      ),
      child: Column(
        children: [
          _buildSprocketRow(),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(slotCount, (idx) {
                final MovieEntry? movie =
                    idx < movies.length ? movies[idx] : null;
                return Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        left: idx == 0
                            ? BorderSide.none
                            : const BorderSide(color: _inkColor, width: 1.2),
                      ),
                    ),
                    child: movie == null
                        ? InkWell(
                            onTap: () => _openMovieDialog(),
                            child: Center(
                              child: Icon(
                                Icons.add,
                                size: 16,
                                color: _inkColor.withValues(alpha: 0.25),
                              ),
                            ),
                          )
                        : InkWell(
                            onTap: () => _openMovieDialog(existing: movie),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              padding: const EdgeInsets.all(6),
                              color: movie.isWatched
                                  ? movie.frameColor
                                  : _paperColor,
                              child: Center(
                                child: Text(
                                  movie.title,
                                  textAlign: TextAlign.center,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    height: 1.15,
                                    color: _inkColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                );
              }),
            ),
          ),
          _buildSprocketRow(),
        ],
      ),
    );
  }

  Widget _buildSprocketRow() {
    return Container(
      height: 12,
      decoration: const BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(color: _inkColor, width: 1.0),
        ),
      ),
      child: Row(
        children: List.generate(18, (idx) {
          return Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              decoration: BoxDecoration(
                border: Border.all(color: _inkColor, width: 0.9),
                color: _inkColor.withValues(alpha: 0.08),
              ),
            ),
          );
        }),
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
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) => false;
}
