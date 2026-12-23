import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../../core/ai_context_router.dart';
import '../../core/ai_service.dart';
import '../../core/user_session.dart';
import '../../models/task_model.dart';
import '../models/tracker_model.dart';
import 'task_controller.dart';
import 'journal_controller.dart';
import 'note_controller.dart';
import 'tracker_controller.dart';
import 'metric_controller.dart';
import 'reminder_controller.dart';

class AiPendingAction {
  final String id;
  final String domain; // 'Habits' | 'Notes' | 'Journal' | 'Money' | 'Reminders' | 'Metrics' | 'Trackers'
  final String title;
  final String detail;
  final Future<String> Function() execute;

  const AiPendingAction({
    required this.id,
    required this.domain,
    required this.title,
    required this.detail,
    required this.execute,
  });
}

class AiMessage {
  final String role; // 'user' | 'assistant'
  final String content;
  final DateTime timestamp;
  final bool isError;
  final List<String> usedSources;

  AiMessage({
    required this.role,
    required this.content,
    DateTime? timestamp,
    this.isError = false,
    this.usedSources = const [],
  }) : timestamp = timestamp ?? DateTime.now();
}

class AiController extends GetxController {
  final _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  static const int _maxHistoryTurns = 16;
  static const int _maxFullNoteChars = 8000;

  RxList<AiMessage> messages = <AiMessage>[].obs;
  RxList<AiPendingAction> pendingActions = <AiPendingAction>[].obs;
  RxBool isThinking = false.obs;
  RxBool isApplyingActions = false.obs;
  RxString currentPageContext = ''.obs;

  // Read permissions (all default to false for privacy)
  RxBool aiCanReadHabits = false.obs;
  RxBool aiCanReadJournal = false.obs;
  RxBool aiCanReadMoney = false.obs;
  RxBool aiCanReadNotes = false.obs;
  RxBool aiCanReadTrackers = false.obs;
  RxBool aiCanReadMetrics = false.obs;
  RxBool aiCanReadReminders = false.obs;

  // Single master write/action permission (default false for safety)
  RxBool aiCanPerformActions = false.obs;

  // Safety gate: ask user to confirm before applying write actions
  RxBool aiConfirmActions = true.obs;

  // Live Talk Mode tracking (auto-executes actions without confirmation & reports at end)
  final RxList<String> talkSessionActions = <String>[].obs;
  int _activeRequestId = 0;
  bool _currentForceAutoExecute = false;

  void startTalkSession() {
    talkSessionActions.clear();
  }

  List<String> endTalkSession() {
    final snapshot = List<String>.from(talkSessionActions);
    talkSessionActions.clear();
    return snapshot;
  }

  /// Cancels waiting on an in-flight reply (used when user interrupts in Talk Mode).
  void cancelInFlightRequest() {
    _activeRequestId++;
    isThinking.value = false;
  }

  /// Appends a lightweight assistant message (used for local acks / talk session report).
  void addAssistantMessage(String content, {List<String> usedSources = const []}) {
    final msg = AiMessage(
      role: 'assistant',
      content: content,
      usedSources: usedSources,
    );
    messages.add(msg);
    _persistMessage(msg);
  }

  void addUserMessage(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    final msg = AiMessage(role: 'user', content: trimmed);
    messages.add(msg);
    _persistMessage(msg);
  }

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
        final rawSources = d['usedSources'];
        final sources = rawSources is List
            ? rawSources.map((e) => e.toString()).toList()
            : const <String>[];
        return AiMessage(
          role: (d['role'] as String?) == 'assistant' ? 'assistant' : 'user',
          content: d['content']?.toString() ?? '',
          timestamp: ts,
          usedSources: sources,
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
    if (msg.isError) return;
    try {
      await _messagesRef.add({
        'role': msg.role,
        'content': msg.content,
        'timestamp': Timestamp.fromDate(msg.timestamp),
        if (msg.usedSources.isNotEmpty) 'usedSources': msg.usedSources,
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
        aiCanReadMoney.value = data['aiCanReadMoney'] ?? false;
        aiCanReadNotes.value = data['aiCanReadNotes'] ?? false;
        aiCanReadTrackers.value = data['aiCanReadTrackers'] ?? false;
        aiCanReadMetrics.value = data['aiCanReadMetrics'] ?? false;
        aiCanReadReminders.value = data['aiCanReadReminders'] ?? false;

        aiCanPerformActions.value = data['aiCanPerformActions'] ?? false;
        aiConfirmActions.value = data['aiConfirmActions'] ?? true;
      }
    } catch (e) {
      UserSession.reportError('load AI permissions', e, showSnackbar: false);
    }
  }

  Future<void> setPermission(String key, bool value) async {
    final snapshot = {
      'habits': aiCanReadHabits.value,
      'journal': aiCanReadJournal.value,
      'money': aiCanReadMoney.value,
      'notes': aiCanReadNotes.value,
      'trackers': aiCanReadTrackers.value,
      'metrics': aiCanReadMetrics.value,
      'reminders': aiCanReadReminders.value,
      'actions': aiCanPerformActions.value,
      'confirm_actions': aiConfirmActions.value,
    };

    _applyPermissionLocal(key, value);

    try {
      await _prefsRef.set({
        'aiCanReadHabits': aiCanReadHabits.value,
        'aiCanReadJournal': aiCanReadJournal.value,
        'aiCanReadMoney': aiCanReadMoney.value,
        'aiCanReadNotes': aiCanReadNotes.value,
        'aiCanReadTrackers': aiCanReadTrackers.value,
        'aiCanReadMetrics': aiCanReadMetrics.value,
        'aiCanReadReminders': aiCanReadReminders.value,
        'aiCanPerformActions': aiCanPerformActions.value,
        'aiConfirmActions': aiConfirmActions.value,
      }, SetOptions(merge: true));
    } catch (e) {
      snapshot.forEach(_applyPermissionLocal);
      UserSession.reportError('save AI permissions', e);
    }
  }

  void _applyPermissionLocal(String key, bool value) {
    switch (key) {
      case 'habits': aiCanReadHabits.value = value; break;
      case 'journal': aiCanReadJournal.value = value; break;
      case 'money': aiCanReadMoney.value = value; break;
      case 'notes': aiCanReadNotes.value = value; break;
      case 'trackers': aiCanReadTrackers.value = value; break;
      case 'metrics': aiCanReadMetrics.value = value; break;
      case 'reminders': aiCanReadReminders.value = value; break;
      case 'actions': aiCanPerformActions.value = value; break;
      case 'confirm_actions': aiConfirmActions.value = value; break;
    }
  }

  // ── Pending Action Confirmation Controls ───────────────────────────────────

  Future<void> confirmAction(String actionId) async {
    final action = pendingActions.firstWhereOrNull((a) => a.id == actionId);
    if (action == null || isApplyingActions.value) return;
    isApplyingActions.value = true;
    try {
      pendingActions.removeWhere((a) => a.id == actionId);
      final summary = await action.execute();
      final msg = AiMessage(
        role: 'assistant',
        content: 'Done: $summary',
        usedSources: ['Action: ${action.domain}'],
      );
      messages.add(msg);
      _persistMessage(msg);
    } catch (e) {
      messages.add(AiMessage(
        role: 'assistant',
        content: 'Failed to apply "${action.title}": $e',
        isError: true,
      ));
    } finally {
      isApplyingActions.value = false;
    }
  }

  Future<void> confirmAllActions() async {
    if (pendingActions.isEmpty || isApplyingActions.value) return;
    isApplyingActions.value = true;
    final batch = List<AiPendingAction>.from(pendingActions);
    pendingActions.clear();
    final doneLines = <String>[];
    final domains = <String>{};
    try {
      for (final action in batch) {
        try {
          final summary = await action.execute();
          doneLines.add('- $summary');
          domains.add('Action: ${action.domain}');
        } catch (e) {
          doneLines.add('- Failed "${action.title}": $e');
        }
      }
      if (doneLines.isNotEmpty) {
        final msg = AiMessage(
          role: 'assistant',
          content: 'Applied ${doneLines.length} action(s):\n${doneLines.join("\n")}',
          usedSources: domains.toList(),
        );
        messages.add(msg);
        _persistMessage(msg);
      }
    } finally {
      isApplyingActions.value = false;
    }
  }

  void dismissAction(String actionId) {
    pendingActions.removeWhere((a) => a.id == actionId);
  }

  void dismissAllActions() {
    pendingActions.clear();
  }

  /// Called before opening the AI sheet to set page context
  void setContext(String page) => currentPageContext.value = page;

  bool _isDomainPermitted(AiDomain domain) {
    switch (domain) {
      case AiDomain.habits:
        return aiCanReadHabits.value && Get.isRegistered<TaskController>();
      case AiDomain.journal:
        return aiCanReadJournal.value && Get.isRegistered<JournalController>();
      case AiDomain.money:
        return aiCanReadMoney.value && Get.isRegistered<JournalController>();
      case AiDomain.notes:
        return aiCanReadNotes.value && Get.isRegistered<NoteController>();
      case AiDomain.trackers:
        return aiCanReadTrackers.value && Get.isRegistered<TrackerController>();
      case AiDomain.metrics:
        return aiCanReadMetrics.value && Get.isRegistered<MetricController>();
      case AiDomain.reminders:
        return aiCanReadReminders.value && Get.isRegistered<ReminderController>();
    }
  }

  String _domainLabel(AiDomain domain) {
    switch (domain) {
      case AiDomain.habits:
        return 'Habits';
      case AiDomain.journal:
        return 'Journal';
      case AiDomain.money:
        return 'Money';
      case AiDomain.notes:
        return 'Notes';
      case AiDomain.trackers:
        return 'Trackers';
      case AiDomain.metrics:
        return 'Metrics';
      case AiDomain.reminders:
        return 'Reminders';
    }
  }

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

  /// Returns the assistant [AiMessage] if this request completed (or `null` if
  /// cancelled/superseded by a newer interrupt in Talk Mode).
  Future<AiMessage?> sendMessage(
    String userText, {
    bool skipTrackerContext = false,
    String? activeEntryContext,
    bool talkMode = false,
    bool forceAutoExecute = false,
  }) async {
    final trimmed = userText.trim();
    if (trimmed.isEmpty) return null;
    if (!talkMode && isThinking.value) return null;

    final reqId = ++_activeRequestId;
    _currentForceAutoExecute = forceAutoExecute;

    final userMsg = AiMessage(role: 'user', content: trimmed);
    messages.add(userMsg);
    _persistMessage(userMsg);
    isThinking.value = true;

    try {
      // Collect entity refs ONLY from permitted domains (for exact title matching)
      final noteRefs = _isDomainPermitted(AiDomain.notes)
          ? Get.find<NoteController>()
              .notes
              .map((n) => AiEntityRef(id: n.id, name: n.title))
              .toList()
          : const <AiEntityRef>[];
      final trackerRefs = _isDomainPermitted(AiDomain.trackers)
          ? Get.find<TrackerController>()
              .trackers
              .map((t) => AiEntityRef(id: t.id, name: t.name))
              .toList()
          : const <AiEntityRef>[];
      final taskRefs = _isDomainPermitted(AiDomain.habits)
          ? Get.find<TaskController>()
              .tasks
              .map((t) => AiEntityRef(id: t.id, name: t.title))
              .toList()
          : const <AiEntityRef>[];

      final plan = AiContextRouter.route(
        prompt: trimmed,
        pageContext: currentPageContext.value,
        notes: noteRefs,
        trackers: trackerRefs,
        tasks: taskRefs,
        skipTrackerContext: skipTrackerContext,
      );

      final usedSources = <String>[];
      if (activeEntryContext != null && activeEntryContext.trim().isNotEmpty) {
        usedSources.add('Current Page');
      }

      String? habitsCtx;
      String? journalCtx;
      String? moneyCtx;
      String? notesCtx;
      String? trackerCtx;
      String? metricsCtx;
      String? remindersCtx;
      final missingDomains = <String>[];

      for (final domain in plan.includedDomains) {
        if (!_isDomainPermitted(domain)) {
          if (!plan.isBroadOverview) {
            missingDomains.add(_domainLabel(domain));
          }
          continue;
        }
        switch (domain) {
          case AiDomain.habits:
            habitsCtx = _getHabitsSummary(focusTaskIds: plan.matchedTaskIds);
            usedSources.add('Habits');
            break;
          case AiDomain.journal:
            journalCtx = _getJournalSummary();
            usedSources.add('Journal');
            break;
          case AiDomain.money:
            moneyCtx = _getMoneySummary();
            usedSources.add('Money');
            break;
          case AiDomain.notes:
            notesCtx = _getNotesSummary(fullNoteIds: plan.matchedNoteIds);
            if (plan.matchedNoteIds.isNotEmpty) {
              final noteCtrl = Get.find<NoteController>();
              for (final id in plan.matchedNoteIds) {
                final n = noteCtrl.notes.firstWhereOrNull((item) => item.id == id);
                usedSources.add(n != null ? 'Note "${n.title}"' : 'Notes');
              }
            } else {
              usedSources.add('Notes');
            }
            break;
          case AiDomain.trackers:
            final trackerCtrl = Get.find<TrackerController>();
            if (plan.matchedTrackerIds.isNotEmpty) {
              final buf = StringBuffer();
              for (final id in plan.matchedTrackerIds) {
                buf.writeln(await trackerCtrl.getTrackerSummaryForAI(id));
                buf.writeln('----------------------------------------');
                final t = trackerCtrl.trackers.firstWhereOrNull((item) => item.id == id);
                usedSources.add(t != null ? 'Tracker "${t.name}"' : 'Trackers');
              }
              trackerCtx = buf.toString();
            } else {
              trackerCtx = await trackerCtrl.getAllSummariesForAI();
              usedSources.add('Trackers');
            }
            break;
          case AiDomain.metrics:
            metricsCtx = _getMetricsSummary();
            usedSources.add('Metrics');
            break;
          case AiDomain.reminders:
            remindersCtx = _getRemindersSummary();
            usedSources.add('Reminders');
            break;
        }
      }

      // Expose read-only Gemini tools for permitted domains NOT already pre-loaded
      // (so ambiguous prompts can still accurately pull the exact needed data!).
      final toolDeclarations = _buildToolDeclarations(
        alreadyLoaded: plan.includedDomains.where(_isDomainPermitted).toSet(),
        alreadyLoadedNoteIds: plan.matchedNoteIds.toSet(),
        skipTrackerContext: skipTrackerContext,
      );

      final missingNote = missingDomains.isNotEmpty
          ? 'The user\'s question relates to: ${missingDomains.join(", ")}. '
            'Access to those section(s) is currently disabled. '
            'Do NOT guess their contents; politely ask the user to tap the '
            '${missingDomains.join(", ")} chip(s) above (or enable them in Settings).'
          : null;

      // Sliding window of the last N valid (non-error) prior turns.
      final validPrior = messages
          .take(messages.length - 1)
          .where((m) => !m.isError)
          .toList();
      final start = validPrior.length > _maxHistoryTurns
          ? validPrior.length - _maxHistoryTurns
          : 0;
      final history = validPrior
          .sublist(start)
          .map((m) => {'role': m.role, 'content': m.content})
          .toList();

      final response = await AiService.ask(
        userMessage: trimmed,
        history: history,
        actionsEnabled: aiCanPerformActions.value,
        talkMode: talkMode,
        pageContext: currentPageContext.value.isEmpty ? null : currentPageContext.value,
        activeEntryContext: activeEntryContext,
        habitsContext: habitsCtx,
        journalContext: journalCtx,
        moneyContext: moneyCtx,
        notesContext: notesCtx,
        trackerContext: trackerCtx,
        metricsContext: metricsCtx,
        remindersContext: remindersCtx,
        missingPermissionsNote: missingNote,
        initialUsedSources: usedSources,
        toolDeclarations: toolDeclarations,
        onToolCall: _executeToolCall,
      );

      // Drop stale response if user interrupted with a newer voice prompt.
      if (reqId != _activeRequestId) return null;

      final assistantMsg = AiMessage(
        role: 'assistant',
        content: response.text,
        isError: response.isError,
        usedSources: response.usedSources,
      );
      messages.add(assistantMsg);
      _persistMessage(assistantMsg);
      return assistantMsg;
    } finally {
      if (reqId == _activeRequestId) {
        isThinking.value = false;
        _currentForceAutoExecute = false;
      }
    }
  }

  // ── Gemini Read-Only Tool Declarations & Execution ──────────────────────────

  List<Map<String, dynamic>> _buildToolDeclarations({
    required Set<AiDomain> alreadyLoaded,
    required Set<String> alreadyLoadedNoteIds,
    required bool skipTrackerContext,
  }) {
    final tools = <Map<String, dynamic>>[];

    if (_isDomainPermitted(AiDomain.habits) && !alreadyLoaded.contains(AiDomain.habits)) {
      tools.add({
        'name': 'get_habits_data',
        'description': 'Fetch the user\'s habits, tasks, streaks, today status, and 30-day completion totals.',
        'parameters': {'type': 'OBJECT', 'properties': {}},
      });
    }
    if (_isDomainPermitted(AiDomain.journal) && !alreadyLoaded.contains(AiDomain.journal)) {
      tools.add({
        'name': 'get_journal_data',
        'description': 'Fetch the user\'s recent diary/journal entries with mood and full text.',
        'parameters': {'type': 'OBJECT', 'properties': {}},
      });
    }
    if (_isDomainPermitted(AiDomain.money) && !alreadyLoaded.contains(AiDomain.money)) {
      tools.add({
        'name': 'get_money_data',
        'description': 'Fetch the user\'s monthly income, expense, investment totals, category breakdown, and recent transactions.',
        'parameters': {'type': 'OBJECT', 'properties': {}},
      });
    }
    if (_isDomainPermitted(AiDomain.notes)) {
      if (!alreadyLoaded.contains(AiDomain.notes)) {
        tools.add({
          'name': 'get_notes_list',
          'description': 'List titles and short previews of the user\'s notes so you can pick the right note to read in full.',
          'parameters': {'type': 'OBJECT', 'properties': {}},
        });
      }
      final hasUnloadedNotes = Get.find<NoteController>()
          .notes
          .any((n) => !alreadyLoadedNoteIds.contains(n.id));
      if (hasUnloadedNotes) {
        tools.add({
          'name': 'get_note_full',
          'description': 'Fetch the full text of a specific note by its title (case-insensitive match).',
          'parameters': {
            'type': 'OBJECT',
            'properties': {
              'title': {
                'type': 'STRING',
                'description': 'Title or keywords from the note title to look up.',
              },
            },
            'required': ['title'],
          },
        });
      }
    }
    if (!skipTrackerContext &&
        _isDomainPermitted(AiDomain.trackers) &&
        !alreadyLoaded.contains(AiDomain.trackers)) {
      tools.add({
        'name': 'get_trackers_data',
        'description': 'Fetch custom tracker logs (study trackers, mistake notebooks, vocab lists, revision schedules). Optionally filter by tracker name.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'name': {
              'type': 'STRING',
              'description': 'Optional tracker name to fetch only one tracker.',
            },
          },
        },
      });
    }
    if (_isDomainPermitted(AiDomain.metrics) && !alreadyLoaded.contains(AiDomain.metrics)) {
      tools.add({
        'name': 'get_metrics_data',
        'description': 'Fetch the user\'s body weight, height logs, and 90-day trend.',
        'parameters': {'type': 'OBJECT', 'properties': {}},
      });
    }
    if (_isDomainPermitted(AiDomain.reminders) && !alreadyLoaded.contains(AiDomain.reminders)) {
      tools.add({
        'name': 'get_reminders_data',
        'description': 'Fetch the user\'s upcoming reminders and recurrence schedule.',
        'parameters': {'type': 'OBJECT', 'properties': {}},
      });
    }

    // ── Write / Action Tools (enabled by single master permission) ──
    if (aiCanPerformActions.value && Get.isRegistered<TaskController>()) {
      tools.add({
        'name': 'create_task',
        'description': 'Create a new task or habit for the user.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'title': {'type': 'STRING', 'description': 'Short task or habit title.'},
            'isTask': {'type': 'BOOLEAN', 'description': 'true for a task, false for a habit.'},
            'type': {'type': 'STRING', 'description': '"checkbox" or "counter". Defaults to "checkbox".'},
            'recurrence': {'type': 'STRING', 'description': '"once", "daily", "weekly", or "monthly".'},
            'dueDate': {'type': 'STRING', 'description': 'Optional due date in YYYY-MM-DD format.'},
            'reminderTime': {'type': 'STRING', 'description': 'Optional reminder time in 24h HH:MM format.'},
            'description': {'type': 'STRING', 'description': 'Optional description.'},
          },
          'required': ['title'],
        },
      });
      tools.add({
        'name': 'complete_task',
        'description': 'Mark an existing checkbox task or habit as done (or not done) for a date.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'title': {'type': 'STRING', 'description': 'Title of the task or habit.'},
            'date': {'type': 'STRING', 'description': 'Optional date in YYYY-MM-DD (defaults to today).'},
            'done': {'type': 'BOOLEAN', 'description': 'true to mark done, false to mark pending. Defaults to true.'},
          },
          'required': ['title'],
        },
      });
      tools.add({
        'name': 'log_habit_count',
        'description': 'Add to or set the count for a counter habit (e.g., 10 push-ups done).',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'title': {'type': 'STRING', 'description': 'Title of the counter habit.'},
            'count': {'type': 'INTEGER', 'description': 'Positive count value.'},
            'mode': {'type': 'STRING', 'description': '"add" to increment (default) or "set" to replace today\'s count.'},
            'date': {'type': 'STRING', 'description': 'Optional date in YYYY-MM-DD (defaults to today).'},
          },
          'required': ['title', 'count'],
        },
      });
    }

    if (aiCanPerformActions.value && Get.isRegistered<NoteController>()) {
      tools.add({
        'name': 'create_note',
        'description': 'Create a new note with title, body text, and optional folder name.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'title': {'type': 'STRING', 'description': 'Note title.'},
            'body': {'type': 'STRING', 'description': 'Note content text.'},
            'folderName': {'type': 'STRING', 'description': 'Optional existing folder name.'},
          },
          'required': ['title', 'body'],
        },
      });
      tools.add({
        'name': 'update_note',
        'description': 'Append text to or replace the content of an existing note.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'title': {'type': 'STRING', 'description': 'Existing note title.'},
            'text': {'type': 'STRING', 'description': 'Text to append or replace with.'},
            'mode': {'type': 'STRING', 'description': '"append" (default) or "replace".'},
          },
          'required': ['title', 'text'],
        },
      });
    }

    if (aiCanPerformActions.value && Get.isRegistered<JournalController>()) {
      tools.add({
        'name': 'save_journal_entry',
        'description': 'Create or update a journal entry for a specific date.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'date': {'type': 'STRING', 'description': 'Date in YYYY-MM-DD (defaults to today).'},
            'title': {'type': 'STRING', 'description': 'Entry title.'},
            'body': {'type': 'STRING', 'description': 'Entry text.'},
            'mood': {'type': 'STRING', 'description': 'Optional single mood emoji.'},
          },
          'required': ['body'],
        },
      });
      tools.add({
        'name': 'add_transaction',
        'description': 'Log an income, expense, or investment transaction.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'type': {'type': 'STRING', 'description': '"income", "expense", or "investment".'},
            'amount': {'type': 'NUMBER', 'description': 'Amount in INR (positive number).'},
            'category': {'type': 'STRING', 'description': 'Category such as Food, Travel, Salary, Study.'},
            'note': {'type': 'STRING', 'description': 'Optional note.'},
            'date': {'type': 'STRING', 'description': 'Optional YYYY-MM-DD (defaults to today).'},
          },
          'required': ['type', 'amount', 'category'],
        },
      });
    }

    if (aiCanPerformActions.value && Get.isRegistered<ReminderController>()) {
      tools.add({
        'name': 'add_reminder',
        'description': 'Create a scheduled reminder notification.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'title': {'type': 'STRING', 'description': 'Reminder title.'},
            'dateTime': {'type': 'STRING', 'description': 'Local ISO date-time YYYY-MM-DDTHH:MM.'},
            'recurrence': {'type': 'STRING', 'description': '"once" (default), "daily", or "weekly".'},
          },
          'required': ['title', 'dateTime'],
        },
      });
      tools.add({
        'name': 'complete_reminder',
        'description': 'Mark an existing reminder as completed (advances recurring reminders).',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'title': {'type': 'STRING', 'description': 'Title of the reminder.'},
          },
          'required': ['title'],
        },
      });
    }

    if (aiCanPerformActions.value && Get.isRegistered<MetricController>()) {
      tools.add({
        'name': 'log_body_metric',
        'description': 'Log weight (kg) and optional height (cm) body metric.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'weight': {'type': 'NUMBER', 'description': 'Weight in kg.'},
            'height': {'type': 'NUMBER', 'description': 'Optional height in cm.'},
            'note': {'type': 'STRING', 'description': 'Optional note.'},
            'date': {'type': 'STRING', 'description': 'Optional YYYY-MM-DD (defaults to today).'},
          },
          'required': ['weight'],
        },
      });
    }

    if (aiCanPerformActions.value && Get.isRegistered<TrackerController>()) {
      tools.add({
        'name': 'add_revision_topic',
        'description': 'Add a topic to a spaced-repetition Revision tracker (auto-schedules Day 3/7/21 reminders).',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'trackerName': {'type': 'STRING', 'description': 'Name of the revision tracker.'},
            'topic': {'type': 'STRING', 'description': 'Topic name to schedule.'},
            'firstLearnedDate': {'type': 'STRING', 'description': 'Optional YYYY-MM-DD (defaults to today).'},
          },
          'required': ['trackerName', 'topic'],
        },
      });
    }

    return tools;
  }

  DateTime _parseDateOrToday(String? raw) {
    if (raw != null && raw.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(raw.trim());
      if (parsed != null) return parsed;
    }
    return DateTime.now();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, "0")}-${d.day.toString().padLeft(2, "0")}';

  Future<Map<String, dynamic>> _runOrQueueAction({
    required String domain,
    required String title,
    required String detail,
    required Future<String> Function() execute,
  }) async {
    if (aiConfirmActions.value && !_currentForceAutoExecute) {
      pendingActions.add(AiPendingAction(
        id: _uuid.v4(),
        domain: domain,
        title: title,
        detail: detail,
        execute: execute,
      ));
      return {
        'status': 'awaiting_user_confirmation',
        'action': title,
        'detail': detail,
        '_sourceLabel': 'Pending: $title',
      };
    }
    final summary = await execute();
    if (_currentForceAutoExecute) {
      talkSessionActions.add(summary);
    }
    return {
      'status': 'completed',
      'summary': summary,
      '_sourceLabel': 'Action: $domain',
    };
  }

  /// Finds items matching [query] case-insensitively (prefers exact match).
  List<T> _matchByTitle<T>(
    Iterable<T> items,
    String query,
    String Function(T item) labelOf,
  ) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    final exact = items.where((i) => labelOf(i).trim().toLowerCase() == q).toList();
    if (exact.isNotEmpty) return exact;
    return items.where((i) => labelOf(i).toLowerCase().contains(q)).toList();
  }

  Future<Map<String, dynamic>> _executeToolCall(
    String name,
    Map<String, dynamic> args,
  ) async {
    switch (name) {
      case 'get_habits_data':
        if (!_isDomainPermitted(AiDomain.habits)) {
          return {'error': 'Habits permission disabled'};
        }
        return {'data': _getHabitsSummary(), '_sourceLabel': 'Habits'};

      case 'get_journal_data':
        if (!_isDomainPermitted(AiDomain.journal)) {
          return {'error': 'Journal permission disabled'};
        }
        return {'data': _getJournalSummary(), '_sourceLabel': 'Journal'};

      case 'get_money_data':
        if (!_isDomainPermitted(AiDomain.money)) {
          return {'error': 'Money permission disabled'};
        }
        return {'data': _getMoneySummary(), '_sourceLabel': 'Money'};

      case 'get_notes_list':
        if (!_isDomainPermitted(AiDomain.notes)) {
          return {'error': 'Notes permission disabled'};
        }
        return {'data': _getNotesSummary(), '_sourceLabel': 'Notes'};

      case 'get_note_full':
        if (!_isDomainPermitted(AiDomain.notes)) {
          return {'error': 'Notes permission disabled'};
        }
        final query = (args['title']?.toString() ?? '').trim().toLowerCase();
        if (query.isEmpty) return {'error': 'Note title is required'};
        final noteCtrl = Get.find<NoteController>();
        final match = noteCtrl.notes.firstWhereOrNull(
          (n) => n.title.toLowerCase() == query,
        ) ?? noteCtrl.notes.firstWhereOrNull(
          (n) => n.title.toLowerCase().contains(query),
        );
        if (match == null) {
          return {'data': 'No note found matching "$query".'};
        }
        final body = match.body.length > _maxFullNoteChars
            ? '${match.body.substring(0, _maxFullNoteChars)}\n[Truncated]'
            : match.body;
        return {
          'title': match.title,
          'updatedAt': match.updatedAt.toIso8601String().split('T').first,
          'body': body.isEmpty ? 'No content' : body,
          '_sourceLabel': 'Note "${match.title}"',
        };

      case 'get_trackers_data':
        if (!_isDomainPermitted(AiDomain.trackers)) {
          return {'error': 'Trackers permission disabled'};
        }
        final trackerCtrl = Get.find<TrackerController>();
        final query = (args['name']?.toString() ?? '').trim().toLowerCase();
        if (query.isNotEmpty) {
          final match = trackerCtrl.trackers.firstWhereOrNull(
            (t) => t.name.toLowerCase() == query,
          ) ?? trackerCtrl.trackers.firstWhereOrNull(
            (t) => t.name.toLowerCase().contains(query),
          );
          if (match != null) {
            return {
              'data': await trackerCtrl.getTrackerSummaryForAI(match.id),
              '_sourceLabel': 'Tracker "${match.name}"',
            };
          }
        }
        return {
          'data': await trackerCtrl.getAllSummariesForAI(),
          '_sourceLabel': 'Trackers',
        };

      case 'get_metrics_data':
        if (!_isDomainPermitted(AiDomain.metrics)) {
          return {'error': 'Metrics permission disabled'};
        }
        return {'data': _getMetricsSummary(), '_sourceLabel': 'Metrics'};

      case 'get_reminders_data':
        if (!_isDomainPermitted(AiDomain.reminders)) {
          return {'error': 'Reminders permission disabled'};
        }
        return {'data': _getRemindersSummary(), '_sourceLabel': 'Reminders'};

      // ── Write Actions ──────────────────────────────────────────────────────
      case 'create_task': {
        if (!aiCanPerformActions.value || !Get.isRegistered<TaskController>()) {
          return {'error': 'AI Actions permission is disabled. Ask the user to enable "Allow AI to perform actions".'};
        }
        final title = (args['title']?.toString() ?? '').trim();
        if (title.isEmpty) return {'error': 'Task title is required.'};
        final isTask = args['isTask'] as bool? ?? true;
        final rawType = (args['type']?.toString() ?? 'checkbox').toLowerCase();
        final type = rawType == 'counter' ? 'counter' : 'checkbox';
        final rawRec = (args['recurrence']?.toString() ?? (isTask ? 'once' : 'daily')).toLowerCase();
        final recurrence = ['once', 'daily', 'weekly', 'monthly'].contains(rawRec)
            ? rawRec
            : (isTask ? 'once' : 'daily');
        final dueDate = args['dueDate'] != null
            ? DateTime.tryParse(args['dueDate'].toString())
            : null;
        final reminderTime = args['reminderTime']?.toString().trim();
        final description = args['description']?.toString().trim();

        final label = isTask ? 'Create task "$title"' : 'Create habit "$title"';
        final detailParts = <String>[
          recurrence,
          if (type == 'counter') 'counter',
          if (dueDate != null) 'due ${_fmtDate(dueDate)}',
          if (reminderTime != null && reminderTime.isNotEmpty) 'at $reminderTime',
        ];
        final taskCtrl = Get.find<TaskController>();
        return _runOrQueueAction(
          domain: 'Habits',
          title: label,
          detail: detailParts.join(' · '),
          execute: () async {
            final model = TaskModel(
              id: _uuid.v4(),
              title: title,
              type: type,
              recurrence: recurrence,
              createdAt: DateTime.now(),
              showOnHome: true,
              description: (description?.isNotEmpty == true) ? description : null,
              dueDate: dueDate,
              reminderTime: (reminderTime?.isNotEmpty == true) ? reminderTime : null,
              isTask: isTask,
            );
            await taskCtrl.addTask(model);
            return 'Created ${isTask ? "task" : "habit"} "$title" (${detailParts.join(", ")})';
          },
        );
      }

      case 'complete_task': {
        if (!aiCanPerformActions.value || !Get.isRegistered<TaskController>()) {
          return {'error': 'AI Actions permission is disabled. Ask the user to enable "Allow AI to perform actions".'};
        }
        final taskCtrl = Get.find<TaskController>();
        final query = args['title']?.toString() ?? '';
        final matches = _matchByTitle(taskCtrl.tasks, query, (t) => t.title);
        if (matches.isEmpty) {
          return {'error': 'No task or habit found matching "$query".'};
        }
        if (matches.length > 1) {
          return {
            'error': 'Multiple items match "$query". Ask the user which one.',
            'candidates': matches.map((m) => m.title).toList(),
          };
        }
        final task = matches.first;
        final date = _parseDateOrToday(args['date']?.toString());
        final desiredDone = args['done'] as bool? ?? true;
        return _runOrQueueAction(
          domain: 'Habits',
          title: '${desiredDone ? "Complete" : "Uncheck"} "${task.title}"',
          detail: 'Date: ${_fmtDate(date)}',
          execute: () async {
            final currentDone = taskCtrl.todayLogs[task.id]?.done == true;
            final isToday = _fmtDate(date) == _fmtDate(DateTime.now());
            if (!isToday || currentDone != desiredDone) {
              await taskCtrl.toggleDone(task.id, date);
            }
            return 'Marked "${task.title}" as ${desiredDone ? "done" : "pending"} for ${_fmtDate(date)}';
          },
        );
      }

      case 'log_habit_count': {
        if (!aiCanPerformActions.value || !Get.isRegistered<TaskController>()) {
          return {'error': 'AI Actions permission is disabled. Ask the user to enable "Allow AI to perform actions".'};
        }
        final taskCtrl = Get.find<TaskController>();
        final query = args['title']?.toString() ?? '';
        final rawCount = args['count'];
        final count = rawCount is num ? rawCount.toInt() : int.tryParse(rawCount?.toString() ?? '');
        if (count == null || count < 0) {
          return {'error': 'A non-negative integer count is required.'};
        }
        final matches = _matchByTitle(
          taskCtrl.tasks.where((t) => t.type == 'counter'),
          query,
          (t) => t.title,
        );
        if (matches.isEmpty) {
          return {'error': 'No counter habit found matching "$query".'};
        }
        if (matches.length > 1) {
          return {
            'error': 'Multiple counter habits match "$query". Ask the user which one.',
            'candidates': matches.map((m) => m.title).toList(),
          };
        }
        final habit = matches.first;
        final mode = (args['mode']?.toString() ?? 'add').toLowerCase() == 'set' ? 'set' : 'add';
        final date = _parseDateOrToday(args['date']?.toString());
        return _runOrQueueAction(
          domain: 'Habits',
          title: mode == 'add' ? 'Add +$count to "${habit.title}"' : 'Set "${habit.title}" to $count',
          detail: 'Date: ${_fmtDate(date)}',
          execute: () async {
            if (mode == 'add') {
              await taskCtrl.addCount(habit.id, date, count);
              return 'Added +$count to "${habit.title}" on ${_fmtDate(date)}';
            } else {
              await taskCtrl.updateCount(habit.id, date, count);
              return 'Set "${habit.title}" to $count on ${_fmtDate(date)}';
            }
          },
        );
      }

      case 'create_note': {
        if (!aiCanPerformActions.value || !Get.isRegistered<NoteController>()) {
          return {'error': 'AI Actions permission is disabled. Ask the user to enable "Allow AI to perform actions".'};
        }
        final noteCtrl = Get.find<NoteController>();
        final title = (args['title']?.toString() ?? '').trim();
        final body = args['body']?.toString() ?? '';
        if (title.isEmpty) return {'error': 'Note title is required.'};
        final folderName = (args['folderName']?.toString() ?? '').trim();
        String folderId = '';
        String folderLabel = 'Unfiled';
        if (folderName.isNotEmpty) {
          final matches = _matchByTitle(noteCtrl.folders, folderName, (f) => f.name);
          if (matches.isNotEmpty) {
            folderId = matches.first.id;
            folderLabel = matches.first.name;
          }
        }
        final preview = body.length > 80 ? '${body.substring(0, 80)}...' : body;
        return _runOrQueueAction(
          domain: 'Notes',
          title: 'Create note "$title"',
          detail: 'Folder: $folderLabel${preview.isNotEmpty ? " · $preview" : ""}',
          execute: () async {
            final created = await noteCtrl.addNote(folderId: folderId, title: title);
            await noteCtrl.updateNote(created.copyWith(
              title: title,
              body: body,
              updatedAt: DateTime.now(),
            ));
            return 'Created note "$title" in $folderLabel';
          },
        );
      }

      case 'update_note': {
        if (!aiCanPerformActions.value || !Get.isRegistered<NoteController>()) {
          return {'error': 'AI Actions permission is disabled. Ask the user to enable "Allow AI to perform actions".'};
        }
        final noteCtrl = Get.find<NoteController>();
        final query = args['title']?.toString() ?? '';
        final text = args['text']?.toString() ?? '';
        final mode = (args['mode']?.toString() ?? 'append').toLowerCase() == 'replace' ? 'replace' : 'append';
        final matches = _matchByTitle(noteCtrl.notes, query, (n) => n.title);
        if (matches.isEmpty) {
          return {'error': 'No note found matching "$query".'};
        }
        if (matches.length > 1) {
          return {
            'error': 'Multiple notes match "$query". Ask the user which one.',
            'candidates': matches.map((m) => m.title).toList(),
          };
        }
        final note = matches.first;
        final preview = text.length > 80 ? '${text.substring(0, 80)}...' : text;
        return _runOrQueueAction(
          domain: 'Notes',
          title: '${mode == "append" ? "Append to" : "Replace"} note "${note.title}"',
          detail: preview,
          execute: () async {
            final newBody = mode == 'append'
                ? (note.body.isEmpty ? text : '${note.body}\n\n$text')
                : text;
            await noteCtrl.updateNote(note.copyWith(
              body: newBody,
              updatedAt: DateTime.now(),
            ));
            return 'Updated note "${note.title}" ($mode)';
          },
        );
      }

      case 'save_journal_entry': {
        if (!aiCanPerformActions.value || !Get.isRegistered<JournalController>()) {
          return {'error': 'AI Actions permission is disabled. Ask the user to enable "Allow AI to perform actions".'};
        }
        final journalCtrl = Get.find<JournalController>();
        final date = _parseDateOrToday(args['date']?.toString());
        final body = args['body']?.toString() ?? '';
        final title = (args['title']?.toString() ?? '').trim();
        final mood = args['mood']?.toString().trim();
        final preview = body.length > 80 ? '${body.substring(0, 80)}...' : body;
        return _runOrQueueAction(
          domain: 'Journal',
          title: 'Save journal entry (${_fmtDate(date)})',
          detail: '${mood?.isNotEmpty == true ? "$mood " : ""}${title.isNotEmpty ? "$title · " : ""}$preview',
          execute: () async {
            await journalCtrl.saveEntry(
              date: date,
              title: title,
              body: body,
              mood: (mood?.isNotEmpty == true) ? mood : null,
            );
            return 'Saved journal entry for ${_fmtDate(date)}';
          },
        );
      }

      case 'add_transaction': {
        if (!aiCanPerformActions.value || !Get.isRegistered<JournalController>()) {
          return {'error': 'AI Actions permission is disabled. Ask the user to enable "Allow AI to perform actions".'};
        }
        final journalCtrl = Get.find<JournalController>();
        final rawType = (args['type']?.toString() ?? 'expense').toLowerCase();
        final type = ['income', 'expense', 'investment'].contains(rawType) ? rawType : 'expense';
        final rawAmount = args['amount'];
        final amount = rawAmount is num
            ? rawAmount.toDouble()
            : double.tryParse(rawAmount?.toString() ?? '');
        if (amount == null || amount <= 0) {
          return {'error': 'A positive amount is required.'};
        }
        final category = (args['category']?.toString() ?? 'General').trim();
        final note = (args['note']?.toString() ?? '').trim();
        final date = _parseDateOrToday(args['date']?.toString());
        return _runOrQueueAction(
          domain: 'Money',
          title: 'Log $type ₹${amount.toStringAsFixed(0)}',
          detail: '$category · ${_fmtDate(date)}${note.isNotEmpty ? " · $note" : ""}',
          execute: () async {
            await journalCtrl.addTransaction(
              amount: amount,
              type: type,
              category: category,
              note: note,
              date: date,
            );
            return 'Logged $type ₹${amount.toStringAsFixed(0)} ($category)';
          },
        );
      }

      case 'add_reminder': {
        if (!aiCanPerformActions.value || !Get.isRegistered<ReminderController>()) {
          return {'error': 'AI Actions permission is disabled. Ask the user to enable "Allow AI to perform actions".'};
        }
        final reminderCtrl = Get.find<ReminderController>();
        final title = (args['title']?.toString() ?? '').trim();
        final rawDt = args['dateTime']?.toString() ?? '';
        final dt = DateTime.tryParse(rawDt);
        if (title.isEmpty || dt == null) {
          return {'error': 'Valid title and YYYY-MM-DDTHH:MM dateTime are required.'};
        }
        final rawRec = (args['recurrence']?.toString() ?? 'once').toLowerCase();
        final recurrence = (rawRec == 'daily' || rawRec == 'weekly') ? rawRec : null;
        final timeStr = '${dt.hour.toString().padLeft(2, "0")}:${dt.minute.toString().padLeft(2, "0")}';
        return _runOrQueueAction(
          domain: 'Reminders',
          title: 'Add reminder "$title"',
          detail: '${_fmtDate(dt)} at $timeStr${recurrence != null ? " ($recurrence)" : ""}',
          execute: () async {
            await reminderCtrl.addReminder(
              title: title,
              dateTime: dt,
              recurrence: recurrence,
            );
            return 'Scheduled reminder "$title" for ${_fmtDate(dt)} at $timeStr';
          },
        );
      }

      case 'complete_reminder': {
        if (!aiCanPerformActions.value || !Get.isRegistered<ReminderController>()) {
          return {'error': 'AI Actions permission is disabled. Ask the user to enable "Allow AI to perform actions".'};
        }
        final reminderCtrl = Get.find<ReminderController>();
        final query = args['title']?.toString() ?? '';
        final matches = _matchByTitle(
          reminderCtrl.upcomingReminders,
          query,
          (r) => r.title,
        );
        if (matches.isEmpty) {
          return {'error': 'No upcoming reminder found matching "$query".'};
        }
        if (matches.length > 1) {
          return {
            'error': 'Multiple reminders match "$query". Ask the user which one.',
            'candidates': matches.map((m) => m.title).toList(),
          };
        }
        final r = matches.first;
        return _runOrQueueAction(
          domain: 'Reminders',
          title: 'Complete reminder "${r.title}"',
          detail: r.recurrenceLabel,
          execute: () async {
            await reminderCtrl.markCompleted(r.id);
            return 'Completed reminder "${r.title}"';
          },
        );
      }

      case 'log_body_metric': {
        if (!aiCanPerformActions.value || !Get.isRegistered<MetricController>()) {
          return {'error': 'AI Actions permission is disabled. Ask the user to enable "Allow AI to perform actions".'};
        }
        final metricCtrl = Get.find<MetricController>();
        final rawWeight = args['weight'];
        final weight = rawWeight is num
            ? rawWeight.toDouble()
            : double.tryParse(rawWeight?.toString() ?? '');
        if (weight == null || weight <= 0) {
          return {'error': 'A positive weight in kg is required.'};
        }
        final rawHeight = args['height'];
        final height = rawHeight is num
            ? rawHeight.toDouble()
            : (rawHeight != null ? double.tryParse(rawHeight.toString()) : null);
        final note = args['note']?.toString().trim();
        final date = _parseDateOrToday(args['date']?.toString());
        return _runOrQueueAction(
          domain: 'Metrics',
          title: 'Log weight ${weight.toStringAsFixed(1)} kg',
          detail: '${_fmtDate(date)}${height != null ? " · ${height.toStringAsFixed(0)} cm" : ""}',
          execute: () async {
            await metricCtrl.addMetric(
              weight: weight,
              height: height,
              date: date,
              note: (note?.isNotEmpty == true) ? note : null,
            );
            return 'Logged body metric: ${weight.toStringAsFixed(1)} kg on ${_fmtDate(date)}';
          },
        );
      }

      case 'add_revision_topic': {
        if (!aiCanPerformActions.value || !Get.isRegistered<TrackerController>()) {
          return {'error': 'AI Actions permission is disabled. Ask the user to enable "Allow AI to perform actions".'};
        }
        final trackerCtrl = Get.find<TrackerController>();
        final tQuery = args['trackerName']?.toString() ?? '';
        final topic = (args['topic']?.toString() ?? '').trim();
        if (topic.isEmpty) return {'error': 'Topic name is required.'};
        final matches = _matchByTitle(
          trackerCtrl.trackers.where((t) => t.type == TrackerType.revision),
          tQuery,
          (t) => t.name,
        );
        if (matches.isEmpty) {
          return {'error': 'No revision tracker found matching "$tQuery".'};
        }
        final tracker = matches.first;
        final learned = _parseDateOrToday(args['firstLearnedDate']?.toString());
        return _runOrQueueAction(
          domain: 'Trackers',
          title: 'Schedule revision "$topic"',
          detail: '${tracker.name} · Learned ${_fmtDate(learned)} (Day 3/7/21)',
          execute: () async {
            await trackerCtrl.addRevisionTopic(
              trackerId: tracker.id,
              topic: topic,
              firstLearned: learned,
            );
            return 'Scheduled "$topic" in ${tracker.name} (Day 3, 7, 21 reminders set)';
          },
        );
      }

      default:
        return {'error': 'Unknown tool: $name'};
    }
  }

  // ── Domain Context Formatters ───────────────────────────────────────────────

  String _getHabitsSummary({List<String> focusTaskIds = const []}) {
    final taskCtrl = Get.find<TaskController>();
    if (taskCtrl.tasks.isEmpty) return 'No habits or tasks configured.';

    final habits = taskCtrl.tasks.where((t) => !t.isTask).toList();
    final tasks = taskCtrl.tasks.where((t) => t.isTask).toList();
    final buffer = StringBuffer();

    if (habits.isNotEmpty) {
      buffer.writeln('Habits:');
      for (final h in habits) {
        final todayLog = taskCtrl.todayLogs[h.id];
        final logs30 = taskCtrl.logsForTaskInDays(h.id, 30);
        final activeDays = logs30.where((l) => l.done || l.count > 0).length;
        final streak = taskCtrl.currentStreakFor(h.id);
        final dueLabel = h.shouldShowToday ? 'scheduled today' : 'not due today';

        if (h.type == 'counter') {
          final todayCount = todayLog?.count ?? 0;
          final total30 = logs30.fold<int>(0, (acc, l) => acc + l.count);
          buffer.writeln(
            '- ${h.title} (counter, ${h.recurrence}, $dueLabel): '
            'today=$todayCount | streak=${streak}d | 30d active days=$activeDays | 30d total=$total30',
          );
        } else {
          final doneToday = todayLog?.done == true;
          buffer.writeln(
            '- ${h.title} (checkbox, ${h.recurrence}, $dueLabel): '
            'today=${doneToday ? "Done" : "Pending"} | streak=${streak}d | 30d completions=$activeDays',
          );
        }

        // Detailed day-by-day history when user asks about a specific habit
        if (focusTaskIds.contains(h.id) && logs30.isNotEmpty) {
          final sorted = List.of(logs30)..sort((a, b) => b.date.compareTo(a.date));
          final days = sorted.take(30).map((l) {
            final d = l.date.toIso8601String().split('T').first;
            final val = h.type == 'counter' ? '${l.count}' : (l.done ? 'done' : 'missed');
            return '$d:$val';
          }).join(', ');
          buffer.writeln('  30d daily logs: $days');
        }
      }
    }

    if (tasks.isNotEmpty) {
      buffer.writeln('\nTasks:');
      for (final t in tasks) {
        final todayLog = taskCtrl.todayLogs[t.id];
        final doneToday = todayLog?.done == true || (t.type == 'counter' && (todayLog?.count ?? 0) > 0);
        final dueLabel = t.shouldShowToday
            ? 'due today'
            : (t.dueDate != null
                ? 'due ${t.dueDate!.toIso8601String().split("T").first}'
                : 'not due today');
        buffer.writeln(
          '- ${t.title} (${t.recurrence}, $dueLabel): ${doneToday ? "Done" : "Pending"}',
        );
      }
    }

    return buffer.toString();
  }

  String _getJournalSummary() {
    final journalCtrl = Get.find<JournalController>();
    if (journalCtrl.entries.isEmpty) return 'No journal entries.';
    final buffer = StringBuffer();
    for (final e in journalCtrl.entries.take(5)) {
      buffer.writeln('[Date: ${e.date.toIso8601String().split("T").first}, Mood: ${e.mood ?? "None"}]');
      buffer.writeln('Title: ${e.title}');
      buffer.writeln('Content: ${e.body}');
      buffer.writeln('---');
    }
    return buffer.toString();
  }

  String _getMoneySummary() {
    final journalCtrl = Get.find<JournalController>();
    if (journalCtrl.transactions.isEmpty) return 'No money transactions logged.';

    final now = DateTime.now();
    final summary = journalCtrl.monthlySummary(now.year, now.month);
    final income = summary['income'] ?? 0;
    final expense = summary['expense'] ?? 0;
    final investment = summary['investment'] ?? 0;
    final balance = income - expense - investment;

    final monthTxs = journalCtrl.transactionsForMonth(now.year, now.month);
    final expenseByCategory = <String, double>{};
    for (final tx in monthTxs.where((t) => t.type == 'expense')) {
      final cat = tx.category.isEmpty ? 'Uncategorized' : tx.category;
      expenseByCategory[cat] = (expenseByCategory[cat] ?? 0) + tx.amount;
    }
    final sortedCats = expenseByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final buffer = StringBuffer();
    buffer.writeln(
      'This month (${now.year}-${now.month.toString().padLeft(2, "0")}) totals (INR ₹): '
      'Income=₹${income.toStringAsFixed(0)}, Expense=₹${expense.toStringAsFixed(0)}, '
      'Investment=₹${investment.toStringAsFixed(0)}, Net Balance=₹${balance.toStringAsFixed(0)}',
    );
    if (sortedCats.isNotEmpty) {
      buffer.writeln('Expense by category:');
      for (final c in sortedCats.take(8)) {
        buffer.writeln('- ${c.key}: ₹${c.value.toStringAsFixed(0)}');
      }
    }
    buffer.writeln('Recent transactions (up to 15):');
    for (final tx in journalCtrl.transactions.take(15)) {
      final d = tx.date.toIso8601String().split('T').first;
      buffer.writeln(
        '- $d | ${tx.type} | ₹${tx.amount.toStringAsFixed(0)} | ${tx.category}${tx.note.isNotEmpty ? " (${tx.note})" : ""}',
      );
    }
    return buffer.toString();
  }

  String _getNotesSummary({List<String> fullNoteIds = const []}) {
    final noteCtrl = Get.find<NoteController>();
    if (noteCtrl.notes.isEmpty) return 'No notes found.';
    final buffer = StringBuffer();

    // Include FULL body for any note explicitly mentioned in the user's prompt.
    if (fullNoteIds.isNotEmpty) {
      buffer.writeln('Full matched note(s):');
      for (final id in fullNoteIds) {
        final note = noteCtrl.notes.firstWhereOrNull((n) => n.id == id);
        if (note == null) continue;
        final body = note.body.length > _maxFullNoteChars
            ? '${note.body.substring(0, _maxFullNoteChars)}\n[Truncated]'
            : (note.body.isEmpty ? 'No content' : note.body);
        buffer.writeln('=== Note: ${note.title} (updated ${note.updatedAt.toIso8601String().split("T").first}) ===');
        buffer.writeln(body);
        buffer.writeln('===================================');
      }
      buffer.writeln();
    }

    // Add brief index of other notes so AI knows what exists.
    final sorted = List.of(noteCtrl.notes)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final others = sorted.where((n) => !fullNoteIds.contains(n.id)).take(10).toList();
    if (others.isNotEmpty) {
      buffer.writeln('Other recent notes (titles & excerpts):');
      for (final n in others) {
        final cleanBody = n.body.replaceAll(RegExp(r'\s+'), ' ').trim();
        final excerpt = cleanBody.length > 250
            ? '${cleanBody.substring(0, 250)}...'
            : (cleanBody.isEmpty ? 'No content' : cleanBody);
        buffer.writeln('- Title: ${n.title}${n.isPinned ? " [Pinned]" : ""}');
        buffer.writeln('  Content: $excerpt');
      }
    }
    return buffer.toString();
  }

  String _getMetricsSummary() {
    final metricCtrl = Get.find<MetricController>();
    if (metricCtrl.metrics.isEmpty) return 'No body metrics logged.';
    final buffer = StringBuffer();
    final latest = metricCtrl.latestMetric;
    if (latest != null) {
      buffer.writeln(
        'Latest (${latest.date.toIso8601String().split("T").first}): '
        'Weight=${latest.weight.toStringAsFixed(1)} kg'
        '${latest.height != null ? ", Height=${latest.height!.toStringAsFixed(0)} cm" : ""}',
      );
    }
    final chart = metricCtrl.chartMetrics;
    if (chart.length >= 2) {
      final first = chart.first.weight;
      final last = chart.last.weight;
      final diff = last - first;
      final sign = diff >= 0 ? '+' : '';
      buffer.writeln('90-day weight change: $sign${diff.toStringAsFixed(1)} kg');
    }
    buffer.writeln('Recent entries (up to 10):');
    for (final m in metricCtrl.metrics.take(10)) {
      final d = m.date.toIso8601String().split('T').first;
      buffer.writeln(
        '- $d: ${m.weight.toStringAsFixed(1)} kg'
        '${m.height != null ? ", ${m.height!.toStringAsFixed(0)} cm" : ""}'
        '${m.note != null && m.note!.isNotEmpty ? " (${m.note})" : ""}',
      );
    }
    return buffer.toString();
  }

  String _getRemindersSummary() {
    final reminderCtrl = Get.find<ReminderController>();
    final upcoming = reminderCtrl.upcomingReminders.take(15).toList();
    if (upcoming.isEmpty) return 'No upcoming reminders.';
    final buffer = StringBuffer();
    for (final r in upcoming) {
      final next = r.nextOccurrence;
      final d = '${next.year}-${next.month.toString().padLeft(2, "0")}-${next.day.toString().padLeft(2, "0")} '
          '${next.hour.toString().padLeft(2, "0")}:${next.minute.toString().padLeft(2, "0")}';
      buffer.writeln('- $d | ${r.title} (${r.recurrenceLabel})');
    }
    return buffer.toString();
  }
}
