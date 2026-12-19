import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../data/models/quote_model.dart';

/// Anime/movie quotes hardcoded list (no public API for these).
const List<Map<String, String>> _animeQuotes = [
  {'content': 'Hard work is worthless for those that don\'t believe in themselves.', 'author': 'Naruto Uzumaki'},
  {'content': 'It\'s not the face that makes someone a monster, it\'s the choices they make with their lives.', 'author': 'Naruto Uzumaki'},
  {'content': 'If you don\'t take risks, you can\'t create a future.', 'author': 'Monkey D. Luffy'},
  {'content': 'Power comes in response to a need, not a desire.', 'author': 'Goku (Dragon Ball Z)'},
  {'content': 'Whatever you lose, you\'ll find it again. But what you throw away you\'ll never get back.', 'author': 'Himura Kenshin'},
  {'content': 'The world isn\'t perfect. But it\'s there for us, doing the best it can.', 'author': 'Roy Mustang'},
  {'content': 'A lesson without pain is meaningless. That\'s because you cannot gain something without sacrificing something else.', 'author': 'Edward Elric'},
  {'content': 'Fear is not evil. It tells you what your weakness is.', 'author': 'Gildarts Clive (Fairy Tail)'},
  {'content': 'One who turns his hand against his comrades is sure to die a terrible death.', 'author': 'Zabuza Momochi'},
  {'content': 'The moment you think of giving up, think of the reason why you held on so long.', 'author': 'Natsu Dragneel'},
];

class QuoteService {
  static String _cachedKeyFor(String catalogue) => 'cached_quote_$catalogue';
  static String _cachedAuthorKeyFor(String catalogue) =>
      'cached_quote_author_$catalogue';

  /// Tag mapping from catalogue name to quotable.io tag
  static const Map<String, String> _catalogueTags = {
    'inspirational': 'inspirational',
    'ceo': 'leadership',
    'wisdom': 'wisdom',
    'success': 'success',
  };

  /// Fetch a random quote based on catalogue setting
  static Future<QuoteModel> fetchRandomQuote(String catalogue) async {
    if (catalogue == 'anime') {
      final index = Random().nextInt(_animeQuotes.length);
      final q = _animeQuotes[index];
      final quote = QuoteModel(
        id: 'anime_$index',
        content: q['content']!,
        author: q['author']!,
        catalogue: 'anime',
      );
      await _cacheQuote(catalogue, quote);
      return quote;
    }

    final tag = _catalogueTags[catalogue] ?? 'inspirational';
    try {
      final response = await http.get(
        Uri.parse('https://api.quotable.io/random?tags=$tag'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is! Map<String, dynamic>) {
          return await _getCachedFallback(catalogue);
        }
        final content = (data['content'] as String?)?.trim() ?? '';
        if (content.isEmpty) {
          return await _getCachedFallback(catalogue);
        }
        final quote = QuoteModel(
          id: data['_id']?.toString() ??
              'quotable_${content.hashCode.abs()}',
          content: content,
          author: (data['author'] as String?)?.trim().isNotEmpty == true
              ? (data['author'] as String).trim()
              : 'Unknown',
          catalogue: catalogue,
        );
        await _cacheQuote(catalogue, quote);
        return quote;
      }
    } catch (e) {
      debugPrint('QuoteService fetch error: $e');
    }

    // Fallback: return catalogue-specific cached quote
    return _getCachedFallback(catalogue);
  }

  static Future<void> _cacheQuote(String catalogue, QuoteModel quote) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cachedKeyFor(catalogue), quote.content);
      await prefs.setString(_cachedAuthorKeyFor(catalogue), quote.author);
    } catch (e) {
      debugPrint('QuoteService cache error: $e');
    }
  }

  static Future<QuoteModel> _getCachedFallback(String catalogue) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final content = prefs.getString(_cachedKeyFor(catalogue));
      final author = prefs.getString(_cachedAuthorKeyFor(catalogue));
      if (content != null && content.isNotEmpty) {
        return QuoteModel(
          id: 'cached_$catalogue',
          content: content,
          author: author ?? 'Unknown',
          catalogue: catalogue,
        );
      }
    } catch (_) {}
    return QuoteModel(
      id: 'default_$catalogue',
      content: 'The only way to do great work is to love what you do.',
      author: 'Steve Jobs',
      catalogue: catalogue,
    );
  }
}
