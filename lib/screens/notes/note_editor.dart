import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/app_colors.dart';
import '../../data/controllers/note_controller.dart';
import '../../data/models/note_model.dart';
import '../shared/ai_bottom_sheet.dart';

/// Full-screen note editor with title + body text fields.
/// Auto-saves on pop.
class NoteEditor extends StatefulWidget {
  final NoteModel note;
  final NoteController controller;
  const NoteEditor({super.key, required this.note, required this.controller});

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late TextEditingController _titleCtrl;
  late TextEditingController _bodyCtrl;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.note.title);
    _bodyCtrl = TextEditingController(text: widget.note.body);
    _titleCtrl.addListener(() => _hasChanges = true);
    _bodyCtrl.addListener(() => _hasChanges = true);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text;
    // Skip saving if nothing has actually been typed
    if (title.isEmpty && body.isEmpty) return;
    final updated = widget.note.copyWith(
      title: title.isEmpty ? 'Untitled' : title,
      body: body,
      updatedAt: DateTime.now(),
    );
    try {
      await widget.controller.updateNote(updated);
      _hasChanges = false;
    } catch (e) {
      // Silently log — Firestore offline cache will retry automatically
      debugPrint('NoteEditor save error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop && _hasChanges) await _save();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            tooltip: 'Back',
            onPressed: () => Get.back(),
          ),
          titleSpacing: 0,
          title: Obx(() {
            final currentNote = widget.controller.notes.firstWhereOrNull((n) => n.id == widget.note.id) ?? widget.note;
            final folder = widget.controller.folders.firstWhereOrNull((f) => f.id == currentNote.folderId);
            final color = folder != null ? Color(folder.colorValue) : Colors.white24;
            final textColor = folder != null
                ? (ThemeData.estimateBrightnessForColor(color) == Brightness.dark
                    ? Colors.white
                    : const Color(0xFF14122B))
                : Colors.white70;

            return GestureDetector(
              onTap: () => _showFolderPicker(context, currentNote),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: folder != null ? color : Colors.white10,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      folder != null ? Icons.folder_rounded : Icons.folder_off_outlined,
                      size: 13,
                      color: textColor,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        folder?.name ?? 'Unfiled',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.arrow_drop_down_rounded, size: 16, color: textColor),
                  ],
                ),
              ),
            );
          }),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: Obx(() {
              final currentNote = widget.controller.notes.firstWhereOrNull((n) => n.id == widget.note.id) ?? widget.note;
              final folder = widget.controller.folders.firstWhereOrNull((f) => f.id == currentNote.folderId);
              if (folder == null) return const SizedBox(height: 1);
              return Container(height: 3, color: Color(folder.colorValue));
            }),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.auto_awesome, color: Colors.purpleAccent),
              onPressed: () {
                final noteContent = _bodyCtrl.text;
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => AiBottomSheet(
                    pageContext: 'Notes',
                    prefillPrompt:
                        "Summarize this note in 3 bullet points:\nTitle: ${_titleCtrl.text}\nContent: $noteContent",
                  ),
                );
              },
              tooltip: 'AI Summarize Note',
            ),
            Obx(() {
              final currentNote = widget.controller.notes.firstWhereOrNull((n) => n.id == widget.note.id);
              final isPinned = currentNote?.isPinned ?? widget.note.isPinned;
              return IconButton(
                icon: Icon(
                  isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  color: isPinned ? Colors.purpleAccent : Colors.white54,
                ),
                onPressed: () => widget.controller.togglePin(widget.note),
              );
            }),
            IconButton(
              icon: const Icon(Icons.check_rounded, color: Colors.greenAccent),
              onPressed: () async {
                await _save();
                Get.back();
              },
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              TextField(
                controller: _titleCtrl,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
                decoration: const InputDecoration(
                  hintText: 'Title',
                  hintStyle: TextStyle(color: Colors.white24),
                  border: InputBorder.none,
                ),
              ),
              const Divider(color: Colors.white12),
              Expanded(
                child: TextField(
                  controller: _bodyCtrl,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    height: 1.6,
                  ),
                  maxLines: null,
                  expands: true,
                  keyboardType: TextInputType.multiline,
                  decoration: const InputDecoration(
                    hintText: 'Start writing...',
                    hintStyle: TextStyle(color: Colors.white24),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFolderPicker(BuildContext context, NoteModel currentNote) {
    final folders = widget.controller.folders;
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
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Move to Folder',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          ListTile(
            leading: const Icon(Icons.folder_off_outlined, color: Colors.white54),
            title: const Text('Unfiled', style: TextStyle(color: Colors.white)),
            trailing: currentNote.folderId.isEmpty
                ? const Icon(Icons.check_rounded, color: Colors.greenAccent)
                : null,
            onTap: () {
              widget.controller.moveNote(currentNote.id, '');
              Navigator.pop(ctx);
            },
          ),
          ...folders.map((f) {
            final color = Color(f.colorValue);
            final isCurrent = currentNote.folderId == f.id;
            return ListTile(
              leading: Icon(Icons.folder_rounded, color: color),
              title: Text(f.name, style: const TextStyle(color: Colors.white)),
              trailing: isCurrent
                  ? const Icon(Icons.check_rounded, color: Colors.greenAccent)
                  : null,
              onTap: () {
                widget.controller.moveNote(currentNote.id, f.id);
                Navigator.pop(ctx);
              },
            );
          }),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
