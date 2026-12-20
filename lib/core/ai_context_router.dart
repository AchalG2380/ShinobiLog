enum AiDomain {
  habits,
  journal,
  money,
  notes,
  trackers,
  metrics,
  reminders,
}

class AiEntityRef {
  final String id;
  final String name;
  const AiEntityRef({required this.id, required this.name});
}

class AiRoutePlan {
  final Set<AiDomain> includedDomains;
  final List<String> matchedNoteIds;
  final List<String> matchedTrackerIds;
  final List<String> matchedTaskIds;
  final bool isBroadOverview;

  const AiRoutePlan({
    required this.includedDomains,
    this.matchedNoteIds = const [],
    this.matchedTrackerIds = const [],
    this.matchedTaskIds = const [],
    this.isBroadOverview = false,
  });
}

/// Deterministic, zero-latency context router that picks ONLY the data domains
/// and specific items relevant to a user's prompt + active screen.
class AiContextRouter {
  static final Map<AiDomain, RegExp> _domainPatterns = {
    AiDomain.habits: RegExp(
      r'\b(habit|habits|task|tasks|todo|to-do|routine|routines|streak|streaks|daily|weekly|monthly|consistency|check-in|checkbox|counter|done today|completed|pending)\b',
      caseSensitive: false,
    ),
    AiDomain.journal: RegExp(
      r'\b(journal|journals|diary|entry|entries|mood|moods|feeling|feelings|reflect|reflection|today.?s entry|my day|wrote today)\b',
      caseSensitive: false,
    ),
    AiDomain.money: RegExp(
      r'₹|\b(money|spend|spending|spent|expense|expenses|income|salary|budget|invest|investment|investments|invested|balance|savings|save|rupee|rupees|inr|rs\.?|transaction|transactions|cost|bought|paid|price|overspend|overspending|finance|financial)\b',
      caseSensitive: false,
    ),
    AiDomain.notes: RegExp(
      r'\b(note|notes|memo|memos|folder|folders|notebook|summarize|summary of my note|written|draft)\b',
      caseSensitive: false,
    ),
    AiDomain.trackers: RegExp(
      r'\b(tracker|trackers|revision|revisions|spaced|repetition|mistake|mistakes|vocab|vocabulary|nimcet|study|studied|syllabus|calculus|problems? solved|table|sheet|spreadsheet|log|logs)\b',
      caseSensitive: false,
    ),
    AiDomain.metrics: RegExp(
      r'\b(weight|height|bmi|body|metric|metrics|kg|kgs|kilo|kilos|cm|fitness|scale|gained|lost weight|gain weight|lose weight)\b',
      caseSensitive: false,
    ),
    AiDomain.reminders: RegExp(
      r'\b(reminder|reminders|remind|alarm|alarms|upcoming|alert|alerts|deadline|deadlines|due|schedule|scheduled)\b',
      caseSensitive: false,
    ),
  };

  static final RegExp _broadOverviewPattern = RegExp(
    r'\b(overall|everything|all my data|full summary|life summary|review my (day|week|month)|how am i doing|plan my day|daily briefing|morning briefing|catch me up|my progress)\b',
    caseSensitive: false,
  );

  static String _normalize(String text) =>
      text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  static bool _matchesEntityName(String normalizedPrompt, String rawName) {
    final name = _normalize(rawName);
    if (name.length < 3 || name == 'untitled') return false;
    // Match full phrase on word boundaries when possible, or substring for multi-word names.
    if (name.contains(' ')) {
      return normalizedPrompt.contains(name);
    }
    final escaped = RegExp.escape(name);
    return RegExp('\\b$escaped\\b').hasMatch(normalizedPrompt);
  }

  /// Compute which domains and specific named items should be pre-loaded.
  static AiRoutePlan route({
    required String prompt,
    String? pageContext,
    List<AiEntityRef> notes = const [],
    List<AiEntityRef> trackers = const [],
    List<AiEntityRef> tasks = const [],
    bool skipTrackerContext = false,
  }) {
    final normalizedPrompt = _normalize(prompt);
    final normalizedPage = _normalize(pageContext ?? '');
    final included = <AiDomain>{};
    final matchedNotes = <String>[];
    final matchedTrackers = <String>[];
    final matchedTasks = <String>[];

    // 1. Keyword intent matching on user prompt
    for (final entry in _domainPatterns.entries) {
      if (entry.value.hasMatch(normalizedPrompt)) {
        included.add(entry.key);
      }
    }

    // 2. Exact/phrase entity matching against user's real titles/names
    for (final note in notes) {
      if (_matchesEntityName(normalizedPrompt, note.name)) {
        matchedNotes.add(note.id);
        included.add(AiDomain.notes);
      }
    }

    for (final tracker in trackers) {
      if (_matchesEntityName(normalizedPrompt, tracker.name)) {
        matchedTrackers.add(tracker.id);
        included.add(AiDomain.trackers);
      }
    }

    for (final task in tasks) {
      if (_matchesEntityName(normalizedPrompt, task.name)) {
        matchedTasks.add(task.id);
        included.add(AiDomain.habits);
      }
    }

    // 3. Active page context (only adds the page's primary domain)
    if (normalizedPage.startsWith('journal')) {
      included.add(AiDomain.journal);
    } else if (normalizedPage.startsWith('money')) {
      included.add(AiDomain.money);
    } else if (normalizedPage.startsWith('habit') || normalizedPage.startsWith('stats')) {
      included.add(AiDomain.habits);
    } else if (normalizedPage.startsWith('notes')) {
      included.add(AiDomain.notes);
    } else if (normalizedPage.startsWith('reminder')) {
      included.add(AiDomain.reminders);
    } else if (normalizedPage.startsWith('metric') || normalizedPage.startsWith('body')) {
      included.add(AiDomain.metrics);
    } else if (normalizedPage.startsWith('tracker')) {
      if (!skipTrackerContext) included.add(AiDomain.trackers);
    }

    // 4. Broad overview queries intentionally load all permitted domains.
    final isBroad = _broadOverviewPattern.hasMatch(normalizedPrompt);
    if (isBroad) {
      included.addAll(AiDomain.values);
    }

    if (skipTrackerContext) {
      included.remove(AiDomain.trackers);
      matchedTrackers.clear();
    }

    return AiRoutePlan(
      includedDomains: included,
      matchedNoteIds: matchedNotes,
      matchedTrackerIds: matchedTrackers,
      matchedTaskIds: matchedTasks,
      isBroadOverview: isBroad,
    );
  }
}
