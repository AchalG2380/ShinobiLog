import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../core/ai_context_router.dart';
import '../../core/ai_service.dart';
import '../../core/user_session.dart';
import 'task_controller.dart';
import 'journal_controller.dart';
import 'note_controller.dart';
import 'tracker_controller.dart';
import 'metric_controller.dart';
import 'reminder_controller.dart';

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

  static const int _maxHistoryTurns = 16;
  static const int _maxFullNoteChars = 8000;

  RxList<AiMessage> messages = <AiMessage>[].obs;
  RxBool isThinking = false.obs;
  RxString currentPageContext = ''.obs;

  // AI Permissions toggles (all default to false for privacy)
  RxBool aiCanReadHabits = false.obs;
  RxBool aiCanReadJournal = false.obs;
  RxBool aiCanReadMoney = false.obs;
  RxBool aiCanReadNotes = false.obs;
  RxBool aiCanReadTrackers = false.obs;
  RxBool aiCanReadMetrics = false.obs;
  RxBool aiCanReadReminders = false.obs;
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
      }
    } catch (e) {
      UserSession.reportError('load AI permissions', e, showSnackbar: false);
    }
  }

  Future<void> setPermission(String key, bool value) async {
    final prevHabits = aiCanReadHabits.value;
    final prevJournal = aiCanReadJournal.value;
    final prevMoney = aiCanReadMoney.value;
    final prevNotes = aiCanReadNotes.value;
    final prevTrackers = aiCanReadTrackers.value;
    final prevMetrics = aiCanReadMetrics.value;
    final prevReminders = aiCanReadReminders.value;

    switch (key) {
      case 'habits':
        aiCanReadHabits.value = value;
        break;
      case 'journal':
        aiCanReadJournal.value = value;
        break;
      case 'money':
        aiCanReadMoney.value = value;
        break;
      case 'notes':
        aiCanReadNotes.value = value;
        break;
      case 'trackers':
        aiCanReadTrackers.value = value;
        break;
      case 'metrics':
        aiCanReadMetrics.value = value;
        break;
      case 'reminders':
        aiCanReadReminders.value = value;
        break;
    }

    try {
      await _prefsRef.set({
        'aiCanReadHabits': aiCanReadHabits.value,
        'aiCanReadJournal': aiCanReadJournal.value,
        'aiCanReadMoney': aiCanReadMoney.value,
        'aiCanReadNotes': aiCanReadNotes.value,
        'aiCanReadTrackers': aiCanReadTrackers.value,
        'aiCanReadMetrics': aiCanReadMetrics.value,
        'aiCanReadReminders': aiCanReadReminders.value,
      }, SetOptions(merge: true));
    } catch (e) {
      aiCanReadHabits.value = prevHabits;
      aiCanReadJournal.value = prevJournal;
      aiCanReadMoney.value = prevMoney;
      aiCanReadNotes.value = prevNotes;
      aiCanReadTrackers.value = prevTrackers;
      aiCanReadMetrics.value = prevMetrics;
      aiCanReadReminders.value = prevReminders;
      UserSession.reportError('save AI permissions', e);
    }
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

  Future<void> sendMessage(
    String userText, {
    bool skipTrackerContext = false,
    String? activeEntryContext,
  }) async {
    final trimmed = userText.trim();
    if (trimmed.isEmpty || isThinking.value) return;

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

      final assistantMsg = AiMessage(
        role: 'assistant',
        content: response.text,
        isError: response.isError,
        usedSources: response.usedSources,
      );
      messages.add(assistantMsg);
      _persistMessage(assistantMsg);
    } finally {
      isThinking.value = false;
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

    return tools;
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
