import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

enum VisionItemType { photo, textCard, sticker }

class VisionBoardItem {
  final String id;
  final VisionItemType type;
  final Offset position; // normalized 0..1 relative to board size
  final double scale;
  final double rotation; // radians
  final String text;
  final String? imageUrl;
  final Color color;
  final IconData? icon;

  const VisionBoardItem({
    required this.id,
    required this.type,
    required this.position,
    this.scale = 1.0,
    this.rotation = 0.0,
    this.text = '',
    this.imageUrl,
    this.color = const Color(0xFFFFF3B0),
    this.icon,
  });

  VisionBoardItem copyWith({
    Offset? position,
    double? scale,
    double? rotation,
    String? text,
    Color? color,
  }) {
    return VisionBoardItem(
      id: id,
      type: type,
      position: position ?? this.position,
      scale: scale ?? this.scale,
      rotation: rotation ?? this.rotation,
      text: text ?? this.text,
      imageUrl: imageUrl,
      color: color ?? this.color,
      icon: icon,
    );
  }
}

class VisionBoardScreen extends StatefulWidget {
  final void Function(Uint8List pngBytes, String preset)? onDownloadWallpaper;

  const VisionBoardScreen({
    super.key,
    this.onDownloadWallpaper,
  });

  @override
  State<VisionBoardScreen> createState() => _VisionBoardScreenState();
}

class _VisionBoardScreenState extends State<VisionBoardScreen> {
  static const Color _deskColor = Color(0xFF8C6239);
  static const Color _inkColor = Color(0xFF1F1D1A);
  static const Color _dotColor = Color(0xFFD6CFC2);

  static const List<({String name, Color color})> _boardThemes = [
    (name: 'Warm Cream', color: Color(0xFFFAF6EE)),
    (name: 'Blush Paper', color: Color(0xFFF9ECEF)),
    (name: 'Sage Mist', color: Color(0xFFEEF4EC)),
    (name: 'Soft Lavender', color: Color(0xFFF1EFF9)),
  ];

  static const List<({String label, Color color, IconData icon})> _photoPresets = [
    (label: 'Solo Travel', color: Color(0xFFC5D5EA), icon: Icons.flight_takeoff_rounded),
    (label: 'Cozy Reading', color: Color(0xFFE8D5B7), icon: Icons.menu_book_rounded),
    (label: 'Morning Yoga', color: Color(0xFFC9D8C5), icon: Icons.self_improvement_rounded),
    (label: 'Healthy Eats', color: Color(0xFFF2C6B4), icon: Icons.bakery_dining_rounded),
    (label: 'Concerts & Fun', color: Color(0xFFD9D2E9), icon: Icons.music_note_rounded),
    (label: 'Creative Studio', color: Color(0xFFFFF3B0), icon: Icons.palette_outlined),
  ];

  final GlobalKey _boardKey = GlobalKey();
  int _themeIndex = 0;
  bool _showDots = true;
  String? _selectedItemId;

  late List<VisionBoardItem> _items;

  @override
  void initState() {
    super.initState();
    _items = [
      const VisionBoardItem(
        id: 'p1',
        type: VisionItemType.photo,
        position: Offset(0.08, 0.08),
        rotation: -0.04,
        text: 'morning walks',
        color: Color(0xFFC9D8C5),
        icon: Icons.park_rounded,
      ),
      const VisionBoardItem(
        id: 'p2',
        type: VisionItemType.photo,
        position: Offset(0.66, 0.10),
        rotation: 0.03,
        text: 'solo travel',
        color: Color(0xFFC5D5EA),
        icon: Icons.flight_takeoff_rounded,
      ),
      const VisionBoardItem(
        id: 't1',
        type: VisionItemType.textCard,
        position: Offset(0.10, 0.56),
        rotation: -0.03,
        text: 'enjoy the\nlittle things',
        color: Color(0xFFF5B7C8),
      ),
      const VisionBoardItem(
        id: 't2',
        type: VisionItemType.textCard,
        position: Offset(0.62, 0.62),
        rotation: 0.04,
        text: 'SELF DOUBT\nIS SO OUT!',
        color: Color(0xFFE6EEF8),
      ),
      const VisionBoardItem(
        id: 's1',
        type: VisionItemType.sticker,
        position: Offset(0.28, 0.36),
        color: Color(0xFFD4A342),
      ),
      const VisionBoardItem(
        id: 's2',
        type: VisionItemType.sticker,
        position: Offset(0.64, 0.44),
        color: Color(0xFF9E2A2B),
      ),
    ];
  }

  Color get _paperColor => _boardThemes[_themeIndex].color;

  void _updateItem(String id, VisionBoardItem Function(VisionBoardItem) fn) {
    setState(() {
      final idx = _items.indexWhere((e) => e.id == id);
      if (idx != -1) _items[idx] = fn(_items[idx]);
    });
  }

  void _bringToFront(String id) {
    setState(() {
      final idx = _items.indexWhere((e) => e.id == id);
      if (idx != -1) {
        final item = _items.removeAt(idx);
        _items.add(item);
      }
    });
  }

  Future<void> _addPhotoSheet() async {
    final captionCtrl = TextEditingController();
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
              'ADD IMAGE TO VISION BOARD',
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
              decoration: InputDecoration(
                hintText: 'Caption under photo (optional)...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _photoPresets.map((preset) {
                return InkWell(
                  onTap: () {
                    final id = 'p_${DateTime.now().microsecondsSinceEpoch}';
                    setState(() {
                      _items.add(
                        VisionBoardItem(
                          id: id,
                          type: VisionItemType.photo,
                          position: const Offset(0.32, 0.32),
                          text: captionCtrl.text.trim().isEmpty
                              ? preset.label.toLowerCase()
                              : captionCtrl.text.trim(),
                          color: preset.color,
                          icon: preset.icon,
                        ),
                      );
                      _selectedItemId = id;
                    });
                    Navigator.pop(ctx);
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 104,
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: preset.color,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _inkColor),
                    ),
                    child: Column(
                      children: [
                        Icon(preset.icon, color: _inkColor),
                        const SizedBox(height: 4),
                        Text(
                          preset.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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

  Future<void> _addTextDialog() async {
    final textCtrl = TextEditingController();
    Color chosenColor = const Color(0xFFFFF3B0);
    const colors = [
      Color(0xFFFFF3B0),
      Color(0xFFF5B7C8),
      Color(0xFFD8F3DC),
      Color(0xFFE6EEF8),
      Color(0xFFFFFFFF),
    ];

    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFAF6EE),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _inkColor, width: 1.4),
          ),
          title: const Text(
            'ADD TEXT CUTOUT',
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
                  hintText: 'e.g. I pass all my exams',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: colors.map((c) {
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

    if (added == true && textCtrl.text.trim().isNotEmpty) {
      final id = 't_${DateTime.now().microsecondsSinceEpoch}';
      setState(() {
        _items.add(
          VisionBoardItem(
            id: id,
            type: VisionItemType.textCard,
            position: const Offset(0.34, 0.44),
            text: textCtrl.text.trim(),
            color: chosenColor,
          ),
        );
        _selectedItemId = id;
      });
    }
    textCtrl.dispose();
  }

  void _addStarSticker() {
    final id = 's_${DateTime.now().microsecondsSinceEpoch}';
    setState(() {
      _items.add(
        VisionBoardItem(
          id: id,
          type: VisionItemType.sticker,
          position: const Offset(0.45, 0.25),
          color: const Color(0xFFD4A342),
        ),
      );
      _selectedItemId = id;
    });
  }

  Future<void> _downloadWallpaperSheet() async {
    String selectedPreset = 'Phone Wallpaper (9:16)';
    Uint8List? renderedBytes;

    // Capture current board as PNG
    setState(() => _selectedItemId = null);
    await Future.delayed(const Duration(milliseconds: 50));

    try {
      final boundary =
          _boardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 2.5);
        final byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        renderedBytes = byteData?.buffer.asUint8List();
      }
    } catch (_) {
      // Fallback if RepaintBoundary isn't ready
    }

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: const Color(0xFFFAF6EE),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: _inkColor, width: 1.5),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.wallpaper_rounded, color: _inkColor),
                      SizedBox(width: 8),
                      Text(
                        'DOWNLOAD WALLPAPER',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                          color: _inkColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (renderedBytes != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 170,
                        decoration: BoxDecoration(
                          border: Border.all(color: _inkColor),
                        ),
                        child: Image.memory(renderedBytes, fit: BoxFit.contain),
                      ),
                    ),
                  const SizedBox(height: 14),
                  for (final preset in [
                    'Phone Wallpaper (9:16)',
                    'Laptop Wallpaper (16:9)',
                  ])
                    RadioListTile<String>(
                      dense: true,
                      activeColor: _inkColor,
                      title: Text(
                        preset,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: _inkColor,
                        ),
                      ),
                      value: preset,
                      groupValue: selectedPreset,
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedPreset = val);
                        }
                      },
                    ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel',
                            style: TextStyle(color: _inkColor)),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _inkColor,
                          foregroundColor: const Color(0xFFFAF6EE),
                        ),
                        onPressed: () {
                          if (renderedBytes != null) {
                            widget.onDownloadWallpaper
                                ?.call(renderedBytes, selectedPreset);
                          }
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Ready! $selectedPreset PNG generated.',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.download_rounded, size: 17),
                        label: const Text('Download'),
                      ),
                    ],
                  ),
                ],
              ),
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
          constraints: const BoxConstraints(maxWidth: 1100, maxHeight: 720),
          child: _buildBoardSurface(isWide: true),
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
          Expanded(child: _buildBoardSurface(isWide: false)),
        ],
      ),
    );
  }

  Widget _buildBoardSurface({required bool isWide}) {
    return Container(
      decoration: BoxDecoration(
        color: _paperColor,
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
          // Top toolbar: Customize + Add + Small Download Wallpaper button
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _ToolbarPill(
                          icon: Icons.add_photo_alternate_outlined,
                          label: 'Image',
                          onTap: _addPhotoSheet,
                        ),
                        const SizedBox(width: 6),
                        _ToolbarPill(
                          icon: Icons.text_fields_rounded,
                          label: 'Text',
                          onTap: _addTextDialog,
                        ),
                        const SizedBox(width: 6),
                        _ToolbarPill(
                          icon: Icons.star_outline_rounded,
                          label: 'Star',
                          onTap: _addStarSticker,
                        ),
                        const SizedBox(width: 6),
                        _ToolbarPill(
                          icon: Icons.palette_outlined,
                          label: 'Theme',
                          onTap: () => setState(() {
                            _themeIndex =
                                (_themeIndex + 1) % _boardThemes.length;
                          }),
                        ),
                        const SizedBox(width: 6),
                        _ToolbarPill(
                          icon: _showDots
                              ? Icons.grid_on_rounded
                              : Icons.grid_off_rounded,
                          label: 'Dots',
                          onTap: () => setState(() => _showDots = !_showDots),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Small download button for phone/laptop wallpaper
                Tooltip(
                  message: 'Download as Wallpaper',
                  child: InkWell(
                    onTap: _downloadWallpaperSheet,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _inkColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.download_rounded,
                        size: 17,
                        color: Color(0xFFFAF6EE),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Interactive Vision Board Canvas
          Expanded(
            child: RepaintBoundary(
              key: _boardKey,
              child: GestureDetector(
                onTap: () => setState(() => _selectedItemId = null),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: CustomPaint(
                    painter: _showDots
                        ? const _DotGridPainter(dotColor: _dotColor)
                        : null,
                    child: LayoutBuilder(
                      builder: (context, box) {
                        return Stack(
                          children: [
                            // Subtle center spine on wide screens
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
                            // Centerpiece "2027" in scrapbook cutout letters
                            Center(
                              child: _Scrapbook2027Header(compact: !isWide),
                            ),
                            // Draggable collage items
                            ..._items.map((item) {
                              final left = item.position.dx * box.maxWidth;
                              final top = item.position.dy * box.maxHeight;
                              final isSelected = _selectedItemId == item.id;

                              return Positioned(
                                left: left,
                                top: top,
                                child: GestureDetector(
                                  onTap: () {
                                    _bringToFront(item.id);
                                    setState(() => _selectedItemId = item.id);
                                  },
                                  onPanUpdate: (details) {
                                    _bringToFront(item.id);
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
                                  child: _buildItemWidget(item, isSelected),
                                ),
                              );
                            }),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Quick customize bar for selected item
          if (_selectedItemId != null) _buildSelectedItemControls(),
        ],
      ),
    );
  }

  Widget _buildItemWidget(VisionBoardItem item, bool isSelected) {
    Widget child;
    switch (item.type) {
      case VisionItemType.photo:
        child = Container(
          width: 112 * item.scale,
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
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
                height: 82 * item.scale,
                width: double.infinity,
                color: item.color,
                child: Icon(
                  item.icon ?? Icons.photo_outlined,
                  size: 30 * item.scale,
                  color: _inkColor.withValues(alpha: 0.78),
                ),
              ),
              if (item.text.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  item.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: _inkColor,
                  ),
                ),
              ],
            ],
          ),
        );
      case VisionItemType.textCard:
        child = Container(
          constraints: BoxConstraints(maxWidth: 150 * item.scale),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: item.color,
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: _inkColor.withValues(alpha: 0.25)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 6,
                offset: const Offset(1, 3),
              ),
            ],
          ),
          child: Text(
            item.text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5 * item.scale,
              fontWeight: FontWeight.w800,
              height: 1.25,
              color: _inkColor,
            ),
          ),
        );
      case VisionItemType.sticker:
        child = Icon(
          Icons.star_rounded,
          size: 38 * item.scale,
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
        border: Border(
          top: BorderSide(color: _inkColor.withValues(alpha: 0.15)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Rotate Left',
            icon: const Icon(Icons.rotate_left, size: 19, color: _inkColor),
            onPressed: () => _updateItem(
              id,
              (it) => it.copyWith(rotation: it.rotation - 0.08),
            ),
          ),
          IconButton(
            tooltip: 'Rotate Right',
            icon: const Icon(Icons.rotate_right, size: 19, color: _inkColor),
            onPressed: () => _updateItem(
              id,
              (it) => it.copyWith(rotation: it.rotation + 0.08),
            ),
          ),
          IconButton(
            tooltip: 'Smaller',
            icon: const Icon(Icons.zoom_out, size: 19, color: _inkColor),
            onPressed: () => _updateItem(
              id,
              (it) => it.copyWith(scale: (it.scale - 0.12).clamp(0.65, 1.7)),
            ),
          ),
          IconButton(
            tooltip: 'Larger',
            icon: const Icon(Icons.zoom_in, size: 19, color: _inkColor),
            onPressed: () => _updateItem(
              id,
              (it) => it.copyWith(scale: (it.scale + 0.12).clamp(0.65, 1.7)),
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.delete_outline,
                size: 19, color: Colors.redAccent),
            onPressed: () {
              setState(() {
                _items.removeWhere((e) => e.id == id);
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

/// Renders "2027" in magazine-cutout scrapbook letters.
class _Scrapbook2027Header extends StatelessWidget {
  final bool compact;
  const _Scrapbook2027Header({required this.compact});

  @override
  Widget build(BuildContext context) {
    final tiles = [
      (char: '2', bg: const Color(0xFF1F1D1A), fg: const Color(0xFFFAF6EE), tilt: -0.08),
      (char: '0', bg: const Color(0xFFF5B7C8), fg: const Color(0xFF1F1D1A), tilt: 0.06),
      (char: '2', bg: const Color(0xFFE6EEF8), fg: const Color(0xFF1F1D1A), tilt: -0.05),
      (char: '7', bg: const Color(0xFFFFF3B0), fg: const Color(0xFF1F1D1A), tilt: 0.07),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: tiles.map((t) {
            return Transform.rotate(
              angle: t.tilt,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 11 : 15,
                  vertical: compact ? 5 : 8,
                ),
                decoration: BoxDecoration(
                  color: t.bg,
                  border: Border.all(color: const Color(0xFF1F1D1A), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 4,
                      offset: const Offset(1, 3),
                    ),
                  ],
                ),
                child: Text(
                  t.char,
                  style: TextStyle(
                    fontSize: compact ? 24 : 32,
                    fontWeight: FontWeight.w900,
                    color: t.fg,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFFD8F3DC),
            border: Border.all(color: const Color(0xFF1F1D1A), width: 0.9),
          ),
          child: Text(
            'VISION BOARD',
            style: TextStyle(
              fontSize: compact ? 10 : 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 2.2,
              color: const Color(0xFF1F1D1A),
            ),
          ),
        ),
      ],
    );
  }
}

class _ToolbarPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ToolbarPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF1F1D1A).withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFF1F1D1A).withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: const Color(0xFF1F1D1A)),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1F1D1A),
              ),
            ),
          ],
        ),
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
