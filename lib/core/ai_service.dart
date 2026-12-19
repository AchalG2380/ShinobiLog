import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Calls the Google Gemini API directly or through an optional server proxy.
/// Priority:
///   1. `--dart-define=AI_PROXY_URL=https://...` (recommended for production)
///   2. `--dart-define=GEMINI_KEY=AIzaSy...` (build-time key)
///   3. In-app key saved on device in SharedPreferences
class AiService {
  static const String _buildApiKey = String.fromEnvironment('GEMINI_KEY');
  static const String _proxyUrl = String.fromEnvironment('AI_PROXY_URL');
  static const String _savedKeyPref = 'user_gemini_api_key';

  static String _savedApiKey = '';

  static const String _model = 'gemini-3.5-flash';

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

  /// Save a user-supplied Gemini API key on this device.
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

  /// Send a message to Gemini and get a text response.
  /// [history] is a list of prior turns: [{role: 'user'|'assistant', content: String}]
  static Future<String> ask({
    required String userMessage,
    required List<Map<String, String>> history,
    String? pageContext,
    String? habitsContext,
    String? journalContext,
    String? notesContext,
    String? trackerContext,
  }) async {
    if (!isConfigured) {
      return '⚠️ AI is not configured yet. Add your Gemini API key in Settings (or below), or rebuild with --dart-define=GEMINI_KEY=your_key.';
    }

    // Build system prompt
    final buffer = StringBuffer();
    buffer.writeln(
      'You are a personal AI assistant embedded in ShinobiLog, a life tracker app. '
      'You help the user with their daily habits, notes, journal, tasks, custom tracker databases, and general questions. '
      'Keep responses concise, friendly, and actionable. '
      'Today\'s date: ${DateTime.now().toIso8601String().split('T').first}.',
    );
    if (pageContext != null) buffer.writeln('User is currently on: $pageContext page.');
    if (habitsContext != null) buffer.writeln('\nUser habits summary:\n$habitsContext');
    if (journalContext != null) buffer.writeln('\nRecent journal:\n$journalContext');
    if (notesContext != null) buffer.writeln('\nRecent notes:\n$notesContext');
    if (trackerContext != null) buffer.writeln('\nUser custom trackers data:\n$trackerContext');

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
      final response = await http
          .post(
            Uri.parse(_baseUrl),
            headers: headers,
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
            final text = parts.first['text'];
            if (text is String && text.isNotEmpty) {
              return text;
            }
          }
        }
        return '⚠️ Received empty response from Gemini.';
      } else {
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
        return '❌ Error ${response.statusCode}: $message';
      }
    } catch (e) {
      debugPrint('AiService error: $e');
      return '❌ Could not reach Gemini. Check your internet connection and try again.';
    }
  }
}
