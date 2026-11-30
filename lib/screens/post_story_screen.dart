import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Post a photo or short video that disappears after 24 hours.
class PostStoryScreen extends StatefulWidget {
  const PostStoryScreen({super.key});

  @override
  State<PostStoryScreen> createState() => _PostStoryScreenState();
}

class _PostStoryScreenState extends State<PostStoryScreen> {
  final _caption = TextEditingController();
  File? _file;
  bool _isVideo = false;
  String _topic = 'General';
  bool _busy = false;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pick(bool video, ImageSource src) async {
    final picker = ImagePicker();
    final x = video
        ? await picker.pickVideo(source: src, maxDuration: const Duration(seconds: 30))
        : await picker.pickImage(source: src, maxWidth: 1280, imageQuality: 70);
    if (x != null) setState(() {
      _file = File(x.path);
      _isVideo = video;
    });
  }

  Future<void> _post() async {
    if (_file == null) return;
    setState(() => _busy = true);
    try {
      await context.read<AppState>().social.postStory(file: _file!, isVideo: _isVideo, caption: _caption.text, topic: _topic);
      if (!mounted) return;
      showSnack(context, 'Story posted. It disappears after 24 hours.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, 'Not posted: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New story')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: () => _pick(false, ImageSource.camera), icon: const Icon(Icons.photo_camera_outlined), label: const Text('Take photo')),
          OutlinedButton.icon(onPressed: () => _pick(false, ImageSource.gallery), icon: const Icon(Icons.photo_outlined), label: const Text('Photo from gallery')),
          OutlinedButton.icon(onPressed: () => _pick(true, ImageSource.camera), icon: const Icon(Icons.videocam_outlined), label: const Text('Record video')),
          OutlinedButton.icon(onPressed: () => _pick(true, ImageSource.gallery), icon: const Icon(Icons.video_library_outlined), label: const Text('Video from gallery')),
        ]),
        const SizedBox(height: 8),
        const Text('Videos: up to 30 seconds and 15 MB, so they stay cheap to watch on mobile data.',
            style: TextStyle(fontSize: 12, color: LP.muted)),
        const SizedBox(height: 16),
        if (_file != null)
          Container(
            height: 220,
            decoration: BoxDecoration(color: const Color(0xFF0B1220), borderRadius: BorderRadius.circular(14)),
            clipBehavior: Clip.antiAlias,
            child: _isVideo
                ? const Center(child: Icon(Icons.play_circle_outline, color: Colors.white, size: 56))
                : Image.file(_file!, fit: BoxFit.cover, width: double.infinity),
          ),
        const SizedBox(height: 16),
        TextField(controller: _caption, maxLength: 150, decoration: const InputDecoration(labelText: 'Caption', border: OutlineInputBorder())),
        DropdownButtonFormField<String>(
          value: _topic,
          decoration: const InputDecoration(labelText: 'Topic', border: OutlineInputBorder()),
          items: ['General', ...topicKeywords.keys].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
          onChanged: (v) => setState(() => _topic = v ?? 'General'),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _file == null || _busy ? null : _post,
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Post story (24 hours)'),
        ),
      ]),
    );
  }
}
