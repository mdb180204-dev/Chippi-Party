import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class VipScreen extends StatelessWidget {
  const VipScreen({super.key});

  static const List<Map<String, dynamic>> vipLevels = [
    {'level': 1, 'name': 'VIP 1', 'benefit': 'VIP Badge'},
    {'level': 2, 'name': 'VIP 2', 'benefit': 'Special Profile Frame'},
    {'level': 3, 'name': 'VIP 3', 'benefit': 'Exclusive Gifts'},
    {'level': 4, 'name': 'VIP 4', 'benefit': 'Premium Entry Effect'},
    {'level': 5, 'name': 'VIP 5', 'benefit': 'VIP Room Access'},
    {'level': 6, 'name': 'VIP 6', 'benefit': 'Exclusive Animation'},
    {'level': 7, 'name': 'VIP 7', 'benefit': 'Premium Badge'},
    {'level': 8, 'name': 'VIP 8', 'benefit': 'Special Entrance'},
    {'level': 9, 'name': 'VIP 9', 'benefit': 'Luxury Profile Frame'},
    {'level': 10, 'name': 'VIP 10', 'benefit': 'Royal VIP Status'},
  ];

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text('Please sign in.')));
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('Chippi Party VIP 👑'), backgroundColor: const Color(0xFF24143B)),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? <String, dynamic>{};
          final vip = (data['vipLevel'] as num?)?.toInt() ?? 0;
          final level = (data['level'] as num?)?.toInt() ?? 1;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Icon(Icons.workspace_premium, size: 80, color: Colors.amber),
              const Center(child: Text('VIP Membership', style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold, color: Colors.amber))),
              const SizedBox(height: 12),
              Card(color: const Color(0xFF302047), child: ListTile(
                title: Text(vip > 0 ? 'Your status: VIP $vip' : 'Your status: Normal'),
                subtitle: Text('User Level: $level • VIP is granted by the platform Owner.'),
                leading: const Icon(Icons.verified, color: Colors.amber),
              )),
              const SizedBox(height: 16),
              ...vipLevels.map((item) {
                final n = item['level'] as int;
                final active = vip >= n;
                return Card(
                  color: const Color(0xFF302047),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: Icon(Icons.diamond, color: active ? Colors.amber : Colors.white38, size: 28),
                    title: Text(item['name'] as String),
                    subtitle: Text(item['benefit'] as String),
                    trailing: Icon(active ? Icons.check_circle : Icons.lock_outline, color: active ? Colors.greenAccent : Colors.white38),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
