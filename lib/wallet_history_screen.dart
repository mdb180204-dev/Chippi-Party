import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class WalletHistoryScreen extends StatelessWidget {
  const WalletHistoryScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text('Please sign in.')));
    final query = FirebaseFirestore.instance.collection('walletTransactions')
        .where('uid', isEqualTo: uid).orderBy('createdAt', descending: true).limit(100);
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('Wallet History'), backgroundColor: const Color(0xFF24143B)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Wallet history unavailable.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No wallet transactions yet.', style: TextStyle(color: Colors.white70)));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final d = docs[index].data();
              final date = d['createdAt'];
              final when = date is Timestamp ? date.toDate().toLocal().toString().substring(0, 16) : 'Pending';
              final amount = (d['amountCC'] as num?)?.toInt();
              final diamonds = (d['amountDiamonds'] as num?)?.toInt();
              final crystals = (d['amountCrystals'] as num?)?.toInt();
              return Card(
                color: const Color(0xFF302047),
                child: ListTile(
                  leading: Icon(
                    (amount ?? 0) < 0 ? Icons.call_made : Icons.call_received,
                    color: (amount ?? 0) < 0 ? Colors.orangeAccent : Colors.greenAccent,
                  ),
                  title: Text((d['type'] ?? 'Transaction').toString().replaceAll('_', ' ')),
                  subtitle: Text(when),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    if (amount != null) Text('${amount > 0 ? '+' : ''}$amount CC', style: const TextStyle(color: Colors.amber)),
                    if (diamonds != null) Text('${diamonds > 0 ? '+' : ''}$diamonds Diamonds', style: const TextStyle(color: Colors.lightBlueAccent)),
                    if (crystals != null) Text('${crystals > 0 ? '+' : ''}$crystals Crystals', style: const TextStyle(color: Colors.greenAccent)),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
