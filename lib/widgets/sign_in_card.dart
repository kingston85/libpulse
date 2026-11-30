import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import 'common.dart';

/// Shown where chats or stories need an account.
class SignInCard extends StatefulWidget {
  final String why;
  const SignInCard({super.key, required this.why});

  @override
  State<SignInCard> createState() => _SignInCardState();
}

class _SignInCardState extends State<SignInCard> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _name = TextEditingController();
  bool _create = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _go(Future<void> Function() f) async {
    setState(() => _busy = true);
    setState(() => _error = null);
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return ListView(padding: const EdgeInsets.all(24), children: [
      const Icon(Icons.forum_outlined, size: 48, color: LP.red),
      const SizedBox(height: 12),
      Text(widget.why, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
      const SizedBox(height: 20),
      FilledButton.icon(
        // Reuse the Facebook connection if there is one; show any Firebase error here.
        onPressed: _busy
            ? null
            : () => _go(() async {
                  if (!app.facebook.isConnected) await app.facebook.connect();
                  await app.social.signInWithFacebookToken(app.facebook.userToken!);
                }),
        icon: const Icon(Icons.facebook),
        label: const Text('Continue with Facebook'),
      ),
      if (_error != null)
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFFEF3F2), borderRadius: BorderRadius.circular(10)),
          child: Text(_error!, style: const TextStyle(color: LP.hot, fontSize: 13)),
        ),
      const SizedBox(height: 20),
      const Row(children: [Expanded(child: Divider()), Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('or email', style: TextStyle(color: LP.muted))), Expanded(child: Divider())]),
      const SizedBox(height: 12),
      if (_create) TextField(controller: _name, decoration: const InputDecoration(labelText: 'Your name')),
      TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
      TextField(controller: _pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password (6+ characters)')),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: _busy
            ? null
            : () => _go(() => app.social.signInWithEmail(_email.text.trim(), _pass.text, name: _name.text, create: _create)),
        child: Text(_create ? 'Create account' : 'Sign in'),
      ),
      TextButton(
        onPressed: () => setState(() => _create = !_create),
        child: Text(_create ? 'I already have an account' : 'New here? Create an account'),
      ),
    ]);
  }
}
