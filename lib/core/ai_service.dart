import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AiResponse {
  final String text;
  final bool isError;
  final List<String> usedSources;

  const AiResponse({
    required this.text,
    this.isError = false,
    this.usedSources = const [],
  });
}

typedef AiToolHandler = Future<Map<String, dynamic>> Function(
  String toolName,
  Map<String, dynamic> args,
);

/// Calls the Google Gemini API directly or through an optional server proxy.
/// Priority:
///   1. `--dart-define=AI_PROXY_URL=https://...` (recommended for production)
///   2. `--dart-define=GEMINI_KEY=AIzaSy...` (build-time key)
///   3. In-app BYO key saved on device in SharedPreferences (personal devices only)
class AiService {
  static const String _buildApiKey = String.fromEnvironment('GEMINI_KEY');
  static const String _proxyUrl = String.fromEnvironment('AI_PROXY_URL');
  static const String _savedKeyPref = 'user_gemini_api_key';

  static String _savedApiKey = '';

  static const String _model = 'gemini-3.5-flash';
  static const int _maxOutputTokens = 4096;
  static const Duration _requestTimeout = Duration(seconds: 60);

  static String get _effectiveApiKey =>
      _buildApiKey.isNotEmpty ? _buildApiKey : _savedApiKey;

  static bool get hasProxy => _proxyUrl.isNotEmpty;
  static bool get hasBuildKey => _buildApiKey.isNotEmpty;
  static bool get hasSavedKey => _savedApiKey.isNotEmpty;
  static bool get isConfigured => hasProxy || _effectiveApiKey.isNotEmpty;

  static String get _baseUrl => hasProxy
      ? _proxyUrl
      : 'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent';

  /// Load any user-supplied API key stored locally on this device.
  static Future<void> loadSavedKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _savedApiKey = (prefs.getString(_savedKeyPref) ?? '').trim();
    } catch (e) {
      debugPrint('AiService loadSavedKey error: $e');
    }
  }

  /// Save a user-supplied Gemini API key on this device (plain local prefs).
  static Future<void> saveApiKey(String key) async {
    final trimmed = key.trim();
    _savedApiKey = trimmed;
    final prefs = await SharedPreferences.getInstance();
    if (trimmed.isEmpty) {
      await prefs.remove(_savedKeyPref);
    } else {
      await prefs.setString(_savedKeyPref, trimmed);
    }
  }

  static Future<void> clearApiKey() => saveApiKey('');

  static const int _maxToolRounds = 5;

  /// Send a message to Gemini and get a structured [AiResponse].
  /// Only include context sections that are actually relevant to the prompt.
  /// Any permitted domains NOT pre-loaded can be exposed via [toolDeclarations]
  /// so Gemini can fetch them on demand via [onToolCall].
  static Future<AiResponse> ask({
    required String userMessage,
    required List<Map<String, String>> history,
    bool actionsEnabled = false,
    bool talkMode = false,
    String? pageContext,
    String? activeEntryContext,
    String? habitsContext,
    String? journalContext,
    String? moneyContext,
    String? notesContext,
    String? trackerContext,
    String? metricsContext,
    String? remindersContext,
    String? missingPermissionsNote,
    List<String> initialUsedSources = const [],
    List<Map<String, dynamic>>? toolDeclarations,
    AiToolHandler? onToolCall,
  }) async {
    if (!isConfigured) {
      return const AiResponse(
        text:
            'AI is not configured yet. Add your Gemini API key in Settings, or deploy AI_PROXY_URL.',
        isError: true,
      );
    }

    // Build system prompt focused on accuracy, clarity, and smart action handoff
    final buffer = StringBuffer();
    buffer.writeln(
      'You are the personal AI assistant inside ShinobiLog, a life-tracking app. '
      'Today\'s date is ${DateTime.now().toIso8601String().split('T').first}.',
    );
    buffer.writeln('\nCore rules:');
    buffer.writeln('- Accuracy first: base personal-data answers strictly on the context or tool results. Never invent, guess, or extrapolate missing numbers, dates, streaks, or entries.');
    buffer.writeln('- Cite exact names, dates, and numbers (use ₹ for money amounts).');
    buffer.writeln('- Clarity: be concise and scannable. Skip filler intros. Use short bullets for facts and **numbered lists** for suggestions/plans so the user can easily reference items like "1 and 3".');
    buffer.writeln('- When comparing periods or analyzing trends, highlight the biggest win, the biggest gap, and concrete next steps.');
    buffer.writeln('- Missing data: if the user asks about a section whose data isn\'t provided or access is disabled, say so plainly and point them to the matching chip above or Settings.');
    buffer.writeln('- Honest limits: delete actions are not supported by AI — if asked to delete something, tell the user to delete it manually in the app.');
    if (actionsEnabled) {
      buffer.writeln('\nAction rules (AI Actions ON):');
      buffer.writeln('- Proactive offer: NEVER call write tools when the user only asks for advice, analysis, or ideas. After giving actionable suggestions that map to ShinobiLog (habit, task, reminder, note, journal entry, money log, metric, or revision topic), number them clearly and end with one short line asking if they want any added (e.g., "Want me to add any of these to ShinobiLog? Just say which numbers.").');
      buffer.writeln('- Executing actions: only call write tools when the user explicitly asks to add, log, save, update, or complete something (or confirms your suggestion).');
      buffer.writeln('- Dates: resolve relative dates like "tomorrow" or "next Monday" using today\'s date in YYYY-MM-DD (or YYYY-MM-DDTHH:MM for reminders).');
      buffer.writeln('- Disambiguation: if a tool returns multiple matching candidates, ask which one the user meant instead of guessing.');
      buffer.writeln('- Confirmation honesty: if a tool returns status="awaiting_user_confirmation", briefly summarize what you prepared and ask the user to tap Apply below. Never claim an action is saved unless the tool returned status="completed".');
    }
    if (pageContext != null) buffer.writeln('User is currently on: $pageContext page.');
    if (talkMode) {
      buffer.writeln('\nLive voice conversation mode (Talk Mode ON):');
      buffer.writeln('- Speak naturally like a helpful friend talking face-to-face — keep replies short (1-3 conversational sentences unless asked for detail).');
      buffer.writeln('- Avoid markdown tables, raw URLs, or heavy symbols since your reply is read aloud immediately.');
      buffer.writeln('- Actions run automatically without confirmation buttons in Talk Mode; briefly say what you added/updated in plain speech.');
      buffer.writeln('- If the user simply acknowledges ("ok", "thanks", "got it", "cool"), ask briefly whether they want to know or do anything else, or end the talk.');
    }
    if (activeEntryContext != null) {
      buffer.writeln('\nCurrently open item on screen:\n$activeEntryContext');
    }
    if (habitsContext != null) buffer.writeln('\nHabits & Tasks:\n$habitsContext');
    if (journalContext != null) buffer.writeln('\nJournal Entries:\n$journalContext');
    if (moneyContext != null) buffer.writeln('\nMoney & Spending:\n$moneyContext');
    if (notesContext != null) buffer.writeln('\nNotes:\n$notesContext');
    if (trackerContext != null) buffer.writeln('\nCustom Trackers:\n$trackerContext');
    if (metricsContext != null) buffer.writeln('\nBody Metrics:\n$metricsContext');
    if (remindersContext != null) buffer.writeln('\nUpcoming Reminders:\n$remindersContext');
    if (missingPermissionsNote != null) {
      buffer.writeln('\nPermission Notice:\n$missingPermissionsNote');
    }
    if (toolDeclarations != null && toolDeclarations.isNotEmpty) {
      buffer.writeln(
        '\nYou have tools to fetch permitted ShinobiLog data not shown above '
        '(including reading a specific note\'s full text) and, if AI Actions is ON, '
        'to create/update/complete items. Only call tools genuinely needed.',
      );
    }

    // Map history to Gemini's contents format (role must be 'user' or 'model')
    final contents = <Map<String, dynamic>>[];
    for (final turn in history) {
      final role = turn['role'] == 'assistant' ? 'model' : 'user';
      final text = turn['content'] ?? '';
      if (text.isEmpty) continue;
      contents.add({
        'role': role,
        'parts': [
          {'text': text},
        ],
      });
    }

    // Add the current user message
    contents.add({
      'role': 'user',
      'parts': [
        {'text': userMessage},
      ],
    });

    final usedSources = <String>[...initialUsedSources];

    try {
      final headers = <String, String>{
        'content-type': 'application/json',
        if (!hasProxy) 'x-goog-api-key': _effectiveApiKey,
      };
      if (hasProxy) {
        final token = await FirebaseAuth.instance.currentUser?.getIdToken();
        if (token != null && token.isNotEmpty) {
          headers['authorization'] = 'Bearer $token';
        }
      }

      for (var round = 0; round <= _maxToolRounds; round++) {
        final bodyMap = <String, dynamic>{
          'contents': contents,
          'systemInstruction': {
            'parts': [
              {'text': buffer.toString()},
            ],
          },
          'generationConfig': {'maxOutputTokens': _maxOutputTokens},
        };
        if (toolDeclarations != null &&
            toolDeclarations.isNotEmpty &&
            onToolCall != null &&
            round < _maxToolRounds) {
          bodyMap['tools'] = [
            {'functionDeclarations': toolDeclarations},
          ];
        }

        final response = await http
            .post(
              Uri.parse(_baseUrl),
              headers: headers,
              body: jsonEncode(bodyMap),
            )
            .timeout(_requestTimeout);

        if (response.statusCode != 200) {
          String message = 'Unknown error';
          try {
            final err = jsonDecode(response.body);
            if (err is Map<String, dynamic>) {
              message = err['error']?['message']?.toString() ?? message;
            }
          } catch (_) {
            if (response.body.isNotEmpty) {
              message = response.body.length > 200
                  ? '${response.body.substring(0, 200)}...'
                  : response.body;
            }
          }
          debugPrint('Gemini API error: ${response.statusCode} — $message');
          return AiResponse(
            text: 'Error ${response.statusCode}: $message',
            isError: true,
            usedSources: usedSources,
          );
        }

        final data = jsonDecode(response.body);
        if (data is! Map<String, dynamic>) {
          return AiResponse(
            text: 'Received an unexpected response format from Gemini.',
            isError: true,
            usedSources: usedSources,
          );
        }

        final candidates = data['candidates'] as List?;
        if (candidates == null || candidates.isEmpty) {
          final blockReason = data['promptFeedback']?['blockReason']?.toString();
          if (blockReason != null && blockReason.isNotEmpty) {
            return AiResponse(
              text: 'Response blocked by safety filter ($blockReason). Try rephrasing your question.',
              isError: true,
              usedSources: usedSources,
            );
          }
          return AiResponse(
            text: 'Received an empty response from Gemini.',
            isError: true,
            usedSources: usedSources,
          );
        }

        final first = candidates.first as Map<String, dynamic>;
        final finishReason = first['finishReason']?.toString();
        final content = first['content'] as Map<String, dynamic>?;
        final parts = content?['parts'] as List? ?? [];

        // Check if Gemini requested any tool/function calls
        final functionCalls = <Map<String, dynamic>>[];
        for (final part in parts) {
          if (part is Map && part['functionCall'] is Map) {
            functionCalls.add(Map<String, dynamic>.from(part['functionCall'] as Map));
          }
        }

        if (functionCalls.isNotEmpty && onToolCall != null && round < _maxToolRounds) {
          // Preserve the full model content verbatim (including thoughtSignature if present).
          contents.add({
            'role': 'model',
            'parts': parts,
          });

          final responseParts = <Map<String, dynamic>>[];
          for (final fc in functionCalls) {
            final name = fc['name']?.toString() ?? '';
            final rawArgs = fc['args'];
            final args = rawArgs is Map
                ? Map<String, dynamic>.from(rawArgs)
                : <String, dynamic>{};
            final result = await onToolCall(name, args);
            final sourceLabel = result.remove('_sourceLabel')?.toString();
            if (sourceLabel != null &&
                sourceLabel.isNotEmpty &&
                !usedSources.contains(sourceLabel)) {
              usedSources.add(sourceLabel);
            }
            responseParts.add({
              'functionResponse': {
                'name': name,
                'response': {'result': result},
              },
            });
          }

          contents.add({
            'role': 'user',
            'parts': responseParts,
          });
          continue;
        }

        // Otherwise extract final text reply
        final textBuffer = StringBuffer();
        for (final part in parts) {
          if (part is Map && part['text'] is String) {
            if (part['thought'] == true) continue;
            textBuffer.write(part['text'] as String);
          }
        }

        var text = textBuffer.toString().trim();
        if (text.isEmpty) {
          if (finishReason == 'SAFETY' ||
              finishReason == 'RECITATION' ||
              finishReason == 'BLOCKLIST') {
            return AiResponse(
              text: 'Response was filtered ($finishReason). Try rephrasing your question.',
              isError: true,
              usedSources: usedSources,
            );
          }
          if (finishReason == 'MAX_TOKENS') {
            return AiResponse(
              text: 'Response hit the token limit before producing text. Try asking a narrower question.',
              isError: true,
              usedSources: usedSources,
            );
          }
          return AiResponse(
            text: 'Received an empty response from Gemini.',
            isError: true,
            usedSources: usedSources,
          );
        }

        if (finishReason == 'MAX_TOKENS') {
          text = '$text\n\n*(Reply was truncated — ask me to continue if needed.)*';
        }
        return AiResponse(text: text, usedSources: usedSources);
      }

      return AiResponse(
        text: 'Could not finalize the response after fetching data. Please try a simpler question.',
        isError: true,
        usedSources: usedSources,
      );
    } catch (e) {
      debugPrint('AiService error: $e');
      return AiResponse(
        text: 'Could not reach Gemini. Check your internet connection and try again.',
        isError: true,
        usedSources: usedSources,
      );
    }
  }
}
