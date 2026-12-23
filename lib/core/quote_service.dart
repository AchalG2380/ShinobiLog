import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../data/models/quote_model.dart';

/// Curated local quotes per catalogue (used directly on Web to avoid CORS/outage
/// errors from quotable.io, and as reliable offline fallbacks on mobile/desktop).
const Map<String, List<Map<String, String>>> _localQuotes = {
  'anime': [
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
  ],
  'inspirational': [
    {'content': 'Small daily improvements over time lead to stunning results.', 'author': 'Robin Sharma'},
    {'content': 'Discipline is choosing between what you want now and what you want most.', 'author': 'Abraham Lincoln'},
    {'content': 'You do not rise to the level of your goals. You fall to the level of your systems.', 'author': 'James Clear'},
    {'content': 'Start where you are. Use what you have. Do what you can.', 'author': 'Arthur Ashe'},
    {'content': 'Consistency beats intensity when building anything that lasts.', 'author': 'Unknown'},
    {'content': 'Action is the foundational key to all success.', 'author': 'Pablo Picasso'},
  ],
  'ceo': [
    {'content': 'Move fast and build things that matter.', 'author': 'Unknown'},
    {'content': 'The secret to winning is doing the boring fundamentals better than everyone else.', 'author': 'Unknown'},
    {'content': 'Focus is about saying no to a hundred other good ideas.', 'author': 'Steve Jobs'},
    {'content': 'Your margin is my opportunity.', 'author': 'Jeff Bezos'},
    {'content': 'Obsess over the problem, not the solution.', 'author': 'Unknown'},
  ],
  'wisdom': [
    {'content': 'We suffer more often in imagination than in reality.', 'author': 'Seneca'},
    {'content': 'The impediment to action advances action. What stands in the way becomes the way.', 'author': 'Marcus Aurelius'},
    {'content': 'Knowing yourself is the beginning of all wisdom.', 'author': 'Aristotle'},
    {'content': 'He who has a why to live can bear almost any how.', 'author': 'Friedrich Nietzsche'},
    {'content': 'Patience is bitter, but its fruit is sweet.', 'author': 'Jean-Jacques Rousseau'},
  ],
  'success': [
    {'content': 'Success is the sum of small efforts, repeated day in and day out.', 'author': 'Robert Collier'},
    {'content': 'Don\'t watch the clock; do what it does. Keep going.', 'author': 'Sam Levenson'},
    {'content': 'Opportunities don\'t happen. You create them.', 'author': 'Chris Grosser'},
    {'content': 'Hard work beats talent when talent doesn\'t work hard.', 'author': 'Tim Notke'},
    {'content': 'The future depends on what you do today.', 'author': 'Mahatma Gandhi'},
  ],
};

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

  /// Fetch a random quote based on catalogue setting.
  /// On Web (or for 'anime'), uses the curated local bank to avoid CORS/outage
  /// failures from quotable.io.
  static Future<QuoteModel> fetchRandomQuote(String catalogue) async {
    if (catalogue == 'anime' || kIsWeb) {
      final quote = _pickLocalQuote(catalogue);
      await _cacheQuote(catalogue, quote);
      return quote;
    }

    final tag = _catalogueTags[catalogue] ?? 'inspirational';
    try {
      final response = await http.get(
        Uri.parse('https://api.quotable.io/random?tags=$tag'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 6));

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

    return _getCachedFallback(catalogue);
  }

  static QuoteModel _pickLocalQuote(String catalogue) {
    final list = _localQuotes[catalogue] ?? _localQuotes['inspirational']!;
    final index = Random().nextInt(list.length);
    final q = list[index];
    return QuoteModel(
      id: '${catalogue}_$index',
      content: q['content']!,
      author: q['author']!,
      catalogue: catalogue,
    );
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
    return _pickLocalQuote(catalogue);
  }
}
