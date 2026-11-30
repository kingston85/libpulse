import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/story.dart';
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

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = widget.story;
    final saved = app.isSaved(s);
    final loadImage = s.imageUrl != null && (!app.dataSaver || _showImage);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.sourceName, overflow: TextOverflow.ellipsis),
        actions: [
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
        if (s.summary.isNotEmpty)
          Text(s.summary, style: const TextStyle(fontSize: 15, height: 1.5, color: Color(0xFF344054))),
        const SizedBox(height: 16),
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
        const SizedBox(height: 24),
        FilledButton.icon(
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
          onPressed: s.link.isEmpty
              ? null
              : () => launchUrl(Uri.parse(s.link), mode: LaunchMode.externalApplication),
        ),
      ]),
    );
  }
}
