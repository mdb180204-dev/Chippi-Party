
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'audio_room.dart';
import 'gift_screen.dart';
import 'wallet_screen.dart';
import 'profile_screen.dart';
import 'services/auth_service.dart';
import 'services/identity_service.dart';
import 'services/audio_room_service.dart';
import 'public_profile_screen.dart';
import 'social_screen.dart';
import 'ranking_screen.dart';
import 'events_screen.dart';
import 'gift_wall_screen.dart';
import 'support_screen.dart';
import 'cp_space_screen.dart';
import 'store_screen.dart';
import 'community_rules_screen.dart';
import 'backpack_screen.dart';
import 'referral_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp();

  runApp(const ChippiPartyApp());
}

class ChippiPartyApp extends StatelessWidget {
  const ChippiPartyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Chippi Party',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF120B24),
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.purple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  Future<Map<String, dynamic>> _loadAccountStatus(String uid) async {
    // Allocate the public 7-digit ID as soon as authentication succeeds,
    // before the user enters the app; this must not depend on profile creation.
    final userId = await IdentityService().ensureUserId();
    // Read only the signed-in user's own status records. No Cloud Function
    // deployment or Blaze billing is required for this login check.
    final firestore = FirebaseFirestore.instance;
    final results = await Future.wait([
      firestore.collection('accountBans').doc(uid).get(),
      firestore.collection('platformRoles').doc(uid).get(),
    ]);
    final ban = results[0].data() ?? <String, dynamic>{};
    final roleData = results[1].data() ?? <String, dynamic>{};
    final role = roleData['role'] as String? ?? 'User';
    return {
      'userId': userId,
      'banned': ban['active'] == true,
      'reason': ban['active'] == true ? (ban['reason'] as String? ?? '') : '',
      'role': role,
      'parentUid': roleData['parentUid'] as String? ?? '',
    };
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasData) {
          return FutureBuilder<Map<String, dynamic>>(
            future: _loadAccountStatus(snapshot.data!.uid),
            builder: (context, status) {
              if (status.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  backgroundColor: Color(0xFF120B24),
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              if (status.hasError) {
                return Scaffold(
                  backgroundColor: const Color(0xFF120B24),
                  body: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off, color: Colors.orangeAccent, size: 52),
                          const SizedBox(height: 16),
                          const Text(
                            'Unable to verify account status.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Check your internet connection, then sign out and sign in again.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          SelectableText(
                            status.error.toString(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: () => FirebaseAuth.instance.signOut(),
                            child: const Text('Sign out and retry'),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }
              if (status.data?['banned'] == true) {
                final reason = status.data?['reason'] as String? ?? '';
                return Scaffold(
                  backgroundColor: const Color(0xFF120B24),
                  body: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.block, color: Colors.redAccent, size: 56),
                          const SizedBox(height: 16),
                          const Text(
                            'Account restricted',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                          ),
                          if (reason.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(reason, textAlign: TextAlign.center),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: () => FirebaseAuth.instance.signOut(),
                            child: const Text('Sign out'),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }
              return const MainNavigation();
            },
          );
        }

        return const GoogleLoginScreen();
      },
    );
  }
}

class GoogleLoginScreen extends StatefulWidget {
  const GoogleLoginScreen({super.key});

  @override
  State<GoogleLoginScreen> createState() => _GoogleLoginScreenState();
}

class _GoogleLoginScreenState extends State<GoogleLoginScreen> {
  bool loading = false;
  String? errorMessage;

  Future<void> _signIn() async {
    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      final result = await AuthService().signInWithGoogle();

      if (result == null && mounted) {
        setState(() {
          errorMessage = 'Login was cancelled.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          errorMessage = e.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.mic,
                size: 85,
                color: Colors.purpleAccent,
              ),
              const SizedBox(height: 20),
              const Text(
                'Chippi Party 💜',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              const Text('Login with your Google Account'),
              const SizedBox(height: 25),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: loading ? null : _signIn,
                  icon: const Icon(Icons.login),
                  label: Text(
                    loading ? 'Please wait...' : 'Continue with Google',
                  ),
                ),
              ),
              if (loading) ...[
                const SizedBox(height: 20),
                const CircularProgressIndicator(),
              ],
              if (errorMessage != null) ...[
                const SizedBox(height: 15),
                Text(
                  errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int selectedIndex = 0;

  final List<Widget> screens = const [
    HomeScreen(),
    GameScreen(),
    DiscoverScreen(),
    MessagesScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: screens[selectedIndex],
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF24143B),
        indicatorColor: Colors.purple,
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home),
            label: 'Room',
          ),
          NavigationDestination(
            icon: Icon(Icons.sports_esports),
            label: 'Game',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore),
            label: 'Discover',
          ),
          NavigationDestination(
            icon: Icon(Icons.message),
            label: 'Message',
          ),
          NavigationDestination(
            icon: Icon(Icons.person),
            label: 'Me',
          ),
        ],
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const Color _panel = Color(0xFF24143B);
  static const Color _card = Color(0xFF2D1948);
  static const Color _pink = Color(0xFFFF4FA3);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        backgroundColor: _panel,
        title: const Text('Chippi Party 💜',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'Wallet',
            icon: const Icon(Icons.account_balance_wallet_outlined),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const WalletScreen())),
          ),
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_none),
            onPressed: () {},
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6426A8), Color(0xFFB52F83), Color(0xFF3B1D70)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [BoxShadow(color: Color(0x554F1A83), blurRadius: 18)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('YOUR VOICE. YOUR PARTY.',
                    style: TextStyle(color: Colors.white70, letterSpacing: 1.2, fontSize: 11)),
                const SizedBox(height: 8),
                const Text('Meet friends\nand share the moment',
                    style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.bold)),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFFC45C),
                      foregroundColor: const Color(0xFF32144F),
                    ),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const AudioRoomScreen())),
                    icon: const Icon(Icons.mic),
                    label: const Text('Create Audio Room'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text('Room Categories',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _roomCategoryChip(context, 'Boss Room', Icons.workspace_premium,
                    const Color(0xFFFFC45C)),
                const SizedBox(width: 10),
                _roomCategoryChip(context, 'Chippi Room', Icons.mic,
                    const Color(0xFFFF4FA3)),
                const SizedBox(width: 10),
                _roomCategoryChip(context, 'Birthday Room', Icons.cake,
                    const Color(0xFFB58CFF)),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Popular Audio Rooms',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              TextButton(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AudioRoomScreen())),
                child: const Text('See all'),
              ),
            ],
          ),
          StreamBuilder<List<AudioRoomInfo>>(
            stream: AudioRoomService().watchActiveRooms(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Card(
                  color: _card,
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Live rooms are temporarily unavailable.'),
                  ),
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(18),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final rooms = snapshot.data ?? [];
                            const categories = ['Boss Room', 'Chippi Room', 'Birthday Room'];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: categories.map((category) {
                  final categoryRooms = rooms.where((room) => room.category == category).take(5).toList();
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
                      child: Text(category, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _pink)),
                    ),
                    if (categoryRooms.isEmpty)
                      Card(
                        color: _card,
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFF4A2674),
                            child: Icon(Icons.add, color: _pink),
                          ),
                          title: const Text('No rooms yet'),
                          subtitle: Text('Create the first $category'),
                          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                          onTap: () => Navigator.push(context,
                            MaterialPageRoute(builder: (_) => AudioRoomScreen(initialCategory: category))),
                        ),
                      ),
                    ...categoryRooms.map((room) => Card(
                      color: _card,
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFF4A2674),
                          child: Icon(Icons.mic, color: _pink),
                        ),
                        title: Text(room.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${room.hostName} • Room ID: ${room.publicRoomId} • ${room.seatCount} seats'),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => RoomSeatsScreen(
                            seatCount: room.seatCount,
                            channelName: room.channelName,
                            roomId: room.id,
                            publicRoomId: room.publicRoomId,
                            isHost: room.hostUid == FirebaseAuth.instance.currentUser?.uid,
                          ))),
                      ),
                    )),
                  ]);
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _featureTile(context, 'Ranking', Icons.leaderboard,
                const Color(0xFFFFC45C), () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const RankingScreen())))),
              const SizedBox(width: 10),
              Expanded(child: _featureTile(context, 'Events & Rewards', Icons.celebration,
                _pink, () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const EventsScreen())))),
            ],
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _featureTile(context, 'Invite Friends', Icons.group_add, _pink, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReferralScreen())))),
            const SizedBox(width: 10),
            Expanded(child: _featureTile(context, 'Backpack', Icons.backpack, const Color(0xFFFFC45C), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BackpackScreen())))),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _featureTile(context, 'Community Rules', Icons.gavel, _pink, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CommunityRulesScreen())))),
            const SizedBox(width: 10),
            Expanded(child: _featureTile(context, 'Support', Icons.support_agent, const Color(0xFFFFC45C), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportScreen())))),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _featureTile(context, 'Store', Icons.store, _pink, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen())))),
            const SizedBox(width: 10),
            Expanded(child: _featureTile(context, 'CP Space', Icons.forum, const Color(0xFFFFC45C), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CpSpaceScreen())))),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _featureTile(context, 'Gift Wall', Icons.card_giftcard, _pink, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GiftWallScreen())))),
            const SizedBox(width: 10),
            Expanded(child: _featureTile(context, 'My Social', Icons.people, const Color(0xFFFFC45C), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SocialScreen())))),
          ]),
          const SizedBox(height: 18),
          const Text('Explore Chippi Party',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _featureTile(context, 'Send Gifts', Icons.card_giftcard,
                  _pink, () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const GiftScreen())))),
              const SizedBox(width: 10),
              Expanded(child: _featureTile(context, 'My Wallet', Icons.diamond,
                  const Color(0xFFFFC45C), () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const WalletScreen())))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _roomCategoryChip(BuildContext context, String category,
      IconData icon, Color accent) {
    return ActionChip(
      avatar: Icon(icon, color: accent, size: 19),
      label: Text(category),
      backgroundColor: _panel,
      side: BorderSide(color: accent.withValues(alpha: 0.65)),
      labelStyle: const TextStyle(fontWeight: FontWeight.w600),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AudioRoomScreen(initialCategory: category),
        ),
      ),
    );
  }

  Widget _featureTile(BuildContext context, String title, IconData icon,
      Color accent, VoidCallback onTap) {
    return Card(
      color: _panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
          child: Column(children: [
            Icon(icon, color: accent, size: 30),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

class GameScreen extends StatelessWidget {
  const GameScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Games')),
      body: const Center(
        child: Text('Games are coming soon',
            style: TextStyle(fontSize: 18, color: Colors.white70)),
      ),
    );
  }
}

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});
  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final controller = TextEditingController();

  @override
  void dispose() { controller.dispose(); super.dispose(); }

  void _openProfile() {
    final id = controller.text.trim();
    if (id.isEmpty) return;
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => PublicProfileScreen(publicUserId: id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('Discover'), backgroundColor: const Color(0xFF24143B)),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        const Text('Find Chippi Party Users', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(
          controller: controller,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: 'Enter User ID',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: _openProfile),
            filled: true,
            fillColor: const Color(0xFF302047),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onSubmitted: (_) => _openProfile(),
        ),
        const SizedBox(height: 20),
        const Text('Explore Audio Rooms', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Card(color: Color(0xFF302047), child: ListTile(
          leading: Icon(Icons.mic, color: Colors.pinkAccent),
          title: Text('Discover active voice rooms'),
          subtitle: Text('Join conversations and meet people.'),
        )),
      ]),
    );
  }
}

class LiveScreen extends StatelessWidget {
  const LiveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Audio Live Rooms')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.mic,
              size: 70,
              color: Colors.purpleAccent,
            ),
            const SizedBox(height: 15),
            const Text(
              'Choose Your Audio Room',
              style: TextStyle(fontSize: 20),
            ),
            const SizedBox(height: 20),
            const Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                Chip(label: Text('3 Seats')),
                Chip(label: Text('5 Seats')),
                Chip(label: Text('10 Seats')),
                Chip(label: Text('16 Seats')),
                Chip(label: Text('20 Seats')),
                Chip(label: Text('30 Seats')),
              ],
            ),
            const SizedBox(height: 15),
            ElevatedButton.icon(
              icon: const Icon(Icons.mic),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AudioRoomScreen(),
                  ),
                );
              },
              label: const Text('Create Audio Room'),
            ),
          ],
        ),
      ),
    );
  }
}

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: const Center(
        child: Text('Your messages will appear here'),
      ),
    );
  }
}

