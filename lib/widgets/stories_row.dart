import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/social.dart';
import '../screens/post_story_screen.dart';
import '../screens/story_viewer_screen.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// The horizontal row of 24-hour stories at the top of Trending.
class StoriesRow extends StatefulWidget {
  const StoriesRow({super.key});

  @override
  State<StoriesRow> createState() => _StoriesRowState();
}

class _StoriesRowState extends State<StoriesRow> {
  Stream<List<MediaStory>>? _stream;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.social.signedIn) return const SizedBox.shrink();
    _stream ??= app.social.activeStories();
    return SizedBox(
      height: 96,
      child: StreamBuilder<List<MediaStory>>(
        stream: _stream,
        builder: (context, snap) {
          final stories = snap.data ?? const <MediaStory>[];
          return ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            _Bubble(
              label: 'Add story',
              color: LP.ground,
              child: const Icon(Icons.add, color: LP.red),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PostStoryScreen())),
            ),
            for (var i = 0; i < stories.length; i++)
              _Bubble(
                label: stories[i].name,
                color: stories[i].isVideo ? LP.blue : const Color(0xFF344054),
                child: Icon(stories[i].isVideo ? Icons.play_arrow : Icons.photo, color: Colors.white),
                onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => StoryViewerScreen(stories: stories, start: i),
                )),
              ),
          ]);
        },
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String label;
  final Color color;
  final Widget child;
  final VoidCallback onTap;
  const _Bubble({required this.label, required this.color, required this.child, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(40),
          onTap: onTap,
          child: SizedBox(
            width: 68,
            child: Column(children: [
              Container(
                width: 60,
                height: 60,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: LP.red, width: 2.5)),
                child: CircleAvatar(backgroundColor: color, child: child),
              ),
              const SizedBox(height: 4),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
            ]),
          ),
        ),
      );
}
