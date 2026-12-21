import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'wallet_history_screen.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final TextEditingController _crystalAmount = TextEditingController();
  bool _redeeming = false;

  @override
  void dispose() {
    _crystalAmount.dispose();
    super.dispose();
  }

  Future<void> _redeemCrystals() async {
    final amount = int.tryParse(_crystalAmount.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid Crystal amount.')),
      );
      return;
    }
    setState(() => _redeeming = true);
    try {
      final callable = FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('redeemCrystals');
      final result = await callable.call(<String, dynamic>{'amount': amount});
      final data = Map<String, dynamic>.from(result.data as Map);
      if (!mounted) return;
      _crystalAmount.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(
          '${data['crystalsRedeemed']} Crystals converted to ${data['ccCredited']} CC.',
        )),
      );
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Crystal conversion failed.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Crystal conversion failed. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _redeeming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('Please sign in again.')));
    }
    final ref = FirebaseFirestore.instance.collection('wallets').doc(user.uid);
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('My Wallet'),
        backgroundColor: const Color(0xFF24143B),
        actions: [
          IconButton(
            tooltip: 'Wallet history',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const WalletHistoryScreen()),
            ),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: ref.snapshots(),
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
          final crystals = (data['crystalBalance'] as num?)?.toInt() ?? 0;
          final usd = (data['usdBalance'] as num?)?.toDouble() ?? 0;
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const SizedBox(height: 12),
              const Text(
                'Chippi Party Wallet',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.pinkAccent),
              ),
              const SizedBox(height: 25),
              _card('Chippi Coin (CC)', '$cc CC', Icons.monetization_on),
              _card('Diamonds', '$diamonds Diamonds', Icons.diamond),
              _card('Crystals', '$crystals Crystals', Icons.auto_awesome),
              _card('USD Balance', '\$ ${usd.toStringAsFixed(2)}', Icons.attach_money),
              const SizedBox(height: 8),
              const Text(
                'Convert Crystals into CC at 1:1. Converted CC can be used for gifts and games.',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _crystalAmount,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Crystals to convert',
                  labelStyle: const TextStyle(color: Colors.white70),
                  filled: true,
                  fillColor: const Color(0xFF302047),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _redeeming ? null : _redeemCrystals,
                  icon: _redeeming
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.currency_exchange),
                  label: Text(_redeeming ? 'Converting...' : 'Convert Crystal to CC'),
                ),
              ),
              const SizedBox(height: 16),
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
          trailing: Text(balance, style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
      );
}