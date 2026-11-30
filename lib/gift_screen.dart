
import 'package:flutter/material.dart';

class GiftScreen extends StatelessWidget {
  const GiftScreen({super.key});

  static const List<Map<String, dynamic>> gifts = [
    {'name': 'Rose', 'emoji': '🌹', 'price': 100},
    {'name': 'Heart', 'emoji': '❤️', 'price': 500},
    {'name': 'Love Gift', 'emoji': '💝', 'price': 1000},
    {'name': 'Crown', 'emoji': '👑', 'price': 5000},
    {'name': 'Premium Gift', 'emoji': '🎁', 'price': 10000},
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
        ),
        itemBuilder: (context, index) {
          final gift = gifts[index];

          return Card(
            color: const Color(0xFF302047),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  gift['emoji'],
                  style: const TextStyle(fontSize: 45),
                ),
                const SizedBox(height: 10),
                Text(
                  gift['name'],
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${gift['price']} CC',
                  style: const TextStyle(
                    color: Colors.pinkAccent,
                    fontSize: 16,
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
