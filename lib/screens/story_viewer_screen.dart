import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../models/social.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class StoryViewerScreen extends StatefulWidget {
  final List<MediaStory> stories;
  final int start;
  const StoryViewerScreen({super.key, required this.stories, required this.start});

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen> {
  late int _i = widget.start;
  late final PageController _pages = PageController(initialPage: widget.start);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final n = _i + delta;
    if (n < 0 || n >= widget.stories.length) {
      Navigator.pop(context);
      return;
    }
    _pages.animateToPage(n, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      backgroundColor: const Color(0xFF0B1220),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(children: [
              for (var k = 0; k < widget.stories.length; k++)
                Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(color: k <= _i ? Colors.white : Colors.white30, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: widget.stories.length,
              onPageChanged: (v) => setState(() => _i = v),
              itemBuilder: (_, k) => _StoryPage(
                story: widget.stories[k],
                dataSaver: app.dataSaver,
                isMine: widget.stories[k].uid == app.social.user?.uid,
                onNext: () => _go(1),
                onPrev: () => _go(-1),
                onDelete: () async {
                  await app.social.deleteStory(widget.stories[k]);
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _StoryPage extends StatefulWidget {
  final MediaStory story;
  final bool dataSaver;
  final bool isMine;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final Future<void> Function() onDelete;
  const _StoryPage({
    required this.story,
    required this.dataSaver,
    required this.isMine,
    required this.onNext,
    required this.onPrev,
    required this.onDelete,
  });

  @override
  State<_StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<_StoryPage> {
  VideoPlayerController? _video;
  bool _load = false;
  Timer? _photoTimer;
  bool _ended = false;

  @override
  void initState() {
    super.initState();
    if (!widget.dataSaver) _start();
  }

  void _start() {
    setState(() => _load = true);
    if (widget.story.isVideo) {
      _video = VideoPlayerController.networkUrl(Uri.parse(widget.story.mediaUrl))
        ..initialize().then((_) {
          if (!mounted) return;
          setState(() {});
          _video!.play();
          _video!.addListener(() {
            final v = _video!.value;
            if (!_ended && v.isInitialized && !v.isPlaying && v.position >= v.duration && mounted) {
              _ended = true;
              widget.onNext();
            }
          });
        });
    } else {
      _photoTimer = Timer(const Duration(seconds: 7), widget.onNext);
    }
  }

  @override
  void dispose() {
    _photoTimer?.cancel();
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.story;
    final mb = (s.bytes / 1048576).toStringAsFixed(1);
    Widget media;
    if (!_load) {
      media = Center(
        child: FilledButton.icon(
          onPressed: _start,
          icon: Icon(s.isVideo ? Icons.play_arrow : Icons.image_outlined),
          label: Text('Data saver on — load ${s.isVideo ? 'video' : 'photo'} ($mb MB)'),
        ),
      );
    } else if (s.isVideo) {
      final v = _video;
      media = (v != null && v.value.isInitialized)
          ? GestureDetector(
              onTap: () async {
                v.value.isPlaying ? await v.pause() : await v.play();
                if (mounted) setState(() {});
              },
              child: Center(child: AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v))),
            )
          : const Center(child: CircularProgressIndicator(color: Colors.white));
    } else {
      media = Center(
        child: Image.network(s.mediaUrl, fit: BoxFit.contain,
            loadingBuilder: (_, child, p) => p == null ? child : const CircularProgressIndicator(color: Colors.white)),
      );
    }

    return Stack(children: [
      Positioned.fill(child: media),
      // tap left third = back, right third = next (photos only; videos use tap to pause)
      if (!s.isVideo) ...[
        Positioned(left: 0, top: 80, bottom: 120, width: 110, child: GestureDetector(onTap: widget.onPrev)),
        Positioned(right: 0, top: 80, bottom: 120, width: 110, child: GestureDetector(onTap: widget.onNext)),
      ],
      Positioned(
        top: 8,
        left: 12,
        right: 4,
        child: Row(children: [
          CircleAvatar(radius: 18, backgroundColor: LP.blue, child: Text(s.name.isEmpty ? '?' : s.name.characters.first, style: const TextStyle(color: Colors.white))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              Text('${s.topic} · ${agoText(s.createdAt)}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
          ),
          if (widget.isMine)
            IconButton(tooltip: 'Delete my story', onPressed: widget.onDelete, icon: const Icon(Icons.delete_outline, color: Colors.white)),
          IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
        ]),
      ),
      if (s.caption.isNotEmpty)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87]),
            ),
            child: Text(s.caption, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
          ),
        ),
    ]);
  }
}
