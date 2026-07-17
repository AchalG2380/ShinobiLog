import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';
import '../data/models/news_item.dart';

class NewsService {
  /// Fetch headlines from Google News RSS for a given topic/keyword
  static Future<List<NewsItem>> fetchHeadlines(String topic) async {
    final encodedTopic = Uri.encodeComponent(topic);
    final url =
        'https://news.google.com/rss/search?q=$encodedTopic&hl=en-IN&gl=IN&ceid=IN:en';
    try {
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return [];

      final document = XmlDocument.parse(response.body);
      final items = document.findAllElements('item');

      return items.take(10).map((item) {
        final title = _stripHtml(item.findElements('title').firstOrNull?.innerText ?? '');
        final link = item.findElements('link').firstOrNull?.innerText ??
            item.findElements('link').firstOrNull?.getAttribute('href') ??
            '';
        final pubDate = item.findElements('pubDate').firstOrNull?.innerText ?? '';
        final sourceEl = item.findElements('source').firstOrNull;
        final source = sourceEl?.innerText ?? _extractSource(link);

        return NewsItem(
          title: title,
          link: link,
          source: source,
          pubDate: pubDate,
        );
      }).where((n) => n.title.isNotEmpty).toList();
    } catch (e) {
      debugPrint('NewsService fetch error: $e');
      return [];
    }
  }

  static String _stripHtml(String input) =>
      input.replaceAll(RegExp(r'<[^>]*>'), '').trim();

  static String _extractSource(String link) {
    try {
      return Uri.parse(link).host.replaceFirst('www.', '');
    } catch (_) {
      return '';
    }
  }
}
