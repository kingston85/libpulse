import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/social.dart';
import '../models/story.dart';
import '../screens/group_chat_screen.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'common.dart';

/// Bottom sheet: pick one of your groups and post the story into it.
Future<void> shareStoryToGroup(BuildContext context, Story s) async {
  final app = context.read<AppState>();
  if (!app.social.signedIn) {
    showSnack(context, 'Sign in from the Chats tab first.');
    return;
  }
  final group = await showModalBottomSheet<ChatGroup>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => StreamBuilder<List<ChatGroup>>(
      stream: app.social.myGroups(),
      builder: (ctx, snap) {
        if (!snap.hasData) return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
        final groups = snap.data!;
        if (groups.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Join or create a group in the Chats tab first.', style: TextStyle(color: LP.muted)),
          );
        }
        return ListView(shrinkWrap: true, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Discuss in…', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
          for (final g in groups)
            ListTile(
              leading: const Icon(Icons.forum_outlined),
              title: Text(g.name),
              subtitle: Text(g.topic),
              onTap: () => Navigator.pop(ctx, g),
            ),
        ]);
      },
    ),
  );
  if (group == null || !context.mounted) return;
  try {
    await app.social.send(group.id, story: SharedStory(title: s.title, link: s.link, source: s.sourceName));
    if (context.mounted) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => GroupChatScreen(groupId: group.id, title: group.name)));
    }
  } catch (e) {
    if (context.mounted) showSnack(context, 'Not shared: $e');
  }
}
