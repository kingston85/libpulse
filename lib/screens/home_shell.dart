import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import 'account_screen.dart';
import 'chats_screen.dart';
import 'discover_screen.dart';
import 'posts_screen.dart';
import 'trending_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pending = context.select<AppState, int>((s) => s.awaiting.length);
    const screens = [TrendingScreen(), DiscoverScreen(), ChatsScreen(), PostsScreen(), AccountScreen()];
    return Scaffold(
      body: IndexedStack(index: _tab, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.trending_up), label: 'Trending'),
          const NavigationDestination(icon: Icon(Icons.search), label: 'Discover'),
          const NavigationDestination(icon: Icon(Icons.forum_outlined), label: 'Chats'),
          NavigationDestination(
            icon: Badge(isLabelVisible: pending > 0, label: Text('$pending'), child: const Icon(Icons.edit_note)),
            label: 'Posts',
          ),
          const NavigationDestination(icon: Icon(Icons.person_outline), label: 'Account'),
        ],
      ),
    );
  }
}
