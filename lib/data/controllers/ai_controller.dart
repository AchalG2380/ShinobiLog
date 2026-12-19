import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../core/ai_service.dart';
import '../../core/user_session.dart';
import 'task_controller.dart';
import 'journal_controller.dart';
import 'note_controller.dart';
import 'tracker_controller.dart';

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

  RxList<AiMessage> messages = <AiMessage>[].obs;
  RxBool isThinking = false.obs;
  RxString currentPageContext = ''.obs;

  // AI Permissions toggles
  RxBool aiCanReadHabits = false.obs;
  RxBool aiCanReadJournal = false.obs;
  RxBool aiCanReadNotes = false.obs;
  RxBool aiCanReadTrackers = false.obs;
  RxBool configured = AiService.isConfigured.obs;

  bool get isConfigured => configured.value;

  Future<void> saveApiKey(String key) async {
    await AiService.saveApiKey(key);
    configured.value = AiService.isConfigured;
  }

  Future<void> clearApiKey() async {
    await AiService.clearApiKey();
    configured.value = AiService.isConfigured;
  }

  late final String _uid;
  String get uid => _uid;

  DocumentReference get _prefsRef => _db
      .collection('users')
      .doc(_uid)
      .collection('settings')
      .doc('preferences');

  CollectionReference get _messagesRef =>
      _db.collection('users').doc(_uid).collection('ai_messages');

  @override
  void onInit() {
    super.onInit();
    _uid = UserSession.uid;
    _loadPreferences();
    _loadChatHistory();
  }

  Future<void> _loadChatHistory() async {
    try {
      final snap = await _messagesRef
          .orderBy('timestamp', descending: true)
          .limit(50)
          .get();
      final loaded = snap.docs.reversed.map((doc) {
        final d = doc.data() as Map<String, dynamic>? ?? {};
        final ts = (d['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();
        return AiMessage(
          role: (d['role'] as String?) == 'assistant' ? 'assistant' : 'user',
          content: d['content']?.toString() ?? '',
          timestamp: ts,
        );
      }).toList();
      if (loaded.isNotEmpty) {
        messages.assignAll(loaded);
      }
    } catch (e) {
      UserSession.reportError('load AI chat history', e, showSnackbar: false);
    }
  }

  Future<void> _persistMessage(AiMessage msg) async {
    try {
      await _messagesRef.add({
        'role': msg.role,
        'content': msg.content,
        'timestamp': Timestamp.fromDate(msg.timestamp),
      });
    } catch (e) {
      UserSession.reportError('save AI message', e, showSnackbar: false);
    }
  }

  Future<void> _loadPreferences() async {
    try {
      final doc = await _prefsRef.get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        aiCanReadHabits.value = data['aiCanReadHabits'] ?? false;
        aiCanReadJournal.value = data['aiCanReadJournal'] ?? false;
        aiCanReadNotes.value = data['aiCanReadNotes'] ?? false;
        aiCanReadTrackers.value = data['aiCanReadTrackers'] ?? false;
      }
    } catch (e) {
      UserSession.reportError('load AI permissions', e, showSnackbar: false);
    }
  }

  Future<void> setPermission(String key, bool value) async {
    final prevHabits = aiCanReadHabits.value;
    final prevJournal = aiCanReadJournal.value;
    final prevNotes = aiCanReadNotes.value;
    final prevTrackers = aiCanReadTrackers.value;

    if (key == 'habits') aiCanReadHabits.value = value;
    if (key == 'journal') aiCanReadJournal.value = value;
    if (key == 'notes') aiCanReadNotes.value = value;
    if (key == 'trackers') aiCanReadTrackers.value = value;

    try {
      await _prefsRef.set({
        'aiCanReadHabits': aiCanReadHabits.value,
        'aiCanReadJournal': aiCanReadJournal.value,
        'aiCanReadNotes': aiCanReadNotes.value,
        'aiCanReadTrackers': aiCanReadTrackers.value,
      }, SetOptions(merge: true));
    } catch (e) {
      aiCanReadHabits.value = prevHabits;
      aiCanReadJournal.value = prevJournal;
      aiCanReadNotes.value = prevNotes;
      aiCanReadTrackers.value = prevTrackers;
      UserSession.reportError('save AI permissions', e);
    }
  }

  /// Called before opening the AI sheet to set page context
  void setContext(String page) => currentPageContext.value = page;

  Future<void> clearChat() async {
    messages.clear();
    try {
      final snap = await _messagesRef.get();
      for (var i = 0; i < snap.docs.length; i += 450) {
        final batch = _db.batch();
        for (final doc in snap.docs.skip(i).take(450)) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (e) {
      UserSession.reportError('clear AI chat history', e, showSnackbar: false);
    }
  }

  Future<void> sendMessage(String userText) async {
    if (userText.trim().isEmpty || isThinking.value) return;

    final userMsg = AiMessage(role: 'user', content: userText.trim());
    messages.add(userMsg);
    _persistMessage(userMsg);
    isThinking.value = true;

    try {
      // Gather context dynamically if permissions are enabled
      String? habitsCtx;
      String? journalCtx;
      String? notesCtx;
      String? trackerCtx;

      if (aiCanReadHabits.value && Get.isRegistered<TaskController>()) {
        habitsCtx = _getHabitsSummary();
      }
      if (aiCanReadJournal.value && Get.isRegistered<JournalController>()) {
        journalCtx = _getJournalSummary();
      }
      if (aiCanReadNotes.value && Get.isRegistered<NoteController>()) {
        notesCtx = _getNotesSummary();
      }
      if (aiCanReadTrackers.value && Get.isRegistered<TrackerController>()) {
        trackerCtx = await Get.find<TrackerController>().getAllSummariesForAI();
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
        trackerContext: trackerCtx,
      );

      final assistantMsg = AiMessage(role: 'assistant', content: reply);
      messages.add(assistantMsg);
      _persistMessage(assistantMsg);
    } finally {
      isThinking.value = false;
    }
  }

  String _getHabitsSummary() {
    final taskCtrl = Get.find<TaskController>();
    if (taskCtrl.tasks.isEmpty) return 'No habits logged.';
    final buffer = StringBuffer();
    for (final t in taskCtrl.tasks) {
      final log = taskCtrl.todayLogs[t.id];
      final isDone = log?.done == true || (t.type == 'counter' && (log?.count ?? 0) > 0);
      buffer.writeln('- ${t.title} (${t.type}): ${isDone ? "Done" : "Pending"} today (Frequency: ${t.recurrence})');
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
