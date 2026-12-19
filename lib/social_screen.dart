import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'social_service.dart';

class SocialScreen extends StatelessWidget {
  const SocialScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text('Please sign in.')));
    final db = FirebaseFirestore.instance;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFF120B24),
        appBar: AppBar(
          title: const Text('My Social'),
          backgroundColor: const Color(0xFF24143B),
          bottom: const TabBar(tabs: [
            Tab(text: 'Visitors'),
            Tab(text: 'Followers'),
            Tab(text: 'Following'),
          ]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: Colors.pinkAccent,
          onPressed: () => _followDialog(context),
          icon: const Icon(Icons.person_add),
          label: const Text('Follow by ID'),
        ),
        body: TabBarView(children: [
          _peopleList(db.collection('profileVisitors').doc(uid).collection('visits').orderBy('visitedAt', descending: true)),
          _peopleList(db.collection('follows').doc(uid).collection('followers').orderBy('createdAt', descending: true)),
          _peopleList(db.collection('follows').doc(uid).collection('following').orderBy('createdAt', descending: true)),
        ]),
      ),
    );
  }

  Future<void> _followDialog(BuildContext context) async {
    final controller = TextEditingController();
    await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF24143B),
      title: const Text('Follow User'),
      content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'User ID')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton(onPressed: () async {
          final id = controller.text.trim();
          if (id.isEmpty) return;
          try {
            await SocialService().follow(id);
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Following user.')));
          } catch (e) {
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not follow: $e')));
          }
        }, child: const Text('Follow')),
      ],
    ));
    controller.dispose();
  }

  Widget _peopleList(Query<Map<String, dynamic>> query) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Could not load this list.'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('No activity yet.', style: TextStyle(color: Colors.white70)));
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const Divider(color: Colors.white12),
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final name = (data['visitorName'] ?? data['name'] ?? 'Chippi Party User').toString();
            final publicId = (data['visitorUserId'] ?? data['publicId'] ?? '').toString();
            final timestamp = data['visitedAt'] ?? data['createdAt'];
            final time = timestamp is Timestamp ? timestamp.toDate().toLocal().toString().substring(0, 16) : 'Time unavailable';
            final image = data['visitorImageBase64'];
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: const Color(0xFF54258A),
                backgroundImage: image is String && image.isNotEmpty
                    ? MemoryImage(base64Decode(image))
                    : null,
                child: image is String && image.isNotEmpty
                    ? null
                    : const Icon(Icons.person, color: Colors.white),
              ),
              title: Text(name),
              subtitle: Text(publicId.isEmpty ? time : 'ID: $publicId • $time', style: const TextStyle(color: Colors.white60)),
            );
          },
        );
      },
    );
  }
}
