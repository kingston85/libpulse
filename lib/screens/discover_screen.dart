import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  String _q = '';
  String? _topic;
  String? _county;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final q = _q.toLowerCase();
    final results = app.stories.where((s) {
      if (_topic != null && s.topic != _topic) return false;
      if (_county != null && !s.counties.contains(_county)) return false;
      if (q.isEmpty) return true;
      return s.title.toLowerCase().contains(q) || s.summary.toLowerCase().contains(q) || s.sourceName.toLowerCase().contains(q);
    }).toList();
    final topics = ['General', ...topicKeywords.keys];

    return Scaffold(
      appBar: AppBar(title: const Text('Discover')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'Search stories and sources',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: LP.line)),
          ),
          onChanged: (v) => setState(() => _q = v),
        ),
        const SizedBox(height: 16),
        const _Label('Topic'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in topics)
            ChoiceChip(label: Text(t), selected: _topic == t, onSelected: (on) => setState(() => _topic = on ? t : null)),
        ]),
        const SizedBox(height: 16),
        const _Label('County'),
        SizedBox(
          height: 40,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final c in liberiaCounties)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(label: Text(c), selected: _county == c, onSelected: (on) => setState(() => _county = on ? c : null)),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        _Label('${results.length} stories'),
        for (final s in results) ...[StoryCard(story: s), const SizedBox(height: 10)],
      ]),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text.toUpperCase(),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: Color(0xFF475467))),
      );
}
