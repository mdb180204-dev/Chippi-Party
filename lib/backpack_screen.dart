import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class BackpackScreen extends StatelessWidget {
  const BackpackScreen({super.key});
  static const _bg = Color(0xFF120B24);
  static const _panel = Color(0xFF24143B);
  static const _card = Color(0xFF302047);
  static const _pink = Color(0xFFFF4FA3);
  static const _gold = Color(0xFFFFC45C);

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text('Please sign in.')));
    final query = FirebaseFirestore.instance.collection('userInventory').doc(uid).collection('items');

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(title: const Text('My Backpack', style: TextStyle(fontWeight: FontWeight.w800)), backgroundColor: _panel),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.orderBy('acquiredAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Backpack is unavailable.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          final totalItems = docs.fold<int>(0, (sum, doc) {
            final quantity = doc.data()['quantity'];
            return sum + (quantity is num ? quantity.toInt() : 1);
          });
          return CustomScrollView(slivers: [
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(23),
                  gradient: const LinearGradient(colors: [Color(0xFF7138B8), Color(0xFFB52F83), Color(0xFF321B58)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  boxShadow: const [BoxShadow(color: Color(0x443F1B68), blurRadius: 18, offset: Offset(0, 8))],
                ),
                child: Row(children: [
                  Container(width: 58, height: 58, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(18)),
                    child: const Icon(Icons.backpack_rounded, color: _gold, size: 32)),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Your Collection', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 5),
                    Text(docs.length.toString() + ' item types • ' + totalItems.toString() + ' total items', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ])),
                ]),
              ),
            )),
            if (docs.isEmpty)
              const SliverFillRemaining(hasScrollBody: false, child: Center(child: Padding(
                padding: EdgeInsets.all(30),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.inventory_2_rounded, size: 60, color: Color(0xFF8754B5)),
                  SizedBox(height: 14),
                  Text('Your backpack is empty', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                  SizedBox(height: 6),
                  Text('Frames, room entry effects and other items will appear here when they are added to your inventory.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, height: 1.4)),
                ]),
              )))
            else
              SliverPadding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 11, crossAxisSpacing: 11, childAspectRatio: .92),
                delegate: SliverChildBuilderDelegate((context, index) {
                  final item = docs[index].data();
                  final name = (item['name'] ?? 'Chippi Item').toString();
                  final description = (item['description'] ?? 'Special collection item').toString();
                  final quantity = item['quantity'] is num ? (item['quantity'] as num).toInt() : 1;
                  final type = (item['type'] ?? item['category'] ?? 'Special Item').toString();
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(19), border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .38))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Container(width: 42, height: 42, decoration: BoxDecoration(color: _pink.withValues(alpha: .13), borderRadius: BorderRadius.circular(13)),
                          child: Icon(_iconFor(type), color: _pink, size: 23)),
                        const Spacer(),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: Colors.black.withValues(alpha: .18), borderRadius: BorderRadius.circular(20)),
                          child: Text('x$quantity', style: const TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.w900))),
                      ]),
                      const Spacer(),
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 5),
                      Text(description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 11, height: 1.3)),
                      const SizedBox(height: 9),
                      Text(type, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _pink, fontSize: 10, fontWeight: FontWeight.w700)),
                    ]),
                  );
                }, childCount: docs.length),
              )),
          ]);
        },
      ),
    );
  }

  IconData _iconFor(String type) {
    final value = type.toLowerCase();
    if (value.contains('frame')) return Icons.face_retouching_natural_rounded;
    if (value.contains('entry')) return Icons.auto_awesome_rounded;
    if (value.contains('gift')) return Icons.card_giftcard_rounded;
    if (value.contains('effect')) return Icons.bolt_rounded;
    return Icons.redeem_rounded;
  }
}
