import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/app_colors.dart';
import '../../data/controllers/note_controller.dart';
import '../../data/models/folder_model.dart';
import '../../data/models/note_model.dart';
import 'note_editor.dart';

class NotesScreen extends StatelessWidget {
  const NotesScreen({super.key});

  static const List<int> folderColors = [
    0xFF9C5DE3, // Purple
    0xFF00B4D8, // Blue
    0xFF2EC4B6, // Teal
    0xFFF15BB5, // Pink
    0xFFFEE440, // Yellow/Amber
    0xFFE63946, // Red
  ];

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<NoteController>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Obx(() {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ────────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    if (Navigator.canPop(context)) ...[
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                        tooltip: 'Back',
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Notes',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${controller.notes.length} note${controller.notes.length == 1 ? '' : 's'}',
                            style: const TextStyle(color: Colors.white38, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.create_new_folder_outlined,
                        color: Colors.purpleAccent,
                        size: 28,
                      ),
                      tooltip: 'New Folder',
                      onPressed: () => _showAddFolderSheet(context, controller),
                    ),
                  ],
                ),
              ),

              // ── Search bar ──────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _NotesSearchField(controller: controller),
              ),
              const SizedBox(height: 12),

              // ── Folder chips ─────────────────────────────────────────────
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    // "All" chip
                    _FolderChip(
                      label: 'All',
                      count: controller.notes.length,
                      isSelected: controller.selectedFolderId.value == NoteController.kAllFolders,
                      color: AppColors.primaryPurple,
                      onTap: () => controller.selectedFolderId.value = NoteController.kAllFolders,
                    ),
                    // Unfiled chip (only shown if there are unfiled notes)
                    if (controller.notes.any((n) => n.folderId.isEmpty))
                      _FolderChip(
                        label: 'Unfiled',
                        count: controller.notes.where((n) => n.folderId.isEmpty).length,
                        isSelected: controller.selectedFolderId.value == '',
                        color: Colors.white54,
                        onTap: () => controller.selectedFolderId.value = '',
                      ),
                    // Named folder chips
                    ...controller.folders.map((f) => _FolderChip(
                          label: f.name,
                          count: controller.notes.where((n) => n.folderId == f.id).length,
                          isSelected: controller.selectedFolderId.value == f.id,
                          color: Color(f.colorValue),
                          onTap: () => controller.selectedFolderId.value = f.id,
                          onLongPress: () => _showFolderOptions(context, controller, f),
                        )),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // ── Notes list ──────────────────────────────────────────────
              Expanded(
                child: controller.loading.value
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : controller.filteredNotes.isEmpty
                        ? _EmptyState(
                            selectedFolderId: controller.selectedFolderId.value,
                            onCreateNote: () => _createNote(context, controller),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: controller.filteredNotes.length,
                            itemBuilder: (_, i) {
                              final note = controller.filteredNotes[i];
                              final folder = controller.folders
                                  .firstWhereOrNull((f) => f.id == note.folderId);
                              return _NoteCard(
                                note: note,
                                controller: controller,
                                folder: folder,
                              );
                            },
                          ),
              ),
            ],
          );
        }),
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 76),
        child: FloatingActionButton(
          heroTag: 'notes_fab',
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          tooltip: 'New Note',
          onPressed: () {
            final controller = Get.find<NoteController>();
            _createNote(context, controller);
          },
          child: const Icon(Icons.edit_note_rounded),
        ),
      ),
    );
  }

  /// Creates a note. If a folder is selected, note goes into that folder.
  /// If "All" or "Unfiled" is selected, note is created without a folder (unfiled).
  Future<void> _createNote(BuildContext context, NoteController controller) async {
    final sel = controller.selectedFolderId.value;
    final folderId = (sel == NoteController.kAllFolders || sel.isEmpty) ? '' : sel;
    try {
      final note = await controller.addNote(folderId: folderId);
      Get.to(() => NoteEditor(note: note, controller: controller));
    } catch (e) {
      Get.snackbar(
        'Could Not Create Note',
        'Please check your connection and try again.',
        backgroundColor: const Color.fromRGBO(37, 32, 91, 1),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(12),
        borderRadius: 12,
        icon: const Icon(Icons.error_outline, color: Colors.redAccent),
      );
    }
  }

  void _showAddFolderSheet(BuildContext context, NoteController controller) {
    final nameCtrl = TextEditingController();
    int selectedColor = folderColors[0];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx2, setSheetState) => Container(
          padding: EdgeInsets.fromLTRB(
              16, 20, 16, MediaQuery.of(ctx2).viewInsets.bottom + 20),
          decoration: const BoxDecoration(
            color: Color.fromRGBO(30, 26, 78, 1),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Text('New Folder',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameCtrl,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Folder name',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: AppColors.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Folder Color',
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 8),
              _ColorPicker(
                colors: folderColors,
                selected: selectedColor,
                onSelect: (v) => setSheetState(() => selectedColor = v),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (nameCtrl.text.trim().isEmpty) return;
                    controller.addFolder(nameCtrl.text.trim(), colorValue: selectedColor);
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Create Folder'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFolderOptions(
      BuildContext context, NoteController controller, FolderModel folder) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color.fromRGBO(30, 26, 78, 1),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Column(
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
            leading: const Icon(Icons.edit_outlined, color: Colors.purpleAccent),
            title: const Text('Rename folder', style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              _showRenameFolderSheet(context, controller, folder);
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
            title: const Text('Delete folder', style: TextStyle(color: Colors.redAccent)),
            subtitle: const Text('Notes inside will become unfiled',
                style: TextStyle(color: Colors.white30, fontSize: 12)),
            onTap: () {
              Navigator.pop(context);
              _confirmDeleteFolder(context, controller, folder);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _showRenameFolderSheet(
      BuildContext context, NoteController controller, FolderModel folder) {
    final nameCtrl = TextEditingController(text: folder.name);
    int selectedColor = folder.colorValue;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx2, setSheetState) => Container(
          padding: EdgeInsets.fromLTRB(
              16, 20, 16, MediaQuery.of(ctx2).viewInsets.bottom + 20),
          decoration: const BoxDecoration(
            color: Color.fromRGBO(30, 26, 78, 1),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Text('Rename Folder',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameCtrl,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Folder name',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: AppColors.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Folder Color',
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 8),
              _ColorPicker(
                colors: folderColors,
                selected: selectedColor,
                onSelect: (v) => setSheetState(() => selectedColor = v),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (nameCtrl.text.trim().isEmpty) return;
                    controller.updateFolder(folder.id, nameCtrl.text.trim(),
                        colorValue: selectedColor);
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Save Changes'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDeleteFolder(
      BuildContext ctx, NoteController controller, FolderModel folder) {
    showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        backgroundColor: const Color.fromRGBO(37, 32, 91, 1),
        title: const Text('Delete Folder', style: TextStyle(color: Colors.white)),
        content: Text(
          'Delete "${folder.name}"? Notes inside will become unfiled and remain accessible in the All view.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
          TextButton(
              onPressed: () {
                controller.deleteFolderOnly(folder.id);
                Navigator.pop(ctx);
              },
              child: const Text('Delete', style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
  }
}

// ── Reusable color picker row ─────────────────────────────────────────────────

class _ColorPicker extends StatelessWidget {
  final List<int> colors;
  final int selected;
  final ValueChanged<int> onSelect;
  const _ColorPicker({required this.colors, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: colors.length,
        itemBuilder: (_, idx) {
          final colorVal = colors[idx];
          final isSel = selected == colorVal;
          return GestureDetector(
            onTap: () => onSelect(colorVal),
            child: Container(
              margin: const EdgeInsets.only(right: 12),
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Color(colorVal),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSel ? Colors.white : Colors.transparent,
                  width: 2.5,
                ),
              ),
              child: isSel
                  ? const Icon(Icons.check, color: Colors.white, size: 18)
                  : null,
            ),
          );
        },
      ),
    );
  }
}

// ── Sub-widgets ──────────────────────────────────────────────────────────────

Color _contrastingTextColor(Color bg) {
  return ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
      ? Colors.white
      : const Color(0xFF14122B);
}

class _NotesSearchField extends StatefulWidget {
  final NoteController controller;
  const _NotesSearchField({required this.controller});

  @override
  State<_NotesSearchField> createState() => _NotesSearchFieldState();
}

class _NotesSearchFieldState extends State<_NotesSearchField> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      onChanged: (v) {
        widget.controller.searchQuery.value = v;
        setState(() {});
      },
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: 'Search notes...',
        hintStyle: const TextStyle(color: Colors.white38),
        prefixIcon: const Icon(Icons.search, color: Colors.white38),
        suffixIcon: _ctrl.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, color: Colors.white54, size: 18),
                tooltip: 'Clear search',
                onPressed: () {
                  _ctrl.clear();
                  widget.controller.searchQuery.value = '';
                  setState(() {});
                },
              )
            : null,
        filled: true,
        fillColor: AppColors.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
      ),
    );
  }
}

class _FolderChip extends StatelessWidget {
  final String label;
  final int count;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _FolderChip({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.color,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.32)
              : color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: color.withValues(alpha: isSelected ? 1.0 : 0.45),
            width: isSelected ? 1.6 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.85),
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: isSelected ? color : color.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: isSelected ? _contrastingTextColor(color) : Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final NoteModel note;
  final NoteController controller;
  final FolderModel? folder;
  const _NoteCard({required this.note, required this.controller, this.folder});

  String _relativeDate(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final noteDay = DateTime(dt.year, dt.month, dt.day);
    final dayDiff = today.difference(noteDay).inDays;
    if (dayDiff == 0) return 'Today';
    if (dayDiff == 1) return 'Yesterday';
    if (dayDiff < 7) return '${dayDiff}d ago';
    const months = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day} ${months[dt.month]}';
  }

  @override
  Widget build(BuildContext context) {
    final folderColor = folder != null ? Color(folder!.colorValue) : null;
    final badgeTextColor = folderColor != null ? _contrastingTextColor(folderColor) : Colors.white;

    return GestureDetector(
      onTap: () => Get.to(() => NoteEditor(note: note, controller: controller)),
      onLongPress: () => _showOptions(context),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: note.isPinned
                ? AppColors.primaryPurple
                : (folderColor?.withValues(alpha: 0.4) ?? Colors.white12),
            width: note.isPinned ? 1.4 : 1.0,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: Stack(
            children: [
              // Folder color side bar — visible everywhere
              if (folderColor != null)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 5,
                  child: ColoredBox(color: folderColor),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(folderColor != null ? 16 : 14, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            note.title.isEmpty ? 'Untitled' : note.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (note.isPinned)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(Icons.push_pin, color: Colors.purpleAccent, size: 14),
                          ),
                      ],
                    ),
                    if (note.body.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        note.previewText,
                        style: const TextStyle(color: Colors.white54, fontSize: 13, height: 1.4),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          _relativeDate(note.updatedAt),
                          style: const TextStyle(color: Colors.white38, fontSize: 11),
                        ),
                        if (folder != null && folderColor != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: folderColor,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.folder_rounded, color: badgeTextColor, size: 11),
                                const SizedBox(width: 4),
                                Text(
                                  folder!.name,
                                  style: TextStyle(
                                    color: badgeTextColor,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showOptions(BuildContext context) {
    final folders = controller.folders;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color.fromRGBO(30, 26, 78, 1),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Column(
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
          const SizedBox(height: 4),
          // Note title preview
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              note.title.isEmpty ? 'Untitled' : note.title,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          // Pin / Unpin
          ListTile(
            leading: Icon(
              note.isPinned ? Icons.push_pin_outlined : Icons.push_pin,
              color: Colors.purpleAccent,
            ),
            title: Text(
              note.isPinned ? 'Unpin note' : 'Pin note',
              style: const TextStyle(color: Colors.white),
            ),
            onTap: () {
              controller.togglePin(note);
              Navigator.pop(ctx);
            },
          ),
          // Move to folder
          if (folders.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.drive_file_move_outlined, color: Colors.blueAccent),
              title: const Text('Move to folder', style: TextStyle(color: Colors.white)),
              subtitle: folder == null
                  ? null
                  : Text('Current: ${folder!.name}',
                      style: const TextStyle(color: Colors.white54, fontSize: 11)),
              onTap: () {
                Navigator.pop(ctx);
                _showMoveFolderSheet(context, folders);
              },
            ),
          // Remove from folder (only if note is inside a folder)
          if (note.folderId.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.folder_off_outlined, color: Colors.orangeAccent),
              title: const Text('Remove from folder', style: TextStyle(color: Colors.orangeAccent)),
              subtitle: const Text('Note will be unfiled',
                  style: TextStyle(color: Colors.white30, fontSize: 11)),
              onTap: () {
                controller.moveNote(note.id, '');
                Navigator.pop(ctx);
              },
            ),
          // Delete
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
            title: const Text('Delete note', style: TextStyle(color: Colors.redAccent)),
            onTap: () {
              controller.deleteNote(note.id);
              Navigator.pop(ctx);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _showMoveFolderSheet(BuildContext context, List<FolderModel> folders) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color.fromRGBO(30, 26, 78, 1),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Column(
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
          const Padding(
            padding: EdgeInsets.only(left: 16, bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Move to Folder',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.35,
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: folders.length,
              itemBuilder: (_, i) {
                final f = folders[i];
                final isCurrent = note.folderId == f.id;
                return ListTile(
                  leading: Icon(
                    isCurrent ? Icons.folder : Icons.folder_outlined,
                    color: Color(f.colorValue),
                  ),
                  title: Text(f.name,
                      style: TextStyle(
                        color: isCurrent ? Color(f.colorValue) : Colors.white,
                        fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
                      )),
                  trailing: isCurrent
                      ? const Icon(Icons.check_rounded, color: Colors.purpleAccent, size: 18)
                      : null,
                  onTap: isCurrent
                      ? null
                      : () {
                          controller.moveNote(note.id, f.id);
                          Navigator.pop(ctx);
                        },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String selectedFolderId;
  final VoidCallback onCreateNote;

  const _EmptyState({
    required this.selectedFolderId,
    required this.onCreateNote,
  });

  @override
  Widget build(BuildContext context) {
    final inFolder = selectedFolderId != NoteController.kAllFolders && selectedFolderId.isNotEmpty;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            inFolder ? Icons.folder_open_outlined : Icons.edit_note_rounded,
            color: Colors.white24,
            size: 64,
          ),
          const SizedBox(height: 16),
          Text(
            inFolder ? 'No notes in this folder' : 'No notes yet',
            style: const TextStyle(
                color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            inFolder
                ? 'Tap New Note below to write here.'
                : 'Tap New Note below to start writing.',
            style: const TextStyle(color: Colors.white38, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: onCreateNote,
            icon: const Icon(Icons.edit_note_rounded),
            label: const Text('New Note'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}
