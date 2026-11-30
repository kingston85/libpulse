import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/social.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class GroupChatScreen extends StatefulWidget {
  final String groupId;
  final String title;
  const GroupChatScreen({super.key, required this.groupId, required this.title});

  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  final _text = TextEditingController();
  Timer? _typingTimer;
  bool _sending = false;
  late final AppState _app;
  late final Stream<List<ChatMessage>> _messages;
  late final Stream<List<String>> _typing;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppState>();
    _messages = _app.social.messages(widget.groupId);
    _typing = _app.social.typing(widget.groupId);
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _app.social.setTyping(widget.groupId, false);
    _text.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    if (_typingTimer?.isActive ?? false) return; // at most one typing write every 4 s
    _app.social.setTyping(widget.groupId, v.isNotEmpty);
    _typingTimer = Timer(const Duration(seconds: 4), () {});
  }

  Future<void> _send({File? image}) async {
    final t = _text.text;
    if (t.trim().isEmpty && image == null) return;
    setState(() => _sending = true);
    _text.clear();
    try {
      await _app.social.send(widget.groupId, text: t, image: image);
    } catch (e) {
      if (mounted) showSnack(context, 'Not sent: $e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 70);
    if (x != null) await _send(image: File(x.path));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final me = app.social.user?.uid;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<List<ChatMessage>>(
            stream: _messages,
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text('${snap.error}'));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final msgs = snap.data!;
              if (msgs.isEmpty) {
                return const Center(child: Text('Say hello, or share a trending story here.', style: TextStyle(color: LP.muted)));
              }
              return ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(12),
                itemCount: msgs.length,
                itemBuilder: (_, i) => _Bubble(m: msgs[i], mine: msgs[i].uid == me, dataSaver: app.dataSaver),
              );
            },
          ),
        ),
        StreamBuilder<List<String>>(
          stream: _typing,
          builder: (_, snap) {
            final names = snap.data ?? const [];
            if (names.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('${names.take(2).join(', ')} ${names.length == 1 ? 'is' : 'are'} typing…',
                    style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: LP.muted)),
              ),
            );
          },
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: LP.line))),
            child: Row(children: [
              IconButton(tooltip: 'Send a photo', onPressed: _sending ? null : _photo, icon: const Icon(Icons.add_photo_alternate_outlined)),
              Expanded(
                child: TextField(
                  controller: _text,
                  onChanged: _onChanged,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Message',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(tooltip: 'Send', onPressed: _sending ? null : () => _send(), icon: const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Bubble extends StatefulWidget {
  final ChatMessage m;
  final bool mine;
  final bool dataSaver;
  const _Bubble({required this.m, required this.mine, required this.dataSaver});

  @override
  State<_Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<_Bubble> {
  bool _loadImage = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final mine = widget.mine;
    final fg = mine ? Colors.white : LP.ink;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 290),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: mine ? LP.red : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: mine ? null : Border.all(color: LP.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!mine) Text(m.name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: LP.blue)),
          if (m.story != null)
            InkWell(
              onTap: () => launchUrl(Uri.parse(m.story!.link), mode: LaunchMode.externalApplication),
              child: Container(
                margin: const EdgeInsets.only(top: 4, bottom: 4),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: mine ? Colors.white24 : LP.ground, borderRadius: BorderRadius.circular(8)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('TRENDING STORY · ${m.story!.source}', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg)),
                  const SizedBox(height: 2),
                  Text(m.story!.title, style: TextStyle(fontWeight: FontWeight.w600, color: fg)),
                ]),
              ),
            ),
          if (m.imageUrl != null)
            (widget.dataSaver && !_loadImage)
                ? TextButton.icon(
                    onPressed: () => setState(() => _loadImage = true),
                    icon: Icon(Icons.image_outlined, color: fg),
                    label: Text('Tap to load photo', style: TextStyle(color: fg)),
                  )
                : Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(m.imageUrl!, cacheWidth: 600)),
                  ),
          if (m.text.isNotEmpty) Text(m.text, style: TextStyle(color: fg, fontSize: 15, height: 1.35)),
          const SizedBox(height: 2),
          Text(m.pending ? 'Sending…' : timeAgo(m.createdAt), style: TextStyle(fontSize: 10, color: mine ? Colors.white70 : LP.muted)),
        ]),
      ),
    );
  }
}
