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

  Future<bool> _onWillPop() async {
    if (_hasChanges) await _save();
    return true;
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
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () async {
              await _onWillPop();
              Get.back();
            },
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
}
