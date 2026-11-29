import 'package:flutter/material.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Wallet'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Card(
              color: const Color(0xFF39205B),
              child: ListTile(
                leading: const Icon(Icons.monetization_on,
                    color: Colors.amber, size: 35),
                title: const Text('Chippi Coins (CC)'),
                subtitle: const Text('Your coin balance'),
                trailing: const Text('0 CC'),
              ),
            ),
            const SizedBox(height: 15),
            Card(
              child: ListTile(
                leading: const Icon(Icons.diamond,
                    color: Colors.lightBlueAccent, size: 35),
                title: const Text('Diamonds'),
                subtitle: const Text('Your diamond balance'),
                trailing: const Text('0'),
              ),
            ),
            const SizedBox(height: 25),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.add),
                label: const Text('Recharge Coins'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}