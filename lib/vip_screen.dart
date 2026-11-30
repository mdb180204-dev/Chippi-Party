
import 'package:flutter/material.dart';

class VipScreen extends StatelessWidget {
  const VipScreen({super.key});

  static const List<Map<String, dynamic>> vipLevels = [
    {'level': 1, 'name': 'VIP 1', 'benefit': 'VIP Badge'},
    {'level': 2, 'name': 'VIP 2', 'benefit': 'Special Profile Frame'},
    {'level': 3, 'name': 'VIP 3', 'benefit': 'Exclusive Gifts'},
    {'level': 4, 'name': 'VIP 4', 'benefit': 'Premium Entry Effect'},
    {'level': 5, 'name': 'VIP 5', 'benefit': 'VIP Room Access'},
    {'level': 6, 'name': 'VIP 6', 'benefit': 'Exclusive Animation'},
    {'level': 7, 'name': 'VIP 7', 'benefit': 'Premium Badge'},
    {'level': 8, 'name': 'VIP 8', 'benefit': 'Special Entrance'},
    {'level': 9, 'name': 'VIP 9', 'benefit': 'Luxury Profile Frame'},
    {'level': 10, 'name': 'VIP 10', 'benefit': 'Royal VIP Status'},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Chippi Party VIP 👑'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Icon(
            Icons.workspace_premium,
            size: 85,
            color: Colors.amber,
          ),
          const Center(
            child: Text(
              'VIP Membership',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: Colors.amber,
              ),
            ),
          ),
          const SizedBox(height: 20),
          ...vipLevels.map((vip) {
            return Card(
              color: const Color(0xFF302047),
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: const Icon(
                  Icons.diamond,
                  color: Colors.amber,
                  size: 30,
                ),
                title: Text(vip['name']),
                subtitle: Text(vip['benefit']),
                trailing: const Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
