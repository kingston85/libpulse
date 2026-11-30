import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/post_draft.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'compose_screen.dart';

class PostsScreen extends StatelessWidget {
  const PostsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Facebook posts'),
          bottom: TabBar(tabs: [
            Tab(text: 'Awaiting approval (${app.awaiting.length})'),
            const Tab(text: 'History'),
          ]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ComposeScreen())),
          icon: const Icon(Icons.add),
          label: const Text('New post'),
        ),
        body: TabBarView(children: [
          _list(app.awaiting, 'No posts waiting. Write one, or open a trending story and tap "Prepare a Facebook post".', true),
          _list(app.history, 'Approved, scheduled and rejected posts appear here.', false),
        ]),
      ),
    );
  }

  Widget _list(List<PostDraft> items, String empty, bool open) {
    if (items.isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(empty, textAlign: TextAlign.center, style: const TextStyle(color: LP.muted))));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _PostCard(draft: items[i], open: open),
    );
  }
}

class _PostCard extends StatelessWidget {
  final PostDraft draft;
  final bool open;
  const _PostCard({required this.draft, required this.open});

  static const _labels = {
    PostStatus.draft: 'Draft',
    PostStatus.awaitingApproval: 'Awaiting approval',
    PostStatus.scheduled: 'Scheduled on Facebook',
    PostStatus.published: 'Published',
    PostStatus.handedToShare: 'Opened in share sheet',
    PostStatus.rejected: 'Rejected',
    PostStatus.failed: 'Failed',
  };

  @override
  Widget build(BuildContext context) {
    final d = draft;
    final app = context.read<AppState>();
    final fmt = DateFormat('EEE d MMM, HH:mm');
    final statusColor = switch (d.status) {
      PostStatus.published || PostStatus.scheduled => LP.ok,
      PostStatus.failed => LP.hot,
      _ => LP.muted,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(d.targetKind == PostTargetKind.page ? Icons.flag_outlined : Icons.person_outline, size: 18, color: LP.blue),
            const SizedBox(width: 6),
            Expanded(child: Text(d.targetName, style: const TextStyle(fontWeight: FontWeight.w600))),
            Text(_labels[d.status]!, style: TextStyle(fontSize: 12, color: statusColor, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 10),
          Text(d.message, maxLines: 6, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.4)),
          if (d.link != null) ...[
            const SizedBox(height: 6),
            Text(d.link!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: LP.blue)),
          ],
          if (d.imagePath != null) ...[
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(8),
                child: Image.file(File(d.imagePath!), height: 120, width: double.infinity, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Text('Photo no longer on this phone'))),
          ],
          const SizedBox(height: 8),
          Text(
            d.scheduledFor != null ? 'Goes live ${fmt.format(d.scheduledFor!)}' : 'Created ${fmt.format(d.createdAt)}',
            style: const TextStyle(fontSize: 12, color: LP.muted),
          ),
          if (d.error != null) ...[
            const SizedBox(height: 6),
            Text(d.error!, style: const TextStyle(fontSize: 12, color: LP.hot)),
          ],
          if (open) ...[
            const SizedBox(height: 12),
            Row(children: [
              TextButton(onPressed: () => app.reject(d), child: const Text('Reject')),
              TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ComposeScreen(editing: d))),
                child: const Text('Edit'),
              ),
              const Spacer(),
              FilledButton(onPressed: () => _approve(context, d), child: const Text('Approve')),
            ]),
          ] else
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => app.deleteDraft(d), child: const Text('Remove from list')),
            ),
        ]),
      ),
    );
  }

  Future<void> _approve(BuildContext context, PostDraft d) async {
    final app = context.read<AppState>();
    final isPage = d.targetKind == PostTargetKind.page;
    final when = d.scheduledFor == null ? 'right now' : 'at ${DateFormat('EEE d MMM, HH:mm').format(d.scheduledFor!)}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Approve this post?'),
        content: Text(isPage
            ? 'LibPulse will publish this to your Page "${d.targetName}" $when. Everyone who can see the Page will see it.'
            : 'LibPulse will copy the text and open the share sheet. Choose Facebook, check the post, and press Post yourself.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(isPage ? 'Approve & post' : 'Approve & open share')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await app.approveAndSend(d);
      if (context.mounted) {
        showSnack(context, isPage ? (d.scheduledFor == null ? 'Posted to ${d.targetName}.' : 'Scheduled on ${d.targetName}.') : 'Text copied — finish the post in Facebook.');
      }
    } catch (e) {
      if (context.mounted) showSnack(context, 'Not posted: $e');
    }
  }
}
