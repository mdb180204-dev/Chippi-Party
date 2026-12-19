import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class StoreScreen extends StatelessWidget {
  const StoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final query = FirebaseFirestore.instance.collection('storeCatalog').where('isAvailable', isEqualTo: true);
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('Chippi Party Store'), backgroundColor: const Color(0xFF24143B)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Store catalog is unavailable.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('Store items will appear here when published by the Owner.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)));
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: .85, crossAxisSpacing: 12, mainAxisSpacing: 12),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final item = docs[index].data();
              return Card(
                color: const Color(0xFF302047),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.redeem, size: 44, color: Colors.pinkAccent),
                    const SizedBox(height: 8),
                    Text((item['name'] ?? 'Item').toString(), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text((item['description'] ?? '').toString(), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                    const SizedBox(height: 8),
                    Text('${item['priceCC'] ?? 0} CC', style: const TextStyle(color: Colors.amber)),
                    const Text('Purchases activate after Owner payment setup', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 10)),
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
