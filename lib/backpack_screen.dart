import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class BackpackScreen extends StatelessWidget {
  const BackpackScreen({super.key});

  Future<void> _equip(BuildContext context, String itemId) async {
    try {
      await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('equipInventoryReward').call({'itemId': itemId});
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Item equipped successfully.')),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Could not equip this item.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not equip this item. Please try again.')),
        );
      }
    }
  }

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
              final doc = docs[index];
              final item = doc.data();
              final type = (item['type'] ?? '').toString();
              final canEquip = type == 'frame' || type == 'entry';
              return Card(
                color: const Color(0xFF302047),
                child: ListTile(
                  leading: Icon(type == 'frame' ? Icons.account_circle : type == 'entry' ? Icons.auto_awesome : Icons.redeem,
                    color: Colors.amber, size: 30),
                  title: Text((item['name'] ?? 'Item').toString()),
                  subtitle: Text((item['description'] ?? 'Chippi Party item').toString()),
                  trailing: canEquip
                      ? TextButton(onPressed: () => _equip(context, doc.id), child: const Text('Equip'))
                      : Text('x${item['quantity'] ?? 1}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
