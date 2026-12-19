import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class GiftWallScreen extends StatelessWidget {
  const GiftWallScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text('Please sign in.')));
    final query = FirebaseFirestore.instance.collection('giftTransactions')
        .where('receiverUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true);
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('My Gift Wall'), backgroundColor: const Color(0xFF24143B)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Gift Wall is unavailable. Check the Firestore index if prompted.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No gifts received yet.', style: TextStyle(color: Colors.white70)));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final gift = docs[index].data();
              final created = gift['createdAt'];
              final time = created is Timestamp ? created.toDate().toLocal().toString().substring(0, 16) : 'Recently';
              return Card(
                color: const Color(0xFF302047),
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: Color(0xFF54258A), child: Icon(Icons.card_giftcard, color: Colors.pinkAccent)),
                  title: Text((gift['giftName'] ?? 'Gift').toString()),
                  subtitle: Text('From: ${gift['senderUid'] ?? 'User'} • $time'),
                  trailing: Text('${gift['price'] ?? 0} CC', style: const TextStyle(color: Colors.amber)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
