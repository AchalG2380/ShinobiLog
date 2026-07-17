import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Calls the Google Gemini API.
/// API key can be provided via: flutter run --dart-define=GEMINI_KEY=AIzaSy...
class AiService {
  // Primary: GEMINI_KEY, Fallback: ANTHROPIC_KEY
  static const String _apiKey = String.fromEnvironment(
    'GEMINI_KEY',
    defaultValue: String.fromEnvironment('ANTHROPIC_KEY'),
  );

  static const String _model = 'gemini-3.5-flash';

  static String get _baseUrl =>
      'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent?key=$_apiKey';

  static bool get isConfigured => _apiKey.isNotEmpty;

  /// Send a message to Gemini and get a text response.
  /// [history] is a list of prior turns: [{role: 'user'|'assistant', content: String}]
  static Future<String> ask({
    required String userMessage,
    required List<Map<String, String>> history,
    String? pageContext,
    String? habitsContext,
    String? journalContext,
    String? notesContext,
  }) async {
    if (!isConfigured) {
      return '⚠️ AI is not configured. Run the app with:\nflutter run --dart-define=GEMINI_KEY=your_key_here';
    }

    // Build system prompt
    final buffer = StringBuffer();
    buffer.writeln(
      'You are a personal AI assistant embedded in ShinobiLog, a life tracker app. '
      'You help the user with their daily habits, notes, journal, tasks, and general questions. '
      'Keep responses concise, friendly, and actionable. '
      'Today\'s date: ${DateTime.now().toIso8601String().split('T').first}.',
    );
    if (pageContext != null)
      buffer.writeln('User is currently on: $pageContext page.');
    if (habitsContext != null)
      buffer.writeln('\nUser habits summary:\n$habitsContext');
    if (journalContext != null)
      buffer.writeln('\nRecent journal:\n$journalContext');
    if (notesContext != null) buffer.writeln('\nRecent notes:\n$notesContext');

    // Map history to Gemini's contents format (role must be 'user' or 'model')
    final contents = <Map<String, dynamic>>[];
    for (final turn in history) {
      final role = turn['role'] == 'assistant' ? 'model' : 'user';
      contents.add({
        'role': role,
        'parts': [
          {'text': turn['content']},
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

    try {
      final response = await http
          .post(
            Uri.parse(_baseUrl),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({
              'contents': contents,
              'systemInstruction': {
                'parts': [
                  {'text': buffer.toString()},
                ],
              },
              'generationConfig': {'maxOutputTokens': 1024},
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final candidates = data['candidates'] as List?;
        if (candidates != null && candidates.isNotEmpty) {
          final content = candidates.first['content'] as Map<String, dynamic>?;
          final parts = content?['parts'] as List?;
          if (parts != null && parts.isNotEmpty) {
            return parts.first['text'] as String;
          }
        }
        return '⚠️ Received empty response from Gemini.';
      } else {
        final err = jsonDecode(response.body);
        debugPrint('Gemini API error: ${response.statusCode} — $err');
        return '❌ Error ${response.statusCode}: ${err['error']?['message'] ?? 'Unknown error'}';
      }
    } catch (e) {
      debugPrint('AiService error: $e');
      return '❌ Could not reach Gemini. Check your internet connection and try again.';
    }
  }
}
