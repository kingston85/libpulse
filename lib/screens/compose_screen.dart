import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/post_draft.dart';
import '../models/story.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Write a post (or edit one). Saving puts it in the approval queue —
/// nothing is posted from this screen.
class ComposeScreen extends StatefulWidget {
  final Story? fromStory;
  final PostDraft? editing;
  final String? initialMessage; // e.g. an AI-drafted analysis post
  const ComposeScreen({super.key, this.fromStory, this.editing, this.initialMessage});

  @override
  State<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends State<ComposeScreen> {
  late final TextEditingController _msg;
  late final TextEditingController _link;
  String? _imagePath;
  String _target = 'profile'; // 'profile' or a Page ID
  DateTime? _when;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    final s = widget.fromStory;
    _msg = TextEditingController(text: e?.message ?? widget.initialMessage ?? (s != null ? '${s.title}\n\nVia ${s.sourceName}. What do you think?' : ''));
    _link = TextEditingController(text: e?.link ?? s?.link ?? '');
    _imagePath = e?.imagePath;
    _when = e?.scheduledFor;
    if (e != null) {
      _target = e.targetKind == PostTargetKind.profile ? 'profile' : (e.pageId ?? 'profile');
    } else {
      final pages = context.read<AppState>().facebook.pages.where((p) => p.canPost);
      if (pages.isNotEmpty) _target = pages.first.id;
    }
  }

  @override
  void dispose() {
    _msg.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 80);
    if (x != null) setState(() => _imagePath = x.path);
  }

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
      initialDate: _when ?? now,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))));
    if (time == null) return;
    setState(() => _when = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _save() async {
    if (_msg.text.trim().isEmpty) {
      showSnack(context, 'Write something first.');
      return;
    }
    final app = context.read<AppState>();
    final isProfile = _target == 'profile';
    final e = widget.editing;
    if (e != null) {
      e
        ..message = _msg.text.trim()
        ..link = _link.text.trim().isEmpty ? null : _link.text.trim()
        ..imagePath = _imagePath
        ..targetKind = isProfile ? PostTargetKind.profile : PostTargetKind.page
        ..pageId = isProfile ? null : _target
        ..targetName = isProfile ? 'My profile' : (app.facebook.pageById(_target)?.name ?? 'Page')
        ..scheduledFor = isProfile ? null : _when
        ..status = PostStatus.awaitingApproval
        ..error = null;
      await app.updateDraft(e);
    } else {
      await app.queuePost(
        message: _msg.text,
        link: _link.text,
        imagePath: _imagePath,
        targetKind: isProfile ? PostTargetKind.profile : PostTargetKind.page,
        pageId: isProfile ? null : _target,
        scheduledFor: isProfile ? null : _when,
        fromStoryId: widget.fromStory?.id,
      );
    }
    if (!mounted) return;
    showSnack(context, 'Saved to Posts › Awaiting approval. Nothing has been posted.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pages = app.facebook.pages.where((p) => p.canPost).toList();
    final isProfile = _target == 'profile';
    return Scaffold(
      appBar: AppBar(title: Text(widget.editing == null ? 'New post' : 'Edit post')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButtonFormField<String>(
          value: _target,
          decoration: const InputDecoration(labelText: 'Post to', border: OutlineInputBorder()),
          items: [
            for (final p in pages) DropdownMenuItem(value: p.id, child: Text('Page: ${p.name}')),
            const DropdownMenuItem(value: 'profile', child: Text('My personal profile (you finish it in Facebook)')),
          ],
          onChanged: (v) => setState(() => _target = v ?? 'profile'),
        ),
        if (pages.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Connect Facebook in Account to post to Pages you manage.', style: TextStyle(fontSize: 12, color: LP.muted)),
          ),
        if (isProfile)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Facebook does not let apps post to personal profiles. On approval, LibPulse copies the text and opens '
              'the share sheet; choose Facebook, paste if needed, and press Post.',
              style: TextStyle(fontSize: 12, color: LP.muted),
            ),
          ),
        const SizedBox(height: 16),
        TextField(
          controller: _msg,
          minLines: 5,
          maxLines: 12,
          decoration: const InputDecoration(labelText: 'Message', border: OutlineInputBorder(), alignLabelWithHint: true),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _link,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'Link (optional)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        Row(children: [
          OutlinedButton.icon(onPressed: _pickImage, icon: const Icon(Icons.photo_outlined), label: Text(_imagePath == null ? 'Add photo' : 'Change photo')),
          if (_imagePath != null) ...[
            const SizedBox(width: 12),
            ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(File(_imagePath!), width: 46, height: 46, fit: BoxFit.cover)),
            IconButton(tooltip: 'Remove photo', onPressed: () => setState(() => _imagePath = null), icon: const Icon(Icons.close)),
          ],
        ]),
        if (!isProfile) ...[
          const SizedBox(height: 12),
          Row(children: [
            OutlinedButton.icon(
              onPressed: _pickTime,
              icon: const Icon(Icons.schedule),
              label: Text(_when == null ? 'Post right after approval' : 'Scheduled: ${DateFormat('EEE d MMM, HH:mm').format(_when!)}'),
            ),
            if (_when != null) IconButton(tooltip: 'Clear time', onPressed: () => setState(() => _when = null), icon: const Icon(Icons.close)),
          ]),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: _save, child: const Text('Send to approval queue')),
      ]),
    );
  }
}
