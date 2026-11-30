import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fb = app.facebook;
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const _Header('Facebook'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(fb.isConnected ? 'Connected as ${fb.userName ?? 'you'}' : 'Not connected',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              const Text(
                'LibPulse can post to Pages you manage, and only after you tap Approve. '
                'It cannot post to your personal profile or to groups automatically — Facebook does not allow it.',
                style: TextStyle(fontSize: 12, color: LP.muted),
              ),
              if (fb.isConnected) ...[
                const SizedBox(height: 6),
                Text(
                  fb.longLived ? 'Stays signed in (long-lived token).' : 'Short sign-in: you may need to reconnect every hour or two.',
                  style: TextStyle(fontSize: 12, color: fb.longLived ? LP.ok : LP.hot),
                ),
              ],
              if (app.firebaseNote != null) ...[
                const SizedBox(height: 6),
                Text(app.firebaseNote!, style: const TextStyle(fontSize: 12, color: LP.hot)),
              ],
              const SizedBox(height: 12),
              if (!fb.isConnected)
                FilledButton.icon(
                  icon: const Icon(Icons.facebook),
                  label: const Text('Connect Facebook'),
                  onPressed: () => _run(context, app.connectFacebook, 'Connected.'),
                )
              else
                Row(children: [
                  OutlinedButton(onPressed: () => _run(context, app.refreshPages, 'Pages refreshed.'), child: const Text('Refresh Pages')),
                  const SizedBox(width: 8),
                  TextButton(onPressed: () => _run(context, app.disconnectFacebook, 'Disconnected.'), child: const Text('Disconnect')),
                ]),
            ]),
          ),
        ),
        if (fb.isConnected) ...[
          const SizedBox(height: 10),
          if (fb.pages.isEmpty)
            const Text('No Pages found. Make sure you selected your Pages during Facebook Login.', style: TextStyle(fontSize: 12, color: LP.muted)),
          for (final p in fb.pages)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: LP.blue,
                backgroundImage: (p.pictureUrl != null && !app.dataSaver) ? NetworkImage(p.pictureUrl!) : null,
                child: p.pictureUrl == null || app.dataSaver ? Text(p.name.characters.first) : null,
              ),
              title: Text(p.name),
              subtitle: Text(p.canPost ? 'Can post (after approval)' : 'Your role cannot post here'),
            ),
        ],
        const SizedBox(height: 20),
        const _Header('Chats & stories account'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.forum_outlined),
          title: Text(app.social.signedIn ? 'Signed in as ${app.social.displayName}' : 'Not signed in'),
          subtitle: Text(app.social.signedIn ? 'Used for groups and 24-hour stories' : 'Sign in from the Chats tab'),
          trailing: app.social.signedIn
              ? TextButton(onPressed: () => _run(context, app.social.signOut, 'Signed out.'), child: const Text('Sign out'))
              : null,
        ),
        const SizedBox(height: 20),
        const _Header('Story sources'),
        const Text(
          'Add RSS feeds of Liberian news websites, and Facebook Pages (Page ID or username). '
          'Other people\'s Pages only load once Meta approves "Page Public Content Access" for your app.',
          style: TextStyle(fontSize: 12, color: LP.muted),
        ),
        const SizedBox(height: 8),
        for (final s in app.sources)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(s.kind == 'rss' ? Icons.rss_feed : Icons.flag_outlined),
            title: Text(s.name),
            subtitle: Text(app.sourceErrors[s.name] ?? s.address,
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: app.sourceErrors.containsKey(s.name) ? LP.hot : null)),
            trailing: IconButton(tooltip: 'Remove source', icon: const Icon(Icons.delete_outline), onPressed: () => app.removeSource(s)),
          ),
        OutlinedButton.icon(onPressed: () => _addSource(context), icon: const Icon(Icons.add), label: const Text('Add source')),
        const SizedBox(height: 20),
        const _Header('Data'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Data saver'),
          subtitle: const Text('Don\'t load photos until you tap them'),
          value: app.dataSaver,
          onChanged: app.setDataSaver,
        ),
        Text('${app.saved.length} stories saved for offline reading', style: const TextStyle(fontSize: 12, color: LP.muted)),
      ]),
    );
  }

  Future<void> _run(BuildContext context, Future<void> Function() f, String ok) async {
    try {
      await f();
      if (context.mounted) showSnack(context, ok);
    } catch (e) {
      if (context.mounted) showSnack(context, e.toString());
    }
  }

  Future<void> _addSource(BuildContext context) async {
    final name = TextEditingController();
    final address = TextEditingController();
    var kind = 'rss';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Add source'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'rss', label: Text('RSS feed')),
                ButtonSegment(value: 'facebook', label: Text('Facebook Page')),
              ],
              selected: {kind},
              onSelectionChanged: (v) => set(() => kind = v.first),
            ),
            const SizedBox(height: 12),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            TextField(
              controller: address,
              decoration: InputDecoration(labelText: kind == 'rss' ? 'Feed URL (https://…/feed)' : 'Page ID or username'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted && name.text.trim().isNotEmpty && address.text.trim().isNotEmpty) {
      await context.read<AppState>().addSource(name.text, kind, address.text);
    }
  }
}

class _Header extends StatelessWidget {
  final String text;
  const _Header(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );
}
