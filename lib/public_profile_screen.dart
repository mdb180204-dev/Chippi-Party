import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'social_service.dart';
import 'widgets/colorful_public_id.dart';

class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({super.key, required this.publicUserId});
  final String publicUserId;

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  late final Future<DocumentSnapshot<Map<String, dynamic>>> _profile;
  bool _following = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _profile = _loadProfile();
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _loadProfile() async {
    final id = widget.publicUserId.trim();
    if (id.runes.isEmpty || id.runes.length > 32 ||
        !RegExp(r'^[\p{L}\p{N}\p{M} _.-]+
      throw const FormatException('Invalid User ID.');
    }
    final registry = await FirebaseFirestore.instance.collection('userIds').doc(id).get();
    if (!registry.exists || registry.data()?['retired'] == true ||
        registry.data()?['uid'] is! String ||
        (registry.data()?['uid'] as String).isEmpty) {
      throw StateError('User ID not found.');
    }
    final targetUid = registry.data()!['uid'] as String;
    if (targetUid == FirebaseAuth.instance.currentUser?.uid) {
      throw StateError('This is your own profile.');
    }
    await SocialService().recordVisit(id);
    final followingRef = FirebaseFirestore.instance.collection('follows')
        .doc(FirebaseAuth.instance.currentUser!.uid).collection('following').doc(targetUid);
    _following = (await followingRef.get()).exists;
    return FirebaseFirestore.instance.collection('users').doc(targetUid).get();
  }

  Future<void> _toggleFollow(String id) async {
    setState(() => _busy = true);
    try {
      if (_following) {
        await SocialService().unfollow(id);
      } else {
        await SocialService().follow(id);
      }
      if (mounted) setState(() => _following = !_following);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Action failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('User Profile'), backgroundColor: const Color(0xFF24143B)),
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: _profile,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text(snapshot.error.toString(), textAlign: TextAlign.center));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final data = snapshot.data!.data() ?? {};
          final name = (data['name'] ?? 'Chippi Party User').toString();
          return ListView(padding: const EdgeInsets.all(22), children: [
            const SizedBox(height: 25),
            const CircleAvatar(radius: 48, child: Icon(Icons.person, size: 50)),
            const SizedBox(height: 14),
            Center(child: Text(name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold))),
            const SizedBox(height: 8),
            Center(child: ColorfulPublicId(value: widget.publicUserId, fontSize: 14)),
            const SizedBox(height: 12),
            Center(child: Text((data['country'] ?? '').toString(), style: const TextStyle(color: Colors.white70))),
            const SizedBox(height: 22),
            Row(children: [
              Expanded(child: _stat('Followers', data['followerCount'] ?? 0)),
              const SizedBox(width: 10),
              Expanded(child: _stat('Following', data['followingCount'] ?? 0)),
            ]),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _busy ? null : () => _toggleFollow(widget.publicUserId),
              icon: Icon(_following ? Icons.person_remove : Icons.person_add),
              label: Text(_busy ? 'Please wait...' : (_following ? 'Unfollow' : 'Follow')),
            ),
          ]);
        },
      ),
    );
  }

  Widget _stat(String label, dynamic value) => Card(
    color: const Color(0xFF302047),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Text(value.toString(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(color: Colors.white70)),
      ]),
    ),
  );
}
, unicode: true).hasMatch(id) ||
        id.contains('/') || id.contains(String.fromCharCode(92))) {
      throw const FormatException('Invalid User ID.');
    }
    final registry = await FirebaseFirestore.instance.collection('userIds').doc(id).get();
    if (!registry.exists || registry.data()?['uid'] is! String) {
      throw StateError('User ID not found.');
    }
    final targetUid = registry.data()!['uid'] as String;
    if (targetUid == FirebaseAuth.instance.currentUser?.uid) {
      throw StateError('This is your own profile.');
    }
    await SocialService().recordVisit(id);
    final followingRef = FirebaseFirestore.instance.collection('follows')
        .doc(FirebaseAuth.instance.currentUser!.uid).collection('following').doc(targetUid);
    _following = (await followingRef.get()).exists;
    return FirebaseFirestore.instance.collection('users').doc(targetUid).get();
  }

  Future<void> _toggleFollow(String id) async {
    setState(() => _busy = true);
    try {
      if (_following) {
        await SocialService().unfollow(id);
      } else {
        await SocialService().follow(id);
      }
      if (mounted) setState(() => _following = !_following);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Action failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('User Profile'), backgroundColor: const Color(0xFF24143B)),
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: _profile,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text(snapshot.error.toString(), textAlign: TextAlign.center));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final data = snapshot.data!.data() ?? {};
          final name = (data['name'] ?? 'Chippi Party User').toString();
          return ListView(padding: const EdgeInsets.all(22), children: [
            const SizedBox(height: 25),
            const CircleAvatar(radius: 48, child: Icon(Icons.person, size: 50)),
            const SizedBox(height: 14),
            Center(child: Text(name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold))),
            const SizedBox(height: 8),
            Center(child: ColorfulPublicId(value: widget.publicUserId, fontSize: 14)),
            const SizedBox(height: 12),
            Center(child: Text((data['country'] ?? '').toString(), style: const TextStyle(color: Colors.white70))),
            const SizedBox(height: 22),
            Row(children: [
              Expanded(child: _stat('Followers', data['followerCount'] ?? 0)),
              const SizedBox(width: 10),
              Expanded(child: _stat('Following', data['followingCount'] ?? 0)),
            ]),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _busy ? null : () => _toggleFollow(widget.publicUserId),
              icon: Icon(_following ? Icons.person_remove : Icons.person_add),
              label: Text(_busy ? 'Please wait...' : (_following ? 'Unfollow' : 'Follow')),
            ),
          ]);
        },
      ),
    );
  }

  Widget _stat(String label, dynamic value) => Card(
    color: const Color(0xFF302047),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Text(value.toString(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(color: Colors.white70)),
      ]),
    ),
  );
}
