import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/social.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/sign_in_card.dart';
import 'group_chat_screen.dart';

class ChatsScreen extends StatelessWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.social.signedIn) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chats')),
        body: const SignInCard(why: 'Sign in to join groups and talk about today\'s stories.'),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Chats'),
          bottom: const TabBar(tabs: [Tab(text: 'My groups'), Tab(text: 'Find groups')]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _create(context),
          icon: const Icon(Icons.group_add_outlined),
          label: const Text('New group'),
        ),
        body: TabBarView(children: [
          _GroupList(load: app.social.myGroups, empty: 'You are not in any group yet. Find one or create your own.'),
          _GroupList(load: app.social.publicGroups, empty: 'No public groups yet. Start the first one.', showJoin: true),
        ]),
      ),
    );
  }

  Future<void> _create(BuildContext context) async {
    final name = TextEditingController();
    var topic = 'General';
    String? county;
    var isPublic = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('New group'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Group name')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: topic,
                decoration: const InputDecoration(labelText: 'Topic'),
                items: ['General', ...topicKeywords.keys].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (v) => set(() => topic = v ?? 'General'),
              ),
              DropdownButtonFormField<String?>(
                value: county,
                decoration: const InputDecoration(labelText: 'County (optional)'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('All of Liberia')),
                  ...liberiaCounties.map((c) => DropdownMenuItem<String?>(value: c, child: Text(c))),
                ],
                onChanged: (v) => set(() => county = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Anyone can find and join'),
                value: isPublic,
                onChanged: (v) => set(() => isPublic = v),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty || !context.mounted) return;
    final app = context.read<AppState>();
    try {
      final id = await app.social.createGroup(name: name.text, topic: topic, county: county, isPublic: isPublic);
      if (context.mounted) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => GroupChatScreen(groupId: id, title: name.text.trim())));
      }
    } catch (e) {
      if (context.mounted) showSnack(context, 'Could not create group: $e');
    }
  }
}

class _GroupList extends StatefulWidget {
  final Stream<List<ChatGroup>> Function() load;
  final String empty;
  final bool showJoin;
  const _GroupList({required this.load, required this.empty, this.showJoin = false});

  @override
  State<_GroupList> createState() => _GroupListState();
}

class _GroupListState extends State<_GroupList> {
  late final Stream<List<ChatGroup>> _stream = widget.load();

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final me = app.social.user?.uid;
    final empty = widget.empty;
    final showJoin = widget.showJoin;
    return StreamBuilder<List<ChatGroup>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('${snap.error}')));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final groups = snap.data!;
        if (groups.isEmpty) {
          return Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(empty, textAlign: TextAlign.center, style: const TextStyle(color: LP.muted))));
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
          itemCount: groups.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final g = groups[i];
            final member = g.members.contains(me);
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: LP.blue,
                foregroundColor: Colors.white,
                child: Text(g.name.isEmpty ? '?' : g.name.characters.first.toUpperCase()),
              ),
              title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                showJoin ? '${g.topic}${g.county != null ? ' · ${g.county}' : ''} · ${g.members.length} members' : g.lastMessage,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: showJoin && !member
                  ? FilledButton.tonal(onPressed: () => app.social.join(g), child: const Text('Join'))
                  : Text(timeAgo(g.lastAt), style: const TextStyle(fontSize: 12, color: LP.muted)),
              onTap: member
                  ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => GroupChatScreen(groupId: g.id, title: g.name)))
                  : null,
            );
          },
        );
      },
    );
  }
}
