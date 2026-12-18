import 'package:flutter/material.dart';

class GiftScreen extends StatefulWidget {
  const GiftScreen({super.key});

  @override
  State<GiftScreen> createState() => _GiftScreenState();
}

class _GiftScreenState extends State<GiftScreen> {
  int selectedGift = 0;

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
    final gift = gifts[selectedGift];
    final int price = gift['price'] as int;
    final int cashback = price * 20 ~/ 100;
    final int diamonds = price;

    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Chippi Party Gifts'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Choose Your Gift',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 1.15,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: gifts.length,
              itemBuilder: (context, index) {
                final item = gifts[index];
                final bool isSelected = selectedGift == index;

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      selectedGift = index;
                    });
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF24143B),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? Colors.pinkAccent
                            : Colors.white24,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          item['emoji'] as String,
                          style: const TextStyle(fontSize: 35),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item['name'] as String,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        Text(
                          '${item['price']} CC',
                          style: const TextStyle(
                            color: Colors.amber,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            color: const Color(0xFF24143B),
            child: Column(
              children: [
                Text(
                  'Selected: ${gift['name']}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                  ),
                ),
                Text(
                  'Price: $price CC',
                  style: const TextStyle(color: Colors.amber),
                ),
                Text(
                  'Receiver Cashback: $cashback CC',
                  style: const TextStyle(color: Colors.greenAccent),
                ),
                Text(
                  'Receiver Diamonds: $diamonds',
                  style: const TextStyle(color: Colors.lightBlueAccent),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Gift sending is not active yet. No CC was deducted.',
                          ),
                        ),
                      );
                    },
                    child: const Text('Send Gift'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}