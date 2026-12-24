
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import 'audio_room.dart';
import 'wallet_screen.dart';
import 'profile_screen.dart';
import 'services/auth_service.dart';
import 'services/audio_room_service.dart';
import 'public_profile_screen.dart';
import 'social_screen.dart';
import 'ranking_screen.dart';
import 'events_screen.dart';
import 'gift_wall_screen.dart';
import 'support_screen.dart';
import 'store_screen.dart';
import 'backpack_screen.dart';
import 'referral_screen.dart';
import 'cp_space_screen.dart';
import 'widgets/colorful_public_id.dart';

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
          return const PlatformAccessGate();
        }

        return const GoogleLoginScreen();
      },
    );
  }
}

class PlatformAccessGate extends StatefulWidget {
  const PlatformAccessGate({super.key});

  @override
  State<PlatformAccessGate> createState() => _PlatformAccessGateState();
}

class _PlatformAccessGateState extends State<PlatformAccessGate> {
  late final Future<bool> _maintenanceFuture = _checkMaintenance();

  Future<bool> _checkMaintenance() async {
    try {
      final roleResult = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('getMyPlatformRole').call();
      final role = (roleResult.data as Map?)?['role']?.toString() ?? '';
      if (role == 'Owner') return false;

      final config = await FirebaseFirestore.instance
          .collection('platformConfig').doc('global').get();
      final settings = config.data()?['settings'];
      if (settings is! Map) return false;
      final maintenance = settings['maintenance'];
      return maintenance is Map && maintenance['enabled'] == true;
    } catch (_) {
      // A temporary configuration read failure must not lock users out.
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _maintenanceFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFF120B24),
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.data == true) {
          return const MaintenanceScreen();
        }
        return const MainNavigation();
      },
    );
  }
}

class MaintenanceScreen extends StatelessWidget {
  const MaintenanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            future: FirebaseFirestore.instance.collection('platformConfig').doc('global').get(),
            builder: (context, snapshot) {
              final settings = snapshot.data?.data()?['settings'];
              final maintenance = settings is Map ? settings['maintenance'] : null;
              final message = maintenance is Map
                  ? maintenance['message']?.toString()
                  : null;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.build_circle_outlined,
                      color: Colors.pinkAccent, size: 76),
                  const SizedBox(height: 20),
                  const Text('Chippi Party is under maintenance',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Text(
                    message?.isNotEmpty == true
                        ? message!
                        : 'We are making improvements. Please try again later.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              );
            },
          ),
        ),
      ),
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

  late final List<Widget> screens = [
    const HomeScreen(),
    const GameScreen(),
    const DiscoverScreen(),
    MessagesScreen(onExplore: () => setState(() => selectedIndex = 2)),
    const ProfileScreen(),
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
  static const Color panel = Color(0xFF24143B);
  static const Color card = Color(0xFF2D1948);
  static const Color pink = Color(0xFFFF4FA3);
  static const Color gold = Color(0xFFFFC45C);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        backgroundColor: const Color(0xFF120B24),
        titleSpacing: 18,
        title: Row(children: [
          Container(width: 38, height: 38,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(13),
              gradient: const LinearGradient(colors: [pink, Color(0xFF8C55FF)])),
            child: const Center(child: Text('CP', style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.w900)))),
          const SizedBox(width: 10),
          const Text('Chippi Party', style: TextStyle(fontWeight: FontWeight.w800)),
        ]),
        actions: [
          IconButton(tooltip: 'Wallet', onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const WalletScreen())),
            icon: const Icon(Icons.account_balance_wallet_outlined)),
          IconButton(tooltip: 'Notifications', onPressed: () {},
            icon: const Icon(Icons.notifications_none_rounded)),
          const SizedBox(width: 5),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
        Container(
          padding: const EdgeInsets.all(19),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(colors: [
              Color(0xFF7133B7), Color(0xFFB52F83), Color(0xFF38206F)],
              begin: Alignment.topLeft, end: Alignment.bottomRight),
            boxShadow: const [BoxShadow(color: Color(0x554F1A83), blurRadius: 22,
              offset: Offset(0, 9))]),
          child: Stack(children: [
            const Positioned(right: -8, top: 0,
              child: Icon(Icons.graphic_eq_rounded, size: 94, color: Color(0x33FFFFFF))),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: const Color(0x33FFFFFF),
                  borderRadius: BorderRadius.circular(30)),
                child: const Text('YOUR VOICE. YOUR PARTY.',
                  style: TextStyle(color: Colors.white, fontSize: 10,
                    fontWeight: FontWeight.w800, letterSpacing: 1.2))),
              const SizedBox(height: 12),
              const Text('Meet friends and\nshare the moment',
                style: TextStyle(color: Colors.white, fontSize: 25,
                  height: 1.12, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              const Text('Join a room, make new friends, and have fun.',
                style: TextStyle(color: Color(0xFFEEDFFF), fontSize: 12)),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: gold,
                  foregroundColor: const Color(0xFF32144F),
                  padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const AudioRoomScreen())),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
                label: const Text('Create Audio Room',
                  style: TextStyle(fontWeight: FontWeight.w800))),
            ]),
          ]),
        ),
        const SizedBox(height: 23),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Room Categories', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          TextButton(onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AudioRoomScreen())),
            child: const Text('View all')),
        ]),
        const SizedBox(height: 5),
        Row(children: [
          Expanded(child: _categoryCard(context, 'Boss Room',
            Icons.workspace_premium_rounded, gold, const Color(0xFF53351E))),
          const SizedBox(width: 9),
          Expanded(child: _categoryCard(context, 'Chippi Room',
            Icons.mic_rounded, pink, const Color(0xFF55234F))),
          const SizedBox(width: 9),
          Expanded(child: _categoryCard(context, 'Birthday Room',
            Icons.cake_rounded, const Color(0xFFB58CFF), const Color(0xFF39275E))),
        ]),
        const SizedBox(height: 22),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Popular Audio Rooms', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          TextButton(onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AudioRoomScreen())),
            child: const Text('See all')),
        ]),
        StreamBuilder<List<AudioRoomInfo>>(
          stream: AudioRoomService().watchActiveRooms(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return _emptyRooms('Live rooms are temporarily unavailable.');
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(padding: EdgeInsets.all(22),
                child: Center(child: CircularProgressIndicator()));
            }
            final rooms = snapshot.data ?? [];
            if (rooms.isEmpty) return _emptyRooms('No live rooms yet. Be the first to create one!');
            return Column(children: rooms.take(6).map((room) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(17),
                border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .48))),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
                leading: Container(width: 46, height: 46,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(colors: [Color(0xFF8C55FF), pink])),
                  child: const Icon(Icons.graphic_eq_rounded, color: Colors.white)),
                title: Text(room.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Padding(padding: const EdgeInsets.only(top: 5),
                  child: Text(room.hostName + ' • ' + room.seatCount.toString() +
                    ' seats\n' + room.category, maxLines: 2,
                    style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.4))),
                isThreeLine: true,
                trailing: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(color: const Color(0x33FF4FA3),
                    borderRadius: BorderRadius.circular(20)),
                  child: const Text('JOIN', style: TextStyle(color: Color(0xFFFF8CC3),
                    fontSize: 10, fontWeight: FontWeight.w900))),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomSeatsScreen(
                  seatCount: room.seatCount, channelName: room.channelName, roomId: room.id,
                  publicRoomId: room.publicRoomId,
                  isHost: room.hostUid == FirebaseAuth.instance.currentUser?.uid))),
              ),
            )).toList());
          },
        ),
        const SizedBox(height: 15),
        const Text('Explore Chippi Party', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 9),
        GridView.count(crossAxisCount: 2, shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 10,
          mainAxisSpacing: 10, childAspectRatio: 2.05, children: [
          _featureTile(context, 'Ranking', Icons.leaderboard_rounded, gold,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RankingScreen()))),
          _featureTile(context, 'Events & Rewards', Icons.celebration_rounded, pink,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EventsScreen()))),
          _featureTile(context, 'Invite Friends', Icons.group_add_rounded, pink,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReferralScreen()))),
          _featureTile(context, 'Backpack', Icons.backpack_rounded, gold,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BackpackScreen()))),
          _featureTile(context, 'Store', Icons.storefront_rounded, pink,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen()))),
          _featureTile(context, 'Support', Icons.support_agent_rounded, gold,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportScreen()))),
          _featureTile(context, 'Gift Wall', Icons.card_giftcard_rounded, pink,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GiftWallScreen()))),
          _featureTile(context, 'My Social', Icons.people_alt_rounded, gold,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SocialScreen()))),
        ]),
      ]),
    );
  }

  Widget _categoryCard(BuildContext context, String title, IconData icon,
      Color accent, Color background) {
    return InkWell(borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) =>
        AudioRoomScreen(initialCategory: title))),
      child: Container(padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 5),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withValues(alpha: .55))),
        child: Column(children: [
          Icon(icon, color: accent, size: 25),
          const SizedBox(height: 7),
          Text(title.replaceAll(' Room', ''), textAlign: TextAlign.center, maxLines: 1,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
        ])));
  }

  Widget _emptyRooms(String message) {
    return Container(width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .45))),
      child: Column(children: [
        const Icon(Icons.mic_none_rounded, color: pink, size: 30),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ]));
  }

  Widget _featureTile(BuildContext context, String title, IconData icon,
      Color accent, VoidCallback onTap) {
    return Material(color: panel, borderRadius: BorderRadius.circular(15),
      child: InkWell(borderRadius: BorderRadius.circular(15), onTap: onTap,
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(15),
            border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .38))),
          child: Row(children: [
            Icon(icon, color: accent, size: 23),
            const SizedBox(width: 9),
            Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
          ]))));
  }
}

class GameScreen extends StatelessWidget {
  const GameScreen({super.key});

  static const _bg = Color(0xFF120B24);
  static const _panel = Color(0xFF24143B);
  static const _card = Color(0xFF302047);
  static const _pink = Color(0xFFFF4FA3);
  static const _gold = Color(0xFFFFC45C);

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  Widget _tile(BuildContext context, String title, String subtitle,
      IconData icon, Color accent, VoidCallback onTap) {
    return Card(
      color: _card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        leading: Container(
          width: 48, height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: LinearGradient(colors: [accent.withValues(alpha: .9), _panel]),
          ),
          child: Icon(icon, color: Colors.white, size: 25),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _panel,
        title: const Text('Games & Fun', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                colors: [Color(0xFF6B35B2), Color(0xFFB52F83), Color(0xFF38206F)],
                begin: Alignment.topLeft, end: Alignment.bottomRight,
              ),
            ),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.celebration_rounded, size: 34, color: _gold),
              SizedBox(height: 12),
              Text('Play, Explore & Celebrate',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
              SizedBox(height: 6),
              Text('Discover events, rewards and community activities.',
                style: TextStyle(color: Color(0xFFEEDFFF), fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 20),
          const Text('Explore', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 9),
          _tile(context, 'Events & Rewards', 'Join published Chippi Party events',
            Icons.emoji_events_rounded, _gold, () => _open(context, const EventsScreen())),
          _tile(context, 'Ranking', 'Explore community rankings',
            Icons.leaderboard_rounded, _pink, () => _open(context, const RankingScreen())),
          _tile(context, 'Gift Store', 'Browse available gifts and items',
            Icons.card_giftcard_rounded, const Color(0xFFB58CFF), () => _open(context, const StoreScreen())),
          _tile(context, 'My Backpack', 'View items in your inventory',
            Icons.backpack_rounded, const Color(0xFF55C7D9), () => _open(context, const BackpackScreen())),
          _tile(context, 'CP Spaces', 'Explore published community spaces',
            Icons.auto_awesome_mosaic_rounded, const Color(0xFFFF8A65), () => _open(context, const CpSpaceScreen())),
          const SizedBox(height: 10),
          const Text('More games and interactive activities will appear here when they are ready.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 12)),
        ],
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
  static const _bg = Color(0xFF120B24);
  static const _panel = Color(0xFF24143B);
  static const _card = Color(0xFF302047);
  static const _pink = Color(0xFFFF4FA3);
  static const _gold = Color(0xFFFFC45C);
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _openProfile() {
    final id = controller.text.trim();
    if (id.isEmpty) return;
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => PublicProfileScreen(publicUserId: id),
    ));
  }

  void _joinRoom(AudioRoomInfo room) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => RoomSeatsScreen(
      seatCount: room.seatCount,
      channelName: room.channelName,
      roomId: room.id,
      publicRoomId: room.publicRoomId,
      isHost: room.hostUid == FirebaseAuth.instance.currentUser?.uid,
    )));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _panel,
        title: const Text('Discover', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Icon(Icons.explore_rounded, color: _pink),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(19),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                colors: [Color(0xFF7133B7), Color(0xFFB52F83), Color(0xFF38206F)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: const [
                BoxShadow(color: Color(0x554F1A83), blurRadius: 20, offset: Offset(0, 8)),
              ],
            ),
            child: Stack(
              children: [
                const Positioned(
                  right: 0,
                  top: 0,
                  child: Icon(Icons.travel_explore_rounded, size: 76, color: Color(0x33FFFFFF)),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('DISCOVER YOUR COMMUNITY',
                      style: TextStyle(color: Colors.white70, fontSize: 10,
                        fontWeight: FontWeight.w900, letterSpacing: 1.1)),
                    const SizedBox(height: 9),
                    const Text('Find friends.\nFind your voice.',
                      style: TextStyle(color: Colors.white, fontSize: 24,
                        height: 1.1, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 7),
                    const Text('Explore active audio rooms and connect with people.',
                      style: TextStyle(color: Color(0xFFEEDFFF), fontSize: 12)),
                    const SizedBox(height: 13),
                    Row(children: const [
                      Icon(Icons.mic_rounded, color: _gold, size: 16),
                      SizedBox(width: 6),
                      Text('Audio-first community', style: TextStyle(
                        color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                    ]),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 19),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .55)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: const [
                Icon(Icons.person_search_rounded, color: _pink, size: 21),
                SizedBox(width: 8),
                Text('Find a Friend', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 5),
              const Text('Search by a public Chippi Party User ID.',
                style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                textCapitalization: TextCapitalization.none,
                onSubmitted: (_) => _openProfile(),
                decoration: InputDecoration(
                  hintText: 'Enter User ID',
                  prefixIcon: const Icon(Icons.search_rounded, color: _pink),
                  suffixIcon: IconButton(
                    tooltip: 'Find profile',
                    onPressed: _openProfile,
                    icon: const Icon(Icons.arrow_forward_rounded, color: _gold),
                  ),
                  filled: true,
                  fillColor: _panel,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 23),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Live Audio Rooms',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0x33FF4FA3),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(children: [
                Icon(Icons.circle, color: _pink, size: 7),
                SizedBox(width: 5),
                Text('LIVE', style: TextStyle(color: Color(0xFFFF8CC3),
                  fontSize: 10, fontWeight: FontWeight.w900)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          StreamBuilder<List<AudioRoomInfo>>(
            stream: AudioRoomService().watchActiveRooms(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _discoverMessage(
                  'Live rooms are temporarily unavailable.',
                  Icons.wifi_off_rounded,
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(26),
                  child: Center(child: CircularProgressIndicator(color: _pink)),
                );
              }
              final rooms = snapshot.data ?? [];
              if (rooms.isEmpty) {
                return _discoverMessage(
                  'No live rooms right now. Create an audio room and invite your friends!',
                  Icons.mic_none_rounded,
                );
              }
              return Column(
                children: rooms.map((room) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: _card,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .5)),
                    boxShadow: const [
                      BoxShadow(color: Color(0x22100820), blurRadius: 10, offset: Offset(0, 4)),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(17),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(17),
                      onTap: () => _joinRoom(room),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          Container(
                            width: 49,
                            height: 49,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(15),
                              gradient: const LinearGradient(
                                colors: [Color(0xFF8C55FF), _pink],
                              ),
                            ),
                            child: const Icon(Icons.graphic_eq_rounded,
                              color: Colors.white, size: 25),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(room.title, maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                              const SizedBox(height: 4),
                              Text(room.hostName, maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 11)),
                              const SizedBox(height: 7),
                              Row(children: [
                                const Icon(Icons.mic_none_rounded, color: _pink, size: 13),
                                const SizedBox(width: 4),
                                Text(room.seatCount.toString() + ' seats',
                                  style: const TextStyle(color: Colors.white60, fontSize: 10)),
                                const SizedBox(width: 10),
                                Flexible(child: ColorfulPublicId(
                                  value: room.publicRoomId, fontSize: 10)),
                              ]),
                            ],
                          )),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                            decoration: BoxDecoration(
                              color: _pink,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text('JOIN', style: TextStyle(
                              color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                          ),
                        ]),
                      ),
                    ),
                  ),
                )).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _discoverMessage(String message, IconData icon) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .45)),
      ),
      child: Column(children: [
        Icon(icon, color: _pink, size: 34),
        const SizedBox(height: 9),
        Text(message, textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4)),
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
  final VoidCallback onExplore;
  const MessagesScreen({super.key, required this.onExplore});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Messages', style: TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 86, height: 86,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(colors: [Color(0xFF8C55FF), Color(0xFFFF4FA3)]),
                  boxShadow: const [BoxShadow(color: Color(0x553F1A70), blurRadius: 22)],
                ),
                child: const Icon(Icons.forum_rounded, size: 40, color: Colors.white),
              ),
              const SizedBox(height: 18),
              const Text('Your conversations will appear here',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text(
                'Find a friend in Discover to view their profile. Direct messaging will be enabled when its private chat service and access rules are ready.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, height: 1.45),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF4FA3),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                ),
                onPressed: onExplore,
                icon: const Icon(Icons.explore_rounded),
                label: const Text('Explore people'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}



