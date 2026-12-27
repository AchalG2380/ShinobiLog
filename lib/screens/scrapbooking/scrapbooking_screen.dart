import 'package:flutter/material.dart';

enum ScrapItemType { photo, paperCutout, washiTape, sticker }

class ScrapbookItem {
  final String id;
  final ScrapItemType type;
  final Offset position; // normalized 0..1
  final double scale;
  final double rotation;
  final String text;
  final Color color;
  final IconData? icon;

  const ScrapbookItem({
    required this.id,
    required this.type,
    required this.position,
    this.scale = 1.0,
    this.rotation = 0.0,
    this.text = '',
    this.color = const Color(0xFFFFF3B0),
    this.icon,
  });

  ScrapbookItem copyWith({
    Offset? position,
    double? scale,
    double? rotation,
    String? text,
    Color? color,
  }) {
    return ScrapbookItem(
      id: id,
      type: type,
      position: position ?? this.position,
      scale: scale ?? this.scale,
      rotation: rotation ?? this.rotation,
      text: text ?? this.text,
      color: color ?? this.color,
      icon: icon,
    );
  }
}

class ScrapbookStroke {
  final List<Offset> points; // normalized 0..1
  final Color color;
  final double strokeWidth;

  const ScrapbookStroke({
    required this.points,
    required this.color,
    required this.strokeWidth,
  });
}

class ScrapbookPageData {
  final String title;
  final int textureIndex;
  final List<ScrapbookItem> items;
  final List<ScrapbookStroke> strokes;

  ScrapbookPageData({
    required this.title,
    this.textureIndex = 0,
    List<ScrapbookItem>? items,
    List<ScrapbookStroke>? strokes,
  })  : items = items ?? [],
        strokes = strokes ?? [];
}

class ScrapbookingScreen extends StatefulWidget {
  const ScrapbookingScreen({super.key});

  @override
  State<ScrapbookingScreen> createState() => _ScrapbookingScreenState();
}

class _ScrapbookingScreenState extends State<ScrapbookingScreen> {
  static const Color _deskColor = Color(0xFF8C6239);
  static const Color _inkColor = Color(0xFF1F1D1A);

  static const List<({String name, Color bg, Color pattern})> _textures = [
    (name: 'Dot Grid', bg: Color(0xFFFAF6EE), pattern: Color(0xFFD6CFC2)),
    (name: 'Kraft Paper', bg: Color(0xFFE7D3B8), pattern: Color(0xFFCBB18E)),
    (name: 'Graph Paper', bg: Color(0xFFF6F8FA), pattern: Color(0xFFD5DFEA)),
    (name: 'Blush Linen', bg: Color(0xFFF9ECEF), pattern: Color(0xFFE6CCD3)),
  ];

  static const List<Color> _penColors = [
    Color(0xFF1F1D1A), // ink black
    Color(0xFF7A4B2A), // sepia
    Color(0xFF9E2A2B), // burgundy
    Color(0xFF2D5A3C), // forest green
    Color(0xFF3A5A8C), // navy
    Color(0x88F2B8C6), // blush highlighter
  ];

  static const List<({String label, IconData icon, Color color})> _stickers = [
    (label: 'Pressed Leaf', icon: Icons.eco_rounded, color: Color(0xFF5D7A52)),
    (label: 'Gold Star', icon: Icons.star_rounded, color: Color(0xFFD4A342)),
    (label: 'Heart Stamp', icon: Icons.favorite_rounded, color: Color(0xFFB84A58)),
    (label: 'Sparkle', icon: Icons.auto_awesome, color: Color(0xFF8B6BB1)),
    (label: 'Coffee Stain', icon: Icons.coffee_rounded, color: Color(0xFF8C6239)),
    (label: 'Postage', icon: Icons.local_post_office_outlined, color: Color(0xFF4A6B82)),
  ];

  late List<ScrapbookPageData> _pages;
  int _pageIndex = 0;

  bool _isDrawingMode = false;
  int _penColorIndex = 0;
  double _penWidth = 2.5;
  List<Offset>? _activeStrokePoints;
  String? _selectedItemId;

  @override
  void initState() {
    super.initState();
    _pages = [
      ScrapbookPageData(
        title: 'MEMORY SCRAPBOOK',
        items: [
          const ScrapbookItem(
            id: 'sp_w1',
            type: ScrapItemType.washiTape,
            position: Offset(0.14, 0.06),
            rotation: -0.08,
            color: Color(0xFFF2B8C6),
          ),
          const ScrapbookItem(
            id: 'sp_p1',
            type: ScrapItemType.photo,
            position: Offset(0.10, 0.12),
            rotation: -0.04,
            text: 'weekend coffee',
            color: Color(0xFFE8D5B7),
            icon: Icons.local_cafe_rounded,
          ),
          const ScrapbookItem(
            id: 'sp_c1',
            type: ScrapItemType.paperCutout,
            position: Offset(0.56, 0.16),
            rotation: 0.03,
            text: 'collect moments,\nnot things ✨',
            color: Color(0xFFFFF3B0),
          ),
          const ScrapbookItem(
            id: 'sp_s1',
            type: ScrapItemType.sticker,
            position: Offset(0.46, 0.56),
            rotation: 0.12,
            color: Color(0xFF5D7A52),
            icon: Icons.eco_rounded,
          ),
        ],
      ),
    ];
  }

  ScrapbookPageData get _currentPage => _pages[_pageIndex];

  void _addNewPage() {
    setState(() {
      _pages.add(
        ScrapbookPageData(
          title: 'PAGE ${_pages.length + 1}',
          textureIndex: _currentPage.textureIndex,
        ),
      );
      _pageIndex = _pages.length - 1;
      _selectedItemId = null;
    });
  }

  Future<void> _addPhotoDialog() async {
    final captionCtrl = TextEditingController();
    final presets = [
      (label: 'polaroid', color: const Color(0xFFE8D5B7), icon: Icons.camera_alt_outlined),
      (label: 'sunset', color: const Color(0xFFF2C6B4), icon: Icons.wb_twilight_rounded),
      (label: 'nature', color: const Color(0xFFC9D8C5), icon: Icons.park_rounded),
      (label: 'journaling', color: const Color(0xFFC5D5EA), icon: Icons.menu_book_rounded),
    ];

    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFFAF6EE),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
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
            const Text(
              'ADD PHOTO CARD',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
                color: _inkColor,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: captionCtrl,
              decoration: const InputDecoration(
                hintText: 'Handwritten caption...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: presets.map((p) {
                return InkWell(
                  onTap: () {
                    final id = 'ph_${DateTime.now().microsecondsSinceEpoch}';
                    setState(() {
                      _currentPage.items.add(
                        ScrapbookItem(
                          id: id,
                          type: ScrapItemType.photo,
                          position: const Offset(0.3, 0.3),
                          text: captionCtrl.text.trim().isEmpty
                              ? p.label
                              : captionCtrl.text.trim(),
                          color: p.color,
                          icon: p.icon,
                        ),
                      );
                      _selectedItemId = id;
                      _isDrawingMode = false;
                    });
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    width: 82,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: p.color,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _inkColor),
                    ),
                    child: Column(
                      children: [
                        Icon(p.icon, color: _inkColor),
                        const SizedBox(height: 4),
                        Text(
                          p.label,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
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
      ),
    );
    captionCtrl.dispose();
  }

  Future<void> _addCutoutDialog() async {
    final textCtrl = TextEditingController();
    Color chosenColor = const Color(0xFFFFF3B0);
    const cutoutColors = [
      Color(0xFFFFF3B0),
      Color(0xFFE7D3B8),
      Color(0xFFF5B7C8),
      Color(0xFFD8F3DC),
      Color(0xFFFFFFFF),
    ];

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFAF6EE),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _inkColor, width: 1.4),
          ),
          title: const Text(
            'ADD PAPER CUTOUT',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
              color: _inkColor,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: textCtrl,
                autofocus: true,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Write note or quote...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: cutoutColors.map((c) {
                  return GestureDetector(
                    onTap: () => setDialogState(() => chosenColor = c),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 5),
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
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel', style: TextStyle(color: _inkColor)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _inkColor,
                foregroundColor: const Color(0xFFFAF6EE),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && textCtrl.text.trim().isNotEmpty) {
      final id = 'cut_${DateTime.now().microsecondsSinceEpoch}';
      setState(() {
        _currentPage.items.add(
          ScrapbookItem(
            id: id,
            type: ScrapItemType.paperCutout,
            position: const Offset(0.32, 0.36),
            text: textCtrl.text.trim(),
            color: chosenColor,
          ),
        );
        _selectedItemId = id;
        _isDrawingMode = false;
      });
    }
    textCtrl.dispose();
  }

  Future<void> _addStickerSheet() async {
    const washiColors = [
      Color(0xFFF2B8C6),
      Color(0xFFA3B899),
      Color(0xFF9FB4C7),
      Color(0xFFE5B85C),
    ];

    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFFAF6EE),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'STICKERS & WASHI TAPE',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
                color: _inkColor,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _stickers.map((s) {
                return InkWell(
                  onTap: () {
                    final id = 'st_${DateTime.now().microsecondsSinceEpoch}';
                    setState(() {
                      _currentPage.items.add(
                        ScrapbookItem(
                          id: id,
                          type: ScrapItemType.sticker,
                          position: const Offset(0.4, 0.4),
                          color: s.color,
                          icon: s.icon,
                        ),
                      );
                      _selectedItemId = id;
                      _isDrawingMode = false;
                    });
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    width: 88,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _inkColor.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      children: [
                        Icon(s.icon, color: s.color, size: 26),
                        const SizedBox(height: 4),
                        Text(
                          s.label,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _inkColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            const Text(
              'Washi Tape Strips:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _inkColor,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: washiColors.map((c) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: InkWell(
                      onTap: () {
                        final id = 'wt_${DateTime.now().microsecondsSinceEpoch}';
                        setState(() {
                          _currentPage.items.add(
                            ScrapbookItem(
                              id: id,
                              type: ScrapItemType.washiTape,
                              position: const Offset(0.35, 0.25),
                              rotation: -0.06,
                              color: c,
                            ),
                          );
                          _selectedItemId = id;
                          _isDrawingMode = false;
                        });
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        height: 22,
                        decoration: BoxDecoration(
                          color: c.withValues(alpha: 0.85),
                          border: Border.all(color: Colors.black26),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _updateItem(String id, ScrapbookItem Function(ScrapbookItem) fn) {
    setState(() {
      final idx = _currentPage.items.indexWhere((e) => e.id == id);
      if (idx != -1) _currentPage.items[idx] = fn(_currentPage.items[idx]);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _deskColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth >= 720;
            return isWide ? _buildWideSpread() : _buildMobileNotepad();
          },
        ),
      ),
    );
  }

  Widget _buildWideSpread() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 68),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100, maxHeight: 740),
          child: _buildScrapbookSurface(isWide: true),
        ),
      ),
    );
  }

  Widget _buildMobileNotepad() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 68),
      child: Column(
        children: [
          _buildSpiralRings(),
          Expanded(child: _buildScrapbookSurface(isWide: false)),
        ],
      ),
    );
  }

  Widget _buildScrapbookSurface({required bool isWide}) {
    final texture = _textures[_currentPage.textureIndex];

    return Container(
      decoration: BoxDecoration(
        color: texture.bg,
        borderRadius: isWide
            ? BorderRadius.circular(14)
            : const BorderRadius.vertical(
                bottom: Radius.circular(14),
                top: Radius.circular(4),
              ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          // Top Scrapbook Toolbar
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _ToolPill(
                          icon: _isDrawingMode
                              ? Icons.edit_rounded
                              : Icons.edit_outlined,
                          label: _isDrawingMode ? 'Drawing ON' : 'Handwrite',
                          active: _isDrawingMode,
                          onTap: () => setState(() {
                            _isDrawingMode = !_isDrawingMode;
                            if (_isDrawingMode) _selectedItemId = null;
                          }),
                        ),
                        const SizedBox(width: 6),
                        _ToolPill(
                          icon: Icons.add_photo_alternate_outlined,
                          label: 'Photo',
                          onTap: _addPhotoDialog,
                        ),
                        const SizedBox(width: 6),
                        _ToolPill(
                          icon: Icons.note_add_outlined,
                          label: 'Cutout',
                          onTap: _addCutoutDialog,
                        ),
                        const SizedBox(width: 6),
                        _ToolPill(
                          icon: Icons.auto_awesome_outlined,
                          label: 'Stickers',
                          onTap: _addStickerSheet,
                        ),
                        const SizedBox(width: 6),
                        _ToolPill(
                          icon: Icons.layers_outlined,
                          label: texture.name,
                          onTap: () {
                            setState(() {
                              final next = (_currentPage.textureIndex + 1) %
                                  _textures.length;
                              _pages[_pageIndex] = ScrapbookPageData(
                                title: _currentPage.title,
                                textureIndex: next,
                                items: _currentPage.items,
                                strokes: _currentPage.strokes,
                              );
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Page counter & add page
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _inkColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_pages.length > 1)
                        InkWell(
                          onTap: () => setState(() {
                            _pageIndex =
                                (_pageIndex - 1 + _pages.length) % _pages.length;
                            _selectedItemId = null;
                          }),
                          child: const Icon(Icons.chevron_left,
                              size: 18, color: _inkColor),
                        ),
                      Text(
                        '${_pageIndex + 1}/${_pages.length}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _inkColor,
                        ),
                      ),
                      if (_pages.length > 1)
                        InkWell(
                          onTap: () => setState(() {
                            _pageIndex = (_pageIndex + 1) % _pages.length;
                            _selectedItemId = null;
                          }),
                          child: const Icon(Icons.chevron_right,
                              size: 18, color: _inkColor),
                        ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: _addNewPage,
                        child: const Icon(Icons.add_circle_outline,
                            size: 17, color: _inkColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Handwriting pen palette when Draw Mode is active
          if (_isDrawingMode)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              color: _inkColor.withValues(alpha: 0.06),
              child: Row(
                children: [
                  ...List.generate(_penColors.length, (idx) {
                    return GestureDetector(
                      onTap: () => setState(() => _penColorIndex = idx),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: _penColors[idx],
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _inkColor,
                            width: _penColorIndex == idx ? 2.2 : 0.8,
                          ),
                        ),
                      ),
                    );
                  }),
                  const Spacer(),
                  InkWell(
                    onTap: () => setState(() {
                      _penWidth = _penWidth < 4 ? 5.5 : 2.5;
                    }),
                    child: Text(
                      _penWidth < 4 ? 'Fine Pen' : 'Marker',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _inkColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (_currentPage.strokes.isNotEmpty)
                    InkWell(
                      onTap: () => setState(() {
                        _currentPage.strokes.removeLast();
                      }),
                      child: const Row(
                        children: [
                          Icon(Icons.undo_rounded, size: 16, color: _inkColor),
                          SizedBox(width: 3),
                          Text(
                            'Undo',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _inkColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          // Scrapbook Canvas
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: CustomPaint(
                painter: _PaperTexturePainter(
                  textureIndex: _currentPage.textureIndex,
                  patternColor: texture.pattern,
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    return GestureDetector(
                      onTap: () {
                        if (!_isDrawingMode) {
                          setState(() => _selectedItemId = null);
                        }
                      },
                      onPanStart: _isDrawingMode
                          ? (details) {
                              final norm = Offset(
                                (details.localPosition.dx / box.maxWidth)
                                    .clamp(0.0, 1.0),
                                (details.localPosition.dy / box.maxHeight)
                                    .clamp(0.0, 1.0),
                              );
                              setState(() {
                                _activeStrokePoints = [norm];
                              });
                            }
                          : null,
                      onPanUpdate: _isDrawingMode
                          ? (details) {
                              final norm = Offset(
                                (details.localPosition.dx / box.maxWidth)
                                    .clamp(0.0, 1.0),
                                (details.localPosition.dy / box.maxHeight)
                                    .clamp(0.0, 1.0),
                              );
                              setState(() {
                                _activeStrokePoints?.add(norm);
                              });
                            }
                          : null,
                      onPanEnd: _isDrawingMode
                          ? (_) {
                              if (_activeStrokePoints != null &&
                                  _activeStrokePoints!.isNotEmpty) {
                                setState(() {
                                  _currentPage.strokes.add(
                                    ScrapbookStroke(
                                      points: List.from(_activeStrokePoints!),
                                      color: _penColors[_penColorIndex],
                                      strokeWidth: _penWidth,
                                    ),
                                  );
                                  _activeStrokePoints = null;
                                });
                              }
                            }
                          : null,
                      child: Stack(
                        children: [
                          if (isWide)
                            Center(
                              child: Container(
                                width: 20,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.08),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          // Draggable scrapbook items
                          ..._currentPage.items.map((item) {
                            final left = item.position.dx * box.maxWidth;
                            final top = item.position.dy * box.maxHeight;
                            final isSelected =
                                !_isDrawingMode && _selectedItemId == item.id;

                            return Positioned(
                              left: left,
                              top: top,
                              child: IgnorePointer(
                                ignoring: _isDrawingMode,
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _selectedItemId = item.id),
                                  onPanUpdate: (details) {
                                    final dx = (left + details.delta.dx) /
                                        box.maxWidth;
                                    final dy = (top + details.delta.dy) /
                                        box.maxHeight;
                                    _updateItem(
                                      item.id,
                                      (it) => it.copyWith(
                                        position: Offset(
                                          dx.clamp(0.0, 0.84),
                                          dy.clamp(0.0, 0.84),
                                        ),
                                      ),
                                    );
                                  },
                                  child: _buildScrapItem(item, isSelected),
                                ),
                              ),
                            );
                          }),
                          // Handwritten strokes layer
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _HandwritingPainter(
                                  strokes: _currentPage.strokes,
                                  activePoints: _activeStrokePoints,
                                  activeColor: _penColors[_penColorIndex],
                                  activeWidth: _penWidth,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          if (_selectedItemId != null && !_isDrawingMode)
            _buildSelectedItemControls(),
        ],
      ),
    );
  }

  Widget _buildScrapItem(ScrapbookItem item, bool isSelected) {
    Widget child;
    switch (item.type) {
      case ScrapItemType.photo:
        child = Container(
          width: 118 * item.scale,
          padding: const EdgeInsets.fromLTRB(7, 7, 7, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 8,
                offset: const Offset(2, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 86 * item.scale,
                width: double.infinity,
                color: item.color,
                child: Icon(
                  item.icon ?? Icons.photo_outlined,
                  size: 32 * item.scale,
                  color: _inkColor.withValues(alpha: 0.78),
                ),
              ),
              if (item.text.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  item.text,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w600,
                    color: _inkColor,
                  ),
                ),
              ],
            ],
          ),
        );
      case ScrapItemType.paperCutout:
        child = Container(
          constraints: BoxConstraints(maxWidth: 165 * item.scale),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: item.color,
            border: Border.all(color: _inkColor.withValues(alpha: 0.25)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 6,
                offset: const Offset(1, 3),
              ),
            ],
          ),
          child: Text(
            item.text,
            style: TextStyle(
              fontSize: 13 * item.scale,
              fontWeight: FontWeight.w600,
              height: 1.35,
              color: _inkColor,
            ),
          ),
        );
      case ScrapItemType.washiTape:
        child = Container(
          width: 96 * item.scale,
          height: 22 * item.scale,
          decoration: BoxDecoration(
            color: item.color.withValues(alpha: 0.85),
            border: Border.all(color: Colors.black12),
          ),
        );
      case ScrapItemType.sticker:
        child = Icon(
          item.icon ?? Icons.star_rounded,
          size: 42 * item.scale,
          color: item.color,
        );
    }

    return Transform.rotate(
      angle: item.rotation,
      child: Container(
        decoration: isSelected
            ? BoxDecoration(
                border: Border.all(color: _inkColor, width: 1.5),
                borderRadius: BorderRadius.circular(4),
              )
            : null,
        child: child,
      ),
    );
  }

  Widget _buildSelectedItemControls() {
    final id = _selectedItemId!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _inkColor.withValues(alpha: 0.06),
        border: Border(top: BorderSide(color: _inkColor.withValues(alpha: 0.15))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.rotate_left, size: 19, color: _inkColor),
            onPressed: () => _updateItem(
              id,
              (it) => it.copyWith(rotation: it.rotation - 0.08),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.rotate_right, size: 19, color: _inkColor),
            onPressed: () => _updateItem(
              id,
              (it) => it.copyWith(rotation: it.rotation + 0.08),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.zoom_out, size: 19, color: _inkColor),
            onPressed: () => _updateItem(
              id,
              (it) => it.copyWith(scale: (it.scale - 0.12).clamp(0.65, 1.7)),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.zoom_in, size: 19, color: _inkColor),
            onPressed: () => _updateItem(
              id,
              (it) => it.copyWith(scale: (it.scale + 0.12).clamp(0.65, 1.7)),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline,
                size: 19, color: Colors.redAccent),
            onPressed: () {
              setState(() {
                _currentPage.items.removeWhere((e) => e.id == id);
                _selectedItemId = null;
              });
            },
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

class _ToolPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  const _ToolPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFF1F1D1A)
              : const Color(0xFF1F1D1A).withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFF1F1D1A).withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: active ? const Color(0xFFFAF6EE) : const Color(0xFF1F1D1A),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color:
                    active ? const Color(0xFFFAF6EE) : const Color(0xFF1F1D1A),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaperTexturePainter extends CustomPainter {
  final int textureIndex;
  final Color patternColor;

  const _PaperTexturePainter({
    required this.textureIndex,
    required this.patternColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = patternColor;
    if (textureIndex == 2) {
      // Graph paper
      paint.strokeWidth = 0.7;
      for (double x = 20; x < size.width; x += 20) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
      for (double y = 20; y < size.height; y += 20) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
    } else {
      // Dot grid / subtle paper grain
      const double spacing = 16;
      for (double y = spacing; y < size.height; y += spacing) {
        for (double x = spacing; x < size.width; x += spacing) {
          canvas.drawCircle(Offset(x, y), 0.9, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PaperTexturePainter oldDelegate) =>
      oldDelegate.textureIndex != textureIndex;
}

class _HandwritingPainter extends CustomPainter {
  final List<ScrapbookStroke> strokes;
  final List<Offset>? activePoints;
  final Color activeColor;
  final double activeWidth;

  const _HandwritingPainter({
    required this.strokes,
    required this.activePoints,
    required this.activeColor,
    required this.activeWidth,
  });

  void _drawPoints(
    Canvas canvas,
    Size size,
    List<Offset> pts,
    Color color,
    double width,
  ) {
    if (pts.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(pts.first.dx * size.width, pts.first.dy * size.height);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx * size.width, pts[i].dy * size.height);
    }
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      _drawPoints(canvas, size, s.points, s.color, s.strokeWidth);
    }
    if (activePoints != null) {
      _drawPoints(canvas, size, activePoints!, activeColor, activeWidth);
    }
  }

  @override
  bool shouldRepaint(covariant _HandwritingPainter oldDelegate) => true;
}
