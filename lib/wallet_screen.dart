import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'wallet_history_screen.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('Please sign in again.')));
    }

    final walletRef = FirebaseFirestore.instance.collection('wallets').doc(user.uid);
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('My Wallet'),
        backgroundColor: const Color(0xFF24143B),
        actions: [
          IconButton(
            tooltip: 'Wallet History',
            icon: const Icon(Icons.history),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WalletHistoryScreen()),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: walletRef.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Wallet is temporarily unavailable.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!.data() ?? <String, dynamic>{};
          final cc = (data['ccBalance'] as num?)?.toInt() ?? 0;
          final diamonds = (data['diamondBalance'] as num?)?.toInt() ?? 0;
          final usd = (data['usdBalance'] as num?)?.toDouble() ?? 0;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7138B8), Color(0xFFB52F83), Color(0xFF321B58)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('MY WALLET', style: TextStyle(color: Colors.white70, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const Text('Your Chippi Party balance', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 16),
                  Row(children: [
                    const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 30),
                    const SizedBox(width: 10),
                    Text('$cc CC', style: const TextStyle(fontSize: 27, color: Colors.white, fontWeight: FontWeight.w900)),
                  ]),
                ]),
              ),
              const SizedBox(height: 16),
              _balanceCard('Diamonds', '$diamonds', Icons.diamond_rounded, const Color(0xFF70D7FF)),
              _balanceCard('USD Balance', '\$ ${usd.toStringAsFixed(2)}', Icons.attach_money_rounded, const Color(0xFFFFC45C)),
              const SizedBox(height: 8),
              Card(
                color: const Color(0xFF24143B),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: const Padding(
                  padding: EdgeInsets.all(15),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.storefront_rounded, color: Colors.pinkAccent),
                    SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Need more CC?', style: TextStyle(fontWeight: FontWeight.w800)),
                      SizedBox(height: 4),
                      Text('Get Chippi Coins directly from an authorized Chippi Party Seller. In-app card payments and direct payment gateways are not available.',
                        style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4)),
                    ])),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const WalletHistoryScreen()),
                ),
                icon: const Icon(Icons.history_rounded),
                label: const Text('View Wallet History'),
              ),
              const SizedBox(height: 10),
              const Text(
                'Balances change only after verified platform transactions.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _balanceCard(String title, String balance, IconData icon, Color accent) => Card(
        color: const Color(0xFF302047),
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 8),
          leading: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: accent.withValues(alpha: .14), borderRadius: BorderRadius.circular(13)),
            child: Icon(icon, color: accent, size: 25),
          ),
          title: Text(title, style: const TextStyle(color: Colors.white70, fontSize: 13)),
          trailing: Text(balance, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
        ),
      );
}
