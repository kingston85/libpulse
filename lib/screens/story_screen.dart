import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/story.dart';
import '../services/ai_service.dart';
import '../services/article_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/share_to_group.dart';
import 'compose_screen.dart';

class StoryScreen extends StatefulWidget {
  final Story story;
  const StoryScreen({super.key, required this.story});

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> {
  bool _showImage = false;
  bool _loadingText = false;
  String? _textError;
  bool _expanded = false;

  bool _analyzing = false;
  String? _aiError;
  StoryAnalysis? _analysis;

  @override
  void initState() {
    super.initState();
    _analysis = context.read<AppState>().ai.cached(widget.story);
    // Fetch the full story automatically unless data saver is on.
    if (widget.story.content.isEmpty && !context.read<AppState>().dataSaver) _loadFullText();
  }

  Future<void> _loadFullText() async {
    final s = widget.story;
    if (s.content.isNotEmpty || s.link.isEmpty) return;
    setState(() {
      _loadingText = true;
      _textError = null;
    });
    try {
      s.content = await fetchFullText(s.link);
      if (!mounted) return;
      final app = context.read<AppState>();
      if (app.isSaved(s)) await app.store.saveSavedStories(app.saved); // keep full text offline
    } catch (e) {
      _textError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => _loadingText = false);
    }
  }

  Future<void> _analyze() async {
    final s = widget.story;
    setState(() {
      _analyzing = true;
      _aiError = null;
    });
    try {
      if (s.content.isEmpty) await _loadFullText();
      final text = s.content.isNotEmpty ? s.content : s.summary;
      if (text.trim().length < 80) throw Exception('Not enough story text to analyse.');
      final a = await context.read<AppState>().ai.analyze(s, text);
      if (mounted) setState(() => _analysis = a);
    } catch (e) {
      final msg = e.toString();
      _aiError = msg.contains('PERMISSION_DENIED') || msg.contains('API has not been used') || msg.contains('firebasevertexai')
          ? 'AI is not switched on yet. In the Firebase console open AI Services › AI Logic › Get started and choose the Gemini Developer API.'
          : 'Analysis failed: ${msg.replaceFirst('Exception: ', '')}';
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  void _postAnalysis() {
    final a = _analysis!;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ComposeScreen(fromStory: widget.story, initialMessage: a.facebookPost)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = widget.story;
    final saved = app.isSaved(s);
    final loadImage = s.imageUrl != null && (!app.dataSaver || _showImage);
    final body = s.content.isNotEmpty ? s.content : s.summary;
    final paras = body.split('\n\n');
    final showAll = _expanded || paras.length <= 4;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.sourceName, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Share story',
            icon: const Icon(Icons.share_outlined),
            onPressed: () => Share.share('${s.title}\n\n${s.link}'),
          ),
          IconButton(
            tooltip: saved ? 'Remove from saved' : 'Save for offline',
            icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: saved ? LP.red : null),
            onPressed: () => app.toggleSaved(s),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          TopicTag(s.topic),
          const SizedBox(width: 8),
          Text('${s.sourceKind == 'facebook' ? 'Facebook Page' : 'News site'} · ${agoText(s.published)}',
              style: const TextStyle(fontSize: 12, color: LP.muted)),
        ]),
        const SizedBox(height: 12),
        Text(s.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.25)),
        const SizedBox(height: 14),
        if (loadImage)
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.network(s.imageUrl!, height: 190, width: double.infinity, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          )
        else if (s.imageUrl != null)
          OutlinedButton.icon(
            onPressed: () => setState(() => _showImage = true),
            icon: const Icon(Icons.image_outlined),
            label: const Text('Data saver is on — tap to load the photo'),
          ),
        const SizedBox(height: 14),

        // ---- the story itself ----
        for (final p in (showAll ? paras : paras.take(4)))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SelectableText(p, style: const TextStyle(fontSize: 16, height: 1.55, color: Color(0xFF344054))),
          ),
        if (!showAll)
          TextButton(onPressed: () => setState(() => _expanded = true), child: Text('Read the rest (${paras.length - 4} more paragraphs)')),
        if (s.content.isEmpty) ...[
          if (_loadingText)
            const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: LinearProgressIndicator())
          else
            OutlinedButton.icon(
              onPressed: _loadFullText,
              icon: const Icon(Icons.article_outlined),
              label: const Text('Load the full story'),
            ),
          if (_textError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('$_textError Tap "Open original" to read it on the site.',
                  style: const TextStyle(fontSize: 12, color: LP.hot)),
            ),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 16, runSpacing: 6, children: [
          if (s.engagement > 0) ...[
            Text('${compact(s.reactions)} reactions'),
            Text('${compact(s.comments)} comments'),
            Text('${compact(s.shares)} shares'),
          ],
          if (s.counties.isNotEmpty) Text('Counties: ${s.counties.join(', ')}'),
          if (s.crossMentions > 0)
            Text('Covered by ${s.crossMentions + 1} sources', style: const TextStyle(color: LP.hot, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 20),

        // ---- AI analysis ----
        if (_analysis == null)
          FilledButton.icon(
            onPressed: _analyzing ? null : _analyze,
            icon: _analyzing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.auto_awesome),
            label: Text(_analyzing ? 'Analysing the story…' : 'Analyse with AI'),
          ),
        if (_aiError != null)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(_aiError!, style: const TextStyle(color: LP.hot, fontSize: 13))),
        if (_analysis != null) _AnalysisCard(analysis: _analysis!, story: s, onPost: _postAnalysis),
        const SizedBox(height: 16),

        // ---- actions ----
        OutlinedButton.icon(
          icon: const Icon(Icons.edit_note),
          label: const Text('Prepare a Facebook post'),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ComposeScreen(fromStory: s))),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          icon: const Icon(Icons.forum_outlined),
          label: const Text('Discuss in a group'),
          onPressed: () => shareStoryToGroup(context, s),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          icon: const Icon(Icons.open_in_new),
          label: const Text('Open original'),
          onPressed: s.link.isEmpty ? null : () => launchUrl(Uri.parse(s.link), mode: LaunchMode.externalApplication),
        ),
      ]),
    );
  }
}

class _AnalysisCard extends StatelessWidget {
  final StoryAnalysis analysis;
  final Story story;
  final VoidCallback onPost;
  const _AnalysisCard({required this.analysis, required this.story, required this.onPost});

  Widget _section(String title, List<String> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: LP.blue)),
        const SizedBox(height: 4),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('•  ', style: TextStyle(height: 1.4)),
              Expanded(child: Text(i, style: const TextStyle(height: 1.4))),
            ]),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.auto_awesome, size: 18, color: LP.red),
            SizedBox(width: 6),
            Text('AI analysis', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ]),
          const SizedBox(height: 2),
          const Text('Generated from the article only. Check important facts before sharing.',
              style: TextStyle(fontSize: 11, color: LP.muted)),
          _section('Summary', a.summary),
          if (a.whyItMatters.isNotEmpty) _section('Why it matters', [a.whyItMatters]),
          _section('Who is involved', a.keyPeople),
          _section('Viewpoints', a.viewpoints),
          _section('Open questions', a.openQuestions),
          if (a.facebookPost.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('DRAFT FACEBOOK POST', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: LP.blue)),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: LP.ground, borderRadius: BorderRadius.circular(10)),
              child: SelectableText(a.facebookPost, style: const TextStyle(height: 1.45)),
            ),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => Share.share(a.toShareText(story)),
                icon: const Icon(Icons.share_outlined),
                label: const Text('Share'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: a.facebookPost.isEmpty ? null : onPost,
                icon: const Icon(Icons.send_outlined),
                label: const Text('Post analysis'),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          const Text('"Post analysis" opens the post editor. It goes to Posts › Awaiting approval; nothing is published until you approve it.',
              style: TextStyle(fontSize: 11, color: LP.muted)),
        ]),
      ),
    );
  }
}
