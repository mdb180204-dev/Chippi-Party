import 'package:flutter/material.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  static const int coinBalance = 0;
  static const int diamondBalance = 0;
  static const double bdtBalance = 0.00;
  static const double usdBalance = 0.00;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('My Wallet'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const SizedBox(height: 20),
            const Text(
              'Chippi Party Wallet',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.pinkAccent,
              ),
            ),
            const SizedBox(height: 25),
            walletCard(
              'Chippi Coin (CC)',
              '$coinBalance CC',
              Icons.monetization_on,
            ),
            walletCard(
              'Diamonds',
              '$diamondBalance Diamonds',
              Icons.diamond,
            ),
            walletCard(
              'BDT Balance',
              '৳ ${bdtBalance.toStringAsFixed(2)}',
              Icons.account_balance_wallet,
            ),
            walletCard(
              'USD Balance',
              '\$ ${usdBalance.toStringAsFixed(2)}',
              Icons.attach_money,
            ),
          ],
        ),
      ),
    );
  }

  Widget walletCard(String title, String balance, IconData icon) {
    return Card(
      color: const Color(0xFF302047),
      margin: const EdgeInsets.only(bottom: 15),
      child: ListTile(
        leading: Icon(
          icon,
          color: Colors.pinkAccent,
          size: 32,
        ),
        title: Text(
          title,
          style: const TextStyle(color: Colors.white),
        ),
        trailing: Text(
          balance,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}