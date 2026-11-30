import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

/// Turns article HTML into readable plain text, keeping paragraph breaks.
String htmlToText(String html) {
  if (html.trim().isEmpty) return '';
  var s = html
      .replaceAll(RegExp(r'<(script|style|figure|figcaption|iframe|noscript)[^>]*>[\s\S]*?</\1>', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</(p|div|h[1-6]|li|blockquote)>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  s = _decodeEntities(s);
  final paras = s
      .split(RegExp(r'\n\s*\n'))
      .map((p) => p.replaceAll(RegExp(r'[ \t\r\n]+'), ' ').trim())
      .where((p) => p.isNotEmpty)
      // drop WordPress feed footers like "The post X appeared first on Y."
      .where((p) => !RegExp(r'appeared first on', caseSensitive: false).hasMatch(p))
      .toList();
  return paras.join('\n\n');
}

String _decodeEntities(String s) {
  const named = {
    '&amp;': '&', '&lt;': '<', '&gt;': '>', '&quot;': '"', '&#039;': "'", '&apos;': "'",
    '&nbsp;': ' ', '&rsquo;': '’', '&lsquo;': '‘', '&rdquo;': '”', '&ldquo;': '“',
    '&ndash;': '–', '&mdash;': '—', '&hellip;': '…',
  };
  named.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
    final code = int.tryParse(m[1]!);
    return code == null ? '' : String.fromCharCode(code);
  });
  s = s.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
    final code = int.tryParse(m[1]!, radix: 16);
    return code == null ? '' : String.fromCharCode(code);
  });
  return s;
}

/// Downloads an article page and pulls out the story text.
/// Works for most WordPress news sites (FrontPage Africa, New Dawn, Smart News…).
Future<String> fetchFullText(String url) async {
  final res = await http.get(Uri.parse(url), headers: {
    'User-Agent': 'Mozilla/5.0 (Linux; Android 14) LibPulse/0.3',
  }).timeout(const Duration(seconds: 25));
  if (res.statusCode != 200) throw Exception('The site answered ${res.statusCode}.');
  final html = utf8.decode(res.bodyBytes, allowMalformed: true);

  // 1. Look for the usual article containers.
  const markers = [
    'entry-content', 'td-post-content', 'post-content', 'article-content',
    'single-post-content', 'story-content', 'article-body', 'content-inner',
  ];
  String? block;
  for (final m in markers) {
    final i = html.indexOf(RegExp('class="[^"]*\\b$m\\b'));
    if (i >= 0) {
      block = html.substring(i, min(i + 120000, html.length));
      break;
    }
  }
  block ??= RegExp(r'<article[\s\S]*?</article>', caseSensitive: false).firstMatch(html)?.group(0);
  block ??= html;

  // 2. Keep real paragraphs only.
  final paras = RegExp(r'<p[^>]*>([\s\S]*?)</p>', caseSensitive: false)
      .allMatches(block)
      .map((m) => htmlToText(m.group(1)!))
      .where((p) => p.length > 40)
      .where((p) => !RegExp(r'(cookie|subscribe|advertis|all rights reserved|share this|related posts)', caseSensitive: false).hasMatch(p))
      .toList();
  if (paras.isEmpty) throw Exception('Could not find the story text on this page.');
  return paras.take(80).join('\n\n');
}
