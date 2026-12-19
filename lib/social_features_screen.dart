import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Social/profile features based on the two user-supplied reference videos.
/// Wallet values remain CC, Diamonds and USD; this screen does not create a
/// second currency or perform unverified payment/exchange transactions.
class SocialFeaturesScreen extends StatelessWidget {
  const SocialFeaturesScreen({super.key});

  static const Color bg = Color(0xFF120B24);
  static const Color panel = Color(0xFF24143B);
  static const Color pink = Color(0xFFFF4FA3);

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Please sign in again.')));
    }
    final userRef = FirebaseFirestore.instance.collection('users').doc(uid);
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(title: const Text('Chippi Party Features'), backgroundColor: panel),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: userRef.snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? <String, dynamic>{};
          final name = (data['name'] ?? 'Chippi User').toString();
          final inviteCode = (data['userId'] ?? data['inviteCode'] ?? '').toString();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF6426A8), Color(0xFFB52F83)]),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('User ID: ${inviteCode.isEmpty ? 'Not assigned yet' : inviteCode}'),
                  const SizedBox(height: 12),
                  const Text('Gift Wall • Visitors • Invite • Grades • CP Space',
                      style: TextStyle(color: Colors.white70)),
                ]),
              ),
              const SizedBox(height: 18),
              const Text('PROFILE COLLECTIONS', style: TextStyle(color: pink, fontWeight: FontWeight.bold)),
              _tile(context, Icons.card_giftcard, 'Gift Wall', 'Gifts received and collection showcase',
                  'Gift Wall', 'giftWall', uid),
              _tile(context, Icons.directions_car, 'Vehicle Collection', 'Special vehicles and owned items',
                  'Vehicle Collection', 'vehicles', uid),
              _tile(context, Icons.visibility, 'Visit Me', 'People who viewed your profile',
                  'Visit Me', 'visitors', uid),
              _tile(context, Icons.history, 'My Visit', 'Profiles you have visited',
                  'My Visit', 'visits', uid),
              _tile(context, Icons.people_alt, 'Following & Followers', 'Your social connections',
                  'Following', 'following', uid),
              const SizedBox(height: 12),
              const Text('LEVEL & PRIVILEGES', style: TextStyle(color: pink, fontWeight: FontWeight.bold)),
              _tile(context, Icons.workspace_premium, 'Wealth Grade', 'Wealth level, progress and rewards',
                  'Wealth Grade', 'wealthMedals', uid),
              _tile(context, Icons.favorite, 'Charm Grade', 'Charm level, progress and rewards',
                  'Charm Grade', 'charmMedals', uid),
              _tile(context, Icons.military_tech, 'Medal & Level Marks', 'Commemorative medals and grade marks',
                  'Medal Collection', 'medals', uid),
              _tile(context, Icons.diamond, 'VIP / SVIP Privileges', 'Membership benefits and status',
                  'VIP Privileges', 'vipBenefits', uid),
              const SizedBox(height: 12),
              const Text('COMMUNITY', style: TextStyle(color: pink, fontWeight: FontWeight.bold)),
              _tile(context, Icons.favorite_border, 'CP Space', 'Couple relationship, room and privileges',
                  'CP Space', 'cp', uid),
              _tile(context, Icons.person_add_alt_1, 'Invite Friends', 'Referral code and invitation rewards',
                  'Invite Friends', 'inviteRewards', uid, inviteCode: inviteCode),
              _tile(context, Icons.account_balance_wallet, 'Recharge Center', 'CC recharge packages and recharge for others',
                  'Recharge Center', 'recharges', uid),
              _tile(context, Icons.swap_horiz, 'Diamond Exchange', 'View the platform exchange rules',
                  'Diamond Exchange', 'exchangeHistory', uid),
              _tile(context, Icons.support_agent, 'Online Service', 'Support and service requests',
                  'Online Service', 'supportTickets', uid),
              _tile(context, Icons.feedback_outlined, 'Feedback', 'Send app feedback',
                  'Feedback', 'feedback', uid),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, IconData icon, String title, String subtitle,
      String pageTitle, String collection, String uid, {String inviteCode = ''}) {
    return Card(
      color: const Color(0xFF302047),
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        leading: Icon(icon, color: pink),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => collection == 'following'
              ? SocialConnectionsPage(uid: uid)
              : FeatureCollectionPage(
                  title: pageTitle, collection: collection, uid: uid, inviteCode: inviteCode,
                ),
        )),
      ),
    );
  }
}

class FeatureCollectionPage extends StatelessWidget {
  const FeatureCollectionPage({
    super.key,
    required this.title,
    required this.collection,
    required this.uid,
    this.inviteCode = '',
  });

  final String title;
  final String collection;
  final String uid;
  final String inviteCode;

  static const Color panel = Color(0xFF24143B);
  static const Color pink = Color(0xFFFF4FA3);

  String get description {
    switch (collection) {
      case 'giftWall': return 'Gifts received will appear here after the gift ledger is connected.';
      case 'vehicles': return 'Your owned vehicle gifts and special effects will appear here.';
      case 'visitors': return 'Profile visits are listed here with visitor ID and visit time.';
      case 'visits': return 'Profiles you visit will be listed here.';
      case 'following': return 'Your followed users will appear here.';
      case 'wealthMedals': return 'Wealth level, experience progress and unlocked rewards.';
      case 'charmMedals': return 'Charm level, experience progress and unlocked rewards.';
      case 'medals': return 'Your commemorative medals, level marks and special badges.';
      case 'vipBenefits': return 'VIP and SVIP benefits are shown according to the membership assigned to your account.';
      case 'cp': return 'Your CP relationship, couple decorations and privileges.';
      case 'inviteRewards': return 'Invite code and referral reward history.';
      case 'recharges': return 'Recharge packages are paid in CC. Payment processing must be connected before real money can be accepted.';
      case 'exchangeHistory': return 'Chippi Party wallet remains CC, Diamonds and USD. No separate Crystal balance is created.';
      case 'supportTickets': return 'Online service conversations will appear here when the support channel is configured.';
      default: return 'Your submitted feedback will appear here.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseFirestore.instance.collection('users').doc(uid).collection(collection);
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: Text(title), backgroundColor: panel),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (collection == 'inviteRewards' && inviteCode.isNotEmpty)
            Card(
              color: panel,
              child: ListTile(
                title: const Text('Your Invite Code'),
                subtitle: SelectableText(inviteCode),
                trailing: IconButton(
                  icon: const Icon(Icons.copy, color: pink),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: inviteCode));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Invite code copied.')),
                      );
                    }
                  },
                ),
              ),
            ),
          if (collection == 'recharges')
            Card(
              color: panel,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Recharge package catalogue and “Recharge for others” are reserved for the approved CC pricing table and payment provider. No payment or balance change is performed on this screen yet.'),
              ),
            ),
          if (collection == 'exchangeHistory')
            Card(
              color: panel,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text('The reference video labels this as Crystal Exchange. In Chippi Party, the wallet is kept to CC, Diamonds and USD as already decided. Any exchange rate must be set in the official wallet rules before transactions are enabled.'),
              ),
            ),
          if (collection == 'cp')
            Card(
              color: panel,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text('CP pairing, invitation acceptance, unlinking and paid privileges require verified user-to-user consent and server-side rules.'),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(description, style: const TextStyle(color: Colors.white70)),
          ),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: ref.orderBy('createdAt', descending: true).limit(100).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Card(color: panel, child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('This collection is not available yet. It needs its Firestore rules and data service.'),
                ));
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: Padding(
                  padding: EdgeInsets.all(24), child: CircularProgressIndicator(),
                ));
              }
              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) {
                return Card(
                  color: panel,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text('No $title records yet.', style: const TextStyle(color: Colors.white70)),
                  ),
                );
              }
              return Column(children: docs.map((doc) {
                final data = doc.data();
                final label = (data['name'] ?? data['title'] ?? data['visitorName'] ??
                    data['userId'] ?? data['message'] ?? doc.id).toString();
                final detail = (data['description'] ?? data['text'] ?? data['createdAt'] ?? '').toString();
                return Card(
                  color: panel,
                  child: ListTile(
                    leading: const Icon(Icons.auto_awesome, color: pink),
                    title: Text(label),
                    subtitle: detail.isEmpty ? null : Text(detail),
                  ),
                );
              }).toList());
            },
          ),
        ],
      ),
    );
  }
}


class SocialConnectionsPage extends StatelessWidget {
  const SocialConnectionsPage({super.key, required this.uid});

  final String uid;
  static const Color _bg = Color(0xFF120B24);
  static const Color _panel = Color(0xFF24143B);
  static const Color _pink = Color(0xFFFF4FA3);

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          title: const Text('Following & Followers'),
          backgroundColor: _panel,
          bottom: const TabBar(
            indicatorColor: _pink,
            tabs: [
              Tab(icon: Icon(Icons.person_add_alt_1), text: 'Following'),
              Tab(icon: Icon(Icons.people_alt), text: 'Followers'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _ConnectionList(uid: uid, collection: 'following', emptyText: 'You are not following anyone yet.'),
            _ConnectionList(uid: uid, collection: 'followers', emptyText: 'You do not have followers yet.'),
          ],
        ),
      ),
    );
  }
}

class _ConnectionList extends StatelessWidget {
  const _ConnectionList({
    required this.uid,
    required this.collection,
    required this.emptyText,
  });

  final String uid;
  final String collection;
  final String emptyText;

  static const Color _panel = Color(0xFF24143B);
  static const Color _pink = Color(0xFFFF4FA3);

  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection(collection)
        .snapshots();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Could not load connections. Please try again.'),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(emptyText, textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70)),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final name = (data['name'] ?? data['displayName'] ?? 'Chippi User').toString();
            final userId = (data['userId'] ?? '').toString();
            final avatar = (data['avatarUrl'] ?? '').toString();
            final rawTime = data['createdAt'];
            final addedAt = rawTime is Timestamp ? rawTime.toDate() : null;
            return Card(
              color: _panel,
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF6426A8),
                  backgroundImage: avatar.startsWith('https://') ? NetworkImage(avatar) : null,
                  child: avatar.isEmpty ? const Icon(Icons.person, color: Colors.white) : null,
                ),
                title: Text(name),
                subtitle: Text([
                  if (userId.isNotEmpty) 'ID: $userId',
                  if (addedAt != null) 'Added: \${addedAt.toLocal()}',
                ].join(' • ')),
                trailing: const Icon(Icons.favorite, color: _pink),
              ),
            );
          },
        );
      },
    );
  }
}
