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
            padding: const EdgeInsets.all(18),
            children: [
              const SizedBox(height: 20),
              const Text(
                'Chippi Party Wallet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.pinkAccent,
                ),
              ),
              const SizedBox(height: 25),
              _card('Chippi Coin (CC)', '$cc CC', Icons.monetization_on),
              _card('Diamonds', '$diamonds Diamonds', Icons.diamond),
              _card('USD Balance', '\$ ${usd.toStringAsFixed(2)}', Icons.attach_money),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const WalletHistoryScreen()),
                  );
                },
                icon: const Icon(Icons.history),
                label: const Text('View Wallet History'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Wallet balances update only through verified platform transactions.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _card(String title, String balance, IconData icon) => Card(
        color: const Color(0xFF302047),
        margin: const EdgeInsets.only(bottom: 15),
        child: ListTile(
          leading: Icon(icon, color: Colors.pinkAccent, size: 32),
          title: Text(title),
          trailing: Text(
            balance,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      );
}
