import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'wallet_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int selectedIndex = 0;

  static const List<Widget> pages = [
    HomeScreen(),
    _ComingSoonScreen(
      title: 'Games are coming soon',
      subtitle: 'Game features will be added after the core app is complete.',
      icon: Icons.sports_esports,
    ),
    _ComingSoonScreen(
      title: 'Discover',
      subtitle: 'Explore rooms, creators and community highlights here.',
      icon: Icons.explore,
    ),
    _ComingSoonScreen(
      title: 'Messages',
      subtitle: 'Your private conversations will appear here.',
      icon: Icons.chat_bubble_outline,
    ),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => setState(() => selectedIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.mic), label: 'Room'),
          NavigationDestination(icon: Icon(Icons.sports_esports), label: 'Game'),
          NavigationDestination(icon: Icon(Icons.explore), label: 'Discover'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), label: 'Message'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Me'),
        ],
      ),
    );
  }
}

class _ComingSoonScreen extends StatelessWidget {
  const _ComingSoonScreen({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF120B24),
        appBar: AppBar(
          title: const Text('Chippi Party'),
          backgroundColor: const Color(0xFF24143B),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 58, color: Colors.pinkAccent),
                const SizedBox(height: 18),
                Text(title, textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(subtitle, textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ),
      );
}
