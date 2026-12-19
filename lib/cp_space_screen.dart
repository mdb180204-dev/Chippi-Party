import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class CpSpaceScreen extends StatelessWidget {
  const CpSpaceScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text('Please sign in.')));
    final spaces = FirebaseFirestore.instance.collection('cpSpaces');
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('CP Space'), backgroundColor: const Color(0xFF24143B)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: spaces.where('isPublished', isEqualTo: true).orderBy('createdAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('CP Space is unavailable.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No community posts yet.', style: TextStyle(color: Colors.white70)));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final p = docs[index].data();
              return Card(
                color: const Color(0xFF302047),
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.forum)),
                  title: Text((p['title'] ?? 'CP Space').toString()),
                  subtitle: Text((p['body'] ?? '').toString()),
                  trailing: const Icon(Icons.chevron_right),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
