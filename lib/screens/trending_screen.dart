import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/story.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/stories_row.dart';

class TrendingScreen extends StatefulWidget {
  const TrendingScreen({super.key});

  @override
  State<TrendingScreen> createState() => _TrendingScreenState();
}

class _TrendingScreenState extends State<TrendingScreen> {
  int _mode = 0; // 0 Today, 1 Rising, 2 Saved

  List<Story> _pick(AppState s) {
    final today = DateTime.now().subtract(const Duration(hours: 24));
    switch (_mode) {
      case 1:
        return s.stories.where((x) => x.crossMentions > 0 || x.engagement > 0).toList();
      case 2:
        return s.saved;
      default:
        return s.stories.where((x) => x.published.isAfter(today)).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final list = _pick(s);
    return Scaffold(
      appBar: AppBar(
        title: const Text('LibPulse'),
        actions: [
          FilterChip(
            label: Text(s.dataSaver ? 'Data saver ON' : 'Data saver'),
            avatar: const Icon(Icons.network_check, size: 16),
            selected: s.dataSaver,
            onSelected: s.setDataSaver,
          ),
          const SizedBox(width: 12),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 0, label: Text('Today')),
                ButtonSegment(value: 1, label: Text('Rising')),
                ButtonSegment(value: 2, label: Text('Saved')),
              ],
              selected: {_mode},
              onSelectionChanged: (v) => setState(() => _mode = v.first),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: s.refreshFeed,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const StoriesRow(),
            if (s.loading) const LinearProgressIndicator(),
            if (s.offline)
              _Banner(icon: Icons.cloud_off, text: 'Offline — showing stories saved on your phone.'),
            if (s.sources.isEmpty)
              const _Banner(
                icon: Icons.info_outline,
                text: 'No sources yet. Go to Account › Sources and add Liberian news RSS feeds or Facebook Pages.',
              ),
            if (s.updatedAt != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Updated ${agoText(s.updatedAt!)} · pull down to refresh',
                    style: const TextStyle(fontSize: 11, color: LP.muted)),
              ),
            for (var i = 0; i < list.length; i++) ...[
              StoryCard(story: list[i], rank: _mode == 2 ? null : i + 1),
              const SizedBox(height: 10),
            ],
            if (list.isEmpty && s.sources.isNotEmpty && !s.loading)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: Text('Nothing here yet.', style: TextStyle(color: LP.muted))),
              ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Banner({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: LP.line)),
        child: Row(children: [
          Icon(icon, size: 18, color: LP.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ]),
      );
}
