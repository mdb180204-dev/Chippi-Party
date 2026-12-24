
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import 'audio_room.dart';
import 'gift_screen.dart';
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

