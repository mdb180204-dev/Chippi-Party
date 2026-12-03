
import 'package:flutter/material.dart';

class GiftScreen extends StatelessWidget {
  const GiftScreen({super.key});

  static const List<Map<String, dynamic>> gifts = [
    {'name': 'Rose', 'emoji': '🌹', 'price': 100},
    {'name': 'Heart', 'emoji': '❤️', 'price': 500},
    {'name': 'Love Gift', 'emoji': '💝', 'price': 1000},
    {'name': 'Crown', 'emoji': '👑', 'price': 5000},
    {'name': 'Premium Gift', 'emoji': '🎁', 'price': 10000},
    {'name': 'Chippi Gift', 'emoji': '🎁', 'price': 50000},
    {'name': 'Chippi Gift Premium', 'emoji': '💜', 'price': 100000},
    {'name': 'Mega Gift', 'emoji': '💎', 'price': 500000},
    {'name': 'Royal Gift', 'emoji': '👑', 'price': 1000000},
    {'name': 'Legendary Gift', 'emoji': '🚀', 'price': 2000000},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Chippi Party Gifts 🎁'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: gifts.length,
        gridDelegate:
            const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.85,
        ),
        itemBuilder: (context, index) {
          final gift = gifts[index];
          final int price = gift['price'];
          final int cashback = (price * 0.20).round();

          return Card(
            color: const Color(0xFF302047),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  gift['emoji'],
                  style: const TextStyle(fontSize: 42),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    gift['name'],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$price CC',
                  style: const TextStyle(
                    color: Colors.pinkAccent,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Receiver Cashback: $cashback CC',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.greenAccent,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
