import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'wallet_history_screen.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  Future<void> _convertCrystals(BuildContext context) async {
    final controller = TextEditingController();
    final amount = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF24143B),
        title: const Text('Convert Crystals to CC'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Crystal amount',
            helperText: '1 Crystal = 1 CC',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value != null && value > 0) Navigator.pop(dialogContext, value);
            },
            child: const Text('Convert'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (amount == null) return;
    try {
      final callable = FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('convertCrystalsToCC');
      final result = await callable.call({'amount': amount});
      if (!context.mounted) return;
      final data = Map<String, dynamic>.from(result.data as Map);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${data['convertedCrystals']} Crystals converted to ${data['receivedCC']} CC.')),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Conversion failed: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Scaffold(body: Center(child: Text('Please sign in again.')));
    final ref = FirebaseFirestore.instance.collection('wallets').doc(user.uid);
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('My Wallet'),
        backgroundColor: const Color(0xFF24143B),
        actions: [
          IconButton(
            tooltip: 'Wallet History',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => const WalletHistoryScreen(),
            )),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: ref.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Wallet is temporarily unavailable.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final data = snapshot.data!.data() ?? <String, dynamic>{};
          final cc = (data['ccBalance'] as num?)?.toInt() ?? 0;
          final diamonds = (data['diamondBalance'] as num?)?.toInt() ?? 0;
          final crystals = (data['crystalBalance'] as num?)?.toInt() ?? 0;
          final usd = (data['usdBalance'] as num?)?.toDouble() ?? 0;
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const SizedBox(height: 20),
              const Text('Chippi Party Wallet', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.pinkAccent)),
              const SizedBox(height: 25),
              _card('Chippi Coin (CC)', '$cc CC', Icons.monetization_on),
              _card('Diamonds', '$diamonds Diamonds', Icons.diamond),
              _card('Crystals', '$crystals Crystals', Icons.auto_awesome),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: crystals > 0 ? () => _convertCrystals(context) : null,
                  icon: const Icon(Icons.currency_exchange),
                  label: const Text('Convert Crystals to CC (1:1)'),
                ),
              ),
              const SizedBox(height: 16),
              _card('USD Balance', '\$ ${usd.toStringAsFixed(2)}', Icons.attach_money),
              const Text('Balances change only through verified platform transactions.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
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
      trailing: Text(balance, style: const TextStyle(fontWeight: FontWeight.bold)),
    ),
  );
}
