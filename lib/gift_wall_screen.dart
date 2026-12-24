import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class GiftWallScreen extends StatelessWidget {
  const GiftWallScreen({super.key});
  static const _bg = Color(0xFF120B24);
  static const _panel = Color(0xFF24143B);
  static const _card = Color(0xFF302047);
  static const _gold = Color(0xFFFFC45C);

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: Center(child: Text('Please sign in.')));
    final query = FirebaseFirestore.instance.collection('giftTransactions')
        .where('receiverUid', isEqualTo: uid);

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(title: const Text('My Gift Wall', style: TextStyle(fontWeight: FontWeight.w800)), backgroundColor: _panel),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Gift Wall is unavailable. Check the Firestore index if prompted.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs.toList()
            ..sort((a, b) {
              final aTime = a.data()['createdAt'];
              final bTime = b.data()['createdAt'];
              final aMillis = aTime is Timestamp ? aTime.millisecondsSinceEpoch : 0;
              final bMillis = bTime is Timestamp ? bTime.millisecondsSinceEpoch : 0;
              return bMillis.compareTo(aMillis);
            });
          final total = docs.fold<int>(0, (sum, doc) {
            final price = doc.data()['price'];
            return sum + (price is num ? price.toInt() : 0);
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
                    child: const Icon(Icons.card_giftcard_rounded, color: _gold, size: 32)),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('A wall full of kindness', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 5),
                    Text(docs.length.toString() + ' gifts received', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ])),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    const Text('GIFT VALUE', style: TextStyle(color: Colors.white70, fontSize: 9, letterSpacing: 1.1)),
                    const SizedBox(height: 4),
                    Text(total.toString() + ' CC', style: const TextStyle(color: _gold, fontSize: 18, fontWeight: FontWeight.w900)),
                  ]),
                ]),
              ),
            )),
            if (docs.isEmpty)
              const SliverFillRemaining(hasScrollBody: false, child: Center(child: Padding(
                padding: EdgeInsets.all(30),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.card_giftcard_rounded, size: 58, color: Color(0xFF8754B5)),
                  SizedBox(height: 14),
                  Text('Your Gift Wall is waiting', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                  SizedBox(height: 6),
                  Text('Gifts from friends will appear here.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
                ]),
              )))
            else
              SliverPadding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final gift = docs[index].data();
                  final created = gift['createdAt'];
                  final time = created is Timestamp ? created.toDate().toLocal().toString().substring(0, 16) : 'Recently';
                  final price = gift['price'];
                  final priceText = price is num ? price.toInt() : 0;
                  final giftName = (gift['giftName'] ?? 'Special Gift').toString();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .35))),
                    child: Row(children: [
                      Container(width: 54, height: 54, decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF7138B8), Color(0xFFB52F83)]), borderRadius: BorderRadius.circular(16)),
                        child: const Icon(Icons.redeem_rounded, color: _gold, size: 29)),
                      const SizedBox(width: 13),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(giftName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        const SizedBox(height: 5),
                        const Text('A gift from a Chippi Party member', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        const SizedBox(height: 4),
                        Text(time, style: const TextStyle(color: Colors.white38, fontSize: 10)),
                      ])),
                      const SizedBox(width: 8),
                      Text(priceText.toString() + ' CC', style: const TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 14)),
                    ]),
                  );
                }, childCount: docs.length),
              )),
          ]);
        },
      ),
    );
  }
}
