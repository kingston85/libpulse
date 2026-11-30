import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/story.dart';
import '../screens/story_screen.dart';
import '../state/app_state.dart';
import '../theme.dart';

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'now';
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  return '${d.inDays}d';
}

String agoText(DateTime t) {
  final a = timeAgo(t);
  return a == 'now' ? 'just now' : '$a ago';
}

String compact(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}

class TopicTag extends StatelessWidget {
  final String text;
  const TopicTag(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: const Color(0xFFE8EEFB), borderRadius: BorderRadius.circular(5)),
        child: Text(text.toUpperCase(),
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: LP.blue)),
      );
}

class StoryCard extends StatelessWidget {
  final Story story;
  final int? rank;
  const StoryCard({super.key, required this.story, this.rank});

  @override
  Widget build(BuildContext context) {
    final dataSaver = context.select<AppState, bool>((s) => s.dataSaver);
    final s = story;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StoryScreen(story: s))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (rank != null)
              SizedBox(
                width: 26,
                child: Text('$rank',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: rank == 1 ? LP.red : const Color(0xFF98A2B3))),
              ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  TopicTag(s.topic),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text('${s.sourceName} · ${timeAgo(s.published)}',
                        overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: LP.muted)),
                  ),
                ]),
                const SizedBox(height: 6),
                Text(s.title, maxLines: 3, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.35)),
                const SizedBox(height: 6),
                Wrap(spacing: 12, children: [
                  if (s.engagement > 0) Text('▲ ${compact(s.reactions)} · ${compact(s.comments)} comments',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF475467))),
                  if (s.crossMentions > 0)
                    Text('${s.crossMentions + 1} sources', style: const TextStyle(fontSize: 11, color: LP.hot, fontWeight: FontWeight.w600)),
                ]),
              ]),
            ),
            if (!dataSaver && s.imageUrl != null) ...[
              const SizedBox(width: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(s.imageUrl!, width: 64, height: 64, fit: BoxFit.cover,
                    cacheWidth: 160, errorBuilder: (_, __, ___) => const SizedBox(width: 64, height: 64)),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

void showSnack(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
