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
  static const int _maxOutputTokens = 2048;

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

  static const int _maxToolRounds = 2;

  /// Send a message to Gemini and get a structured [AiResponse].
  /// Only include context sections that are actually relevant to the prompt.
  /// Any permitted domains NOT pre-loaded can be exposed via [toolDeclarations]
  /// so Gemini can fetch them on demand via [onToolCall].
  static Future<AiResponse> ask({
    required String userMessage,
    required List<Map<String, String>> history,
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

    // Build system prompt focused strictly on accuracy & provided/tool data
    final buffer = StringBuffer();
    buffer.writeln(
      'You are a personal AI assistant embedded in ShinobiLog, a life tracker app. '
      'Answer accurately, concisely, and strictly from the provided user data or tool results. '
      'Never invent, guess, or extrapolate numbers, dates, or entries that are not present. '
      'Use exact names, dates, and numbers when citing the user\'s data. '
      'Format answers cleanly with short bullets when helpful. '
      'Today\'s date: ${DateTime.now().toIso8601String().split('T').first}.',
    );
    if (pageContext != null) buffer.writeln('User is currently on: $pageContext page.');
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
        '\nYou also have read-only tools to fetch additional permitted ShinobiLog data '
        'if the question depends on a data source not shown above (including fetching a '
        'specific note\'s full text). Only call tools that are genuinely needed to answer accurately.',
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
            .timeout(const Duration(seconds: 30));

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
