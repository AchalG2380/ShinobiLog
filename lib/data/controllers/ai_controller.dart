import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../../core/ai_service.dart';
import '../../core/auth_service.dart';
import 'task_controller.dart';
import 'journal_controller.dart';
import 'note_controller.dart';

class AiMessage {
  final String role; // 'user' | 'assistant'
  final String content;
  final DateTime timestamp;

  AiMessage({
    required this.role,
    required this.content,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class AiController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  RxList<AiMessage> messages = <AiMessage>[].obs;
  RxBool isThinking = false.obs;
  RxString currentPageContext = ''.obs;

  // AI Permissions toggles
  RxBool aiCanReadHabits = false.obs;
  RxBool aiCanReadJournal = false.obs;
  RxBool aiCanReadNotes = false.obs;

  bool get isConfigured => AiService.isConfigured;

  String get uid {
    if (AuthService.isLocalGuest.value) return 'guest_user';
    return _auth.currentUser?.uid ?? 'guest_user';
  }

  DocumentReference get _prefsRef => _db
      .collection('users')
      .doc(uid)
      .collection('settings')
      .doc('preferences');

  @override
  void onInit() {
    super.onInit();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final doc = await _prefsRef.get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        aiCanReadHabits.value = data['aiCanReadHabits'] ?? false;
        aiCanReadJournal.value = data['aiCanReadJournal'] ?? false;
        aiCanReadNotes.value = data['aiCanReadNotes'] ?? false;
      }
    } catch (_) {}
  }

  Future<void> setPermission(String key, bool value) async {
    if (key == 'habits') aiCanReadHabits.value = value;
    if (key == 'journal') aiCanReadJournal.value = value;
    if (key == 'notes') aiCanReadNotes.value = value;

    try {
      await _prefsRef.set({
        'aiCanReadHabits': aiCanReadHabits.value,
        'aiCanReadJournal': aiCanReadJournal.value,
        'aiCanReadNotes': aiCanReadNotes.value,
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Called before opening the AI sheet to set page context
  void setContext(String page) => currentPageContext.value = page;

  void clearChat() => messages.clear();

  Future<void> sendMessage(String userText) async {
    if (userText.trim().isEmpty) return;

    messages.add(AiMessage(role: 'user', content: userText.trim()));
    isThinking.value = true;

    // Gather context dynamically if permissions are enabled
    String? habitsCtx;
    String? journalCtx;
    String? notesCtx;

    if (aiCanReadHabits.value && Get.isRegistered<TaskController>()) {
      habitsCtx = _getHabitsSummary();
    }
    if (aiCanReadJournal.value && Get.isRegistered<JournalController>()) {
      journalCtx = _getJournalSummary();
    }
    if (aiCanReadNotes.value && Get.isRegistered<NoteController>()) {
      notesCtx = _getNotesSummary();
    }

    // Build history (exclude last user message — it's the current one)
    final history = messages
        .take(messages.length - 1)
        .map((m) => {'role': m.role, 'content': m.content})
        .toList();

    final reply = await AiService.ask(
      userMessage: userText.trim(),
      history: history,
      pageContext: currentPageContext.value.isEmpty ? null : currentPageContext.value,
      habitsContext: habitsCtx,
      journalContext: journalCtx,
      notesContext: notesCtx,
    );

    messages.add(AiMessage(role: 'assistant', content: reply));
    isThinking.value = false;
  }

  String _getHabitsSummary() {
    final taskCtrl = Get.find<TaskController>();
    if (taskCtrl.tasks.isEmpty) return 'No habits logged.';
    final buffer = StringBuffer();
    for (final t in taskCtrl.tasks) {
      final log = taskCtrl.todayLogs[t.id];
      final isDone = log?.done == true || (t.type == 'counter' && (log?.count ?? 0) > 0);
      buffer.writeln('- ${t.title} (${t.type}): ${isDone ? "Done" : "Pending"} today (Streak: ${t.recurrence})');
    }
    return buffer.toString();
  }

  String _getJournalSummary() {
    final journalCtrl = Get.find<JournalController>();
    if (journalCtrl.entries.isEmpty) return 'No journal entries.';
    final buffer = StringBuffer();
    // take last 5 entries
    final recent = journalCtrl.entries.take(5);
    for (final e in recent) {
      buffer.writeln('[Date: ${e.date.toIso8601String().split("T").first}, Mood: ${e.mood ?? "None"}]');
      buffer.writeln('Title: ${e.title}');
      buffer.writeln('Content: ${e.body}');
      buffer.writeln('---');
    }
    return buffer.toString();
  }

  String _getNotesSummary() {
    final noteCtrl = Get.find<NoteController>();
    if (noteCtrl.notes.isEmpty) return 'No notes found.';
    final buffer = StringBuffer();
    // take last 5 notes
    final recent = noteCtrl.notes.take(5);
    for (final n in recent) {
      buffer.writeln('- Title: ${n.title}');
      buffer.writeln('  Content preview: ${n.previewText}');
    }
    return buffer.toString();
  }
}
