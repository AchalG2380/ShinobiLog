import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';
import '../data/models/news_item.dart';

class NewsService {
  /// Optional server/Cloud Function proxy URL for CORS-free RSS fetching.
  /// Pass via: --dart-define=NEWS_PROXY_URL=https://your-region-project.cloudfunctions.net/news
  static const String _proxyUrl = String.fromEnvironment('NEWS_PROXY_URL');

  /// Fetch headlines from Google News RSS for a given topic/keyword.
  /// On Web, uses [NEWS_PROXY_URL] if provided, otherwise falls back to rss2json
  /// to bypass browser CORS restrictions.
  static Future<List<NewsItem>> fetchHeadlines(
    String topic, {
    String language = 'en-IN',
    String country = 'IN',
    String ceid = 'IN:en',
  }) async {
    final encodedTopic = Uri.encodeComponent(topic);
    final googleRssUrl =
        'https://news.google.com/rss/search?q=$encodedTopic&hl=$language&gl=$country&ceid=$ceid';

    try {
      if (_proxyUrl.isNotEmpty) {
        final sep = _proxyUrl.contains('?') ? '&' : '?';
        final proxyReq =
            '$_proxyUrl${sep}q=$encodedTopic&hl=$language&gl=$country&ceid=$ceid';
        final res = await http
            .get(Uri.parse(proxyReq))
            .timeout(const Duration(seconds: 10));
        if (res.statusCode == 200) {
          final contentType = res.headers['content-type'] ?? '';
          if (contentType.contains('json')) {
            return _parseRss2Json(res.body);
          }
          return _parseRssXml(res.body);
        }
        return [];
      }

      if (kIsWeb) {
        final corsUrl =
            'https://api.rss2json.com/v1/api.json?rss_url=${Uri.encodeComponent(googleRssUrl)}';
        final response = await http
            .get(Uri.parse(corsUrl))
            .timeout(const Duration(seconds: 12));
        if (response.statusCode != 200) return [];
        return _parseRss2Json(response.body);
      }

      final response = await http
          .get(Uri.parse(googleRssUrl))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return [];
      return _parseRssXml(response.body);
    } catch (e) {
      debugPrint('NewsService fetch error: $e');
      return [];
    }
  }

  static List<NewsItem> _parseRssXml(String body) {
    final document = XmlDocument.parse(body);
    final items = document.findAllElements('item');

    return items.take(10).map((item) {
      final title = _cleanText(
        item.findElements('title').firstOrNull?.innerText ?? '',
      );
      final link = item.findElements('link').firstOrNull?.innerText ??
          item.findElements('link').firstOrNull?.getAttribute('href') ??
          '';
      final pubDate = item.findElements('pubDate').firstOrNull?.innerText ?? '';
      final sourceEl = item.findElements('source').firstOrNull;
      final source = _cleanText(sourceEl?.innerText ?? _extractSource(link));

      return NewsItem(
        title: title,
        link: link,
        source: source,
        pubDate: pubDate,
      );
    }).where((n) => n.title.isNotEmpty).toList();
  }

  static List<NewsItem> _parseRss2Json(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) return [];
    final items = decoded['items'];
    if (items is! List) return [];

    return items.take(10).whereType<Map<String, dynamic>>().map((item) {
      final title = _cleanText(item['title']?.toString() ?? '');
      final link = item['link']?.toString() ?? '';
      final pubDate = item['pubDate']?.toString() ?? '';
      final author = item['author']?.toString() ?? '';
      final source = author.isNotEmpty ? _cleanText(author) : _extractSource(link);

      return NewsItem(
        title: title,
        link: link,
        source: source,
        pubDate: pubDate,
      );
    }).where((n) => n.title.isNotEmpty).toList();
  }

  static String _cleanText(String input) {
    var out = input.replaceAll(RegExp(r'<[^>]*>'), '');
    out = out
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&nbsp;', ' ');
    out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1)!);
      return code != null ? String.fromCharCode(code) : m.group(0)!;
    });
    out = out.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(1)!, radix: 16);
      return code != null ? String.fromCharCode(code) : m.group(0)!;
    });
    return out.trim();
  }

  static String _extractSource(String link) {
    try {
      return Uri.parse(link).host.replaceFirst('www.', '');
    } catch (_) {
      return '';
    }
  }
}
