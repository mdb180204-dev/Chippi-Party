import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class BackpackScreen extends StatelessWidget {
  const BackpackScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text('Please sign in.')));
    final query = FirebaseFirestore.instance.collection('userInventory').doc(uid).collection('items');
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('Store & Backpack'), backgroundColor: const Color(0xFF24143B)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.orderBy('acquiredAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Backpack is unavailable.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('Your backpack is empty. Items will appear here after verified purchases.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final item = docs[index].data();
              return Card(
                color: const Color(0xFF302047),
                child: ListTile(
                  leading: const Icon(Icons.redeem, color: Colors.amber, size: 30),
                  title: Text((item['name'] ?? 'Item').toString()),
                  subtitle: Text((item['description'] ?? 'Chippi Party item').toString()),
                  trailing: Text('x${item['quantity'] ?? 1}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
