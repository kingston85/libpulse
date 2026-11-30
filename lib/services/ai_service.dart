import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';

import '../models/story.dart';

/// A structured, balanced analysis of one news story.
class StoryAnalysis {
  final List<String> summary;
  final List<String> keyPeople;
  final String whyItMatters;
  final List<String> viewpoints;
  final List<String> openQuestions;
  final String facebookPost;

  const StoryAnalysis({
    required this.summary,
    required this.keyPeople,
    required this.whyItMatters,
    required this.viewpoints,
    required this.openQuestions,
    required this.facebookPost,
  });

  static List<String> _list(dynamic v) => (v is List) ? v.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList() : const [];

  factory StoryAnalysis.fromJson(Map<String, dynamic> j) => StoryAnalysis(
        summary: _list(j['summary']),
        keyPeople: _list(j['key_people']),
        whyItMatters: (j['why_it_matters'] ?? '').toString(),
        viewpoints: _list(j['viewpoints']),
        openQuestions: _list(j['open_questions']),
        facebookPost: (j['facebook_post'] ?? '').toString(),
      );

  /// Plain text for sharing.
  String toShareText(Story s) {
    final b = StringBuffer()
      ..writeln(s.title)
      ..writeln()
      ..writeln('SUMMARY');
    for (final x in summary) {
      b.writeln('• $x');
    }
    if (whyItMatters.isNotEmpty) {
      b
        ..writeln()
        ..writeln('WHY IT MATTERS')
        ..writeln(whyItMatters);
    }
    if (viewpoints.isNotEmpty) {
      b
        ..writeln()
        ..writeln('VIEWPOINTS');
      for (final x in viewpoints) {
        b.writeln('• $x');
      }
    }
    if (openQuestions.isNotEmpty) {
      b
        ..writeln()
        ..writeln('OPEN QUESTIONS');
      for (final x in openQuestions) {
        b.writeln('• $x');
      }
    }
    b
      ..writeln()
      ..writeln('Source: ${s.sourceName} — ${s.link}')
      ..writeln('(AI-assisted analysis via LibPulse)');
    return b.toString();
  }
}

/// Gemini through Firebase AI Logic (Gemini Developer API, works on the free
/// Spark plan). No API key is stored in the app.
class AiService {
  // Latest stable Flash model listed by Firebase AI Logic (Nov 2026).
  static const modelName = 'gemini-3.6-flash';

  final _cache = <String, StoryAnalysis>{};

  StoryAnalysis? cached(Story s) => _cache[s.id];

  Future<StoryAnalysis> analyze(Story s, String fullText) async {
    final hit = _cache[s.id];
    if (hit != null) return hit;

    final model = FirebaseAI.googleAI().generativeModel(
      model: modelName,
      generationConfig: GenerationConfig(responseMimeType: 'application/json', temperature: 0.3),
      systemInstruction: Content.system(_rules),
    );

    final article = fullText.length > 14000 ? fullText.substring(0, 14000) : fullText;
    final prompt = '''
Source: ${s.sourceName}
Published: ${s.published.toIso8601String()}
Headline: ${s.title}
Link: ${s.link}

ARTICLE TEXT:
$article
''';
    final res = await model.generateContent([Content.text(prompt)]);
    final raw = (res.text ?? '').trim();
    final jsonText = raw.startsWith('```') ? raw.replaceAll(RegExp(r'^```(json)?|```$', multiLine: true), '').trim() : raw;
    final a = StoryAnalysis.fromJson(jsonDecode(jsonText) as Map<String, dynamic>);
    _cache[s.id] = a;
    return a;
  }

  static const _rules = '''
You are a careful, neutral news analyst helping Liberian readers understand a news story.

Rules:
- Use ONLY facts stated in the article. If something important is not in the article, say it is not stated. Never invent names, figures, quotes or dates.
- Be politically even-handed. Present the main positions fairly, in neutral words, without taking a side or telling readers what to think.
- Separate facts from claims: attribute claims to the person or group who made them ("X says…").
- Plain, clear English for a general Liberian audience.

Return JSON with exactly these keys:
{
  "summary": [3 to 5 short bullet strings with the key facts],
  "key_people": [people and organisations involved, each "Name — role in this story"],
  "why_it_matters": "2 to 3 sentences on the practical impact for ordinary Liberians, based on the article",
  "viewpoints": [each distinct position in the story, attributed, e.g. "Supporters (who): …", "Critics (who): …"],
  "open_questions": [2 to 4 questions the article leaves unanswered],
  "facebook_post": "A neutral, informative Facebook post of at most 120 words summarising the story, crediting the source by name, ending with an open question that invites respectful discussion. No more than 2 hashtags. No emojis."
}
''';
}
