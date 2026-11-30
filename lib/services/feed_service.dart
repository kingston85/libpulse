import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:xml/xml.dart';

import '../config.dart';
import '../models/story.dart';
import 'article_service.dart';
import 'facebook_service.dart';

class FeedResult {
  final List<Story> stories;
  final Map<String, String> sourceErrors; // source name -> error
  FeedResult(this.stories, this.sourceErrors);
}

/// Fetches stories from every source, tags them and ranks them by "trending".
class FeedService {
  final FacebookService facebook;
  FeedService(this.facebook);

  Future<FeedResult> fetchAll(List<FeedSource> sources) async {
    final errors = <String, String>{};
    final results = await Future.wait(sources.map((s) async {
      try {
        return s.kind == 'facebook' ? await facebook.fetchPagePosts(s) : await _fetchRss(s);
      } catch (e) {
        errors[s.name] = e.toString();
        return <Story>[];
      }
    }));
    final all = results.expand((x) => x).toList();
    _dedupe(all);
    rank(all);
    return FeedResult(all, errors);
  }

  // ---- RSS ----

  Future<List<Story>> _fetchRss(FeedSource src) async {
    final res = await http.get(Uri.parse(src.address)).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    final doc = XmlDocument.parse(utf8.decode(res.bodyBytes, allowMalformed: true));
    final items = doc.findAllElements('item').toList();
    final entries = items.isEmpty ? doc.findAllElements('entry').toList() : items; // Atom fallback
    return entries.take(25).map((e) {
      String t(String name) => e.getElement(name)?.innerText.trim() ?? '';
      final link = t('link').isNotEmpty ? t('link') : (e.getElement('link')?.getAttribute('href') ?? '');
      final rawDate = t('pubDate').isNotEmpty ? t('pubDate') : (t('published').isNotEmpty ? t('published') : t('updated'));
      final image = e.getElement('enclosure')?.getAttribute('url') ??
          e.childElements.where((c) => c.name.qualified == 'media:content').firstOrNull?.getAttribute('url') ??
          e.childElements.where((c) => c.name.qualified == 'media:thumbnail').firstOrNull?.getAttribute('url');
      final desc = _stripHtml(t('description').isNotEmpty ? t('description') : t('summary'));
      // WordPress feeds usually carry the whole article in <content:encoded>
      final encoded = e.childElements.where((c) => c.name.qualified == 'content:encoded').firstOrNull?.innerText ?? '';
      final full = htmlToText(encoded);
      return Story(
        id: 'rss_${link.hashCode}',
        title: _stripHtml(t('title')),
        summary: desc.length > 400 ? '${desc.substring(0, 397)}…' : desc,
        link: link,
        sourceName: src.name,
        sourceKind: 'rss',
        published: _parseDate(rawDate),
        imageUrl: image,
        content: full.length > desc.length + 80 ? full : '',
      );
    }).where((s) => s.title.isNotEmpty).toList();
  }

  // ---- ranking ----

  static const _stop = {
    'about', 'after', 'again', 'their', 'there', 'these', 'those', 'which', 'while', 'would',
    'could', 'should', 'liberia', 'liberian', 'liberians', 'monrovia', 'says', 'said', 'from',
    'with', 'that', 'this', 'have', 'over', 'into', 'under', 'news', 'today', 'will', 'been',
  };

  Set<String> _keywords(String text) => text
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .split(RegExp(r'\s+'))
      .where((w) => w.length > 4 && !_stop.contains(w))
      .toSet();

  /// Trending score = (engagement + cross-source mentions bonus + base)
  /// divided by an age penalty, so fresh stories that many sources cover rise.
  void rank(List<Story> stories) {
    final now = DateTime.now();
    final kws = stories.map((s) => _keywords('${s.title} ${s.summary}')).toList();
    for (var i = 0; i < stories.length; i++) {
      final s = stories[i];
      var mentions = 0;
      for (var j = 0; j < stories.length; j++) {
        if (i == j || stories[j].sourceName == s.sourceName) continue;
        if (kws[i].intersection(kws[j]).length >= 2) mentions++;
      }
      final hours = max(0, now.difference(s.published).inMinutes) / 60.0;
      final weighted = s.reactions + 2 * s.comments + 3 * s.shares;
      s.crossMentions = mentions;
      s.score = (weighted + 150 * mentions + 20) / pow(hours + 2, 1.4);
      s.topic = _topicOf('${s.title} ${s.summary}');
      s.counties = liberiaCounties.where((c) => '${s.title} ${s.summary}'.toLowerCase().contains(c.toLowerCase())).toList();
    }
    stories.sort((a, b) => b.score.compareTo(a.score));
  }

  String _topicOf(String text) {
    final t = text.toLowerCase();
    var best = 'General';
    var bestHits = 0;
    topicKeywords.forEach((topic, words) {
      final hits = words.where(t.contains).length;
      if (hits > bestHits) {
        best = topic;
        bestHits = hits;
      }
    });
    return best;
  }

  void _dedupe(List<Story> all) {
    final seen = <String>{};
    all.retainWhere((s) => seen.add(s.link.isNotEmpty ? s.link : s.title.toLowerCase()));
  }

  String _stripHtml(String s) => s
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&#8217;', '’')
      .replaceAll('&#8220;', '“')
      .replaceAll('&#8221;', '”')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'&#\d+;'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  DateTime _parseDate(String raw) {
    if (raw.isEmpty) return DateTime.now();
    final iso = DateTime.tryParse(raw);
    if (iso != null) return iso.toLocal();
    try {
      // RFC 822, e.g. "Mon, 30 Nov 2026 09:15:00 +0000"
      final cleaned = raw.replaceAll(RegExp(r'\s+(GMT|UTC|[+-]\d{4})$'), '');
      return DateFormat('EEE, dd MMM yyyy HH:mm:ss', 'en_US').parseUtc(cleaned).toLocal();
    } catch (_) {
      return DateTime.now();
    }
  }
}
