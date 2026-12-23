import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'gift_transaction_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GiftScreen extends StatefulWidget {
  const GiftScreen({super.key});

  @override
  State<GiftScreen> createState() => _GiftScreenState();
}

class _GiftScreenState extends State<GiftScreen> {
  int selectedGift = 0;
  bool sending = false;
  final Map<String, String> _pendingRequestIds = {};
  bool _pendingRequestIdsLoaded = false;
  final receiverController = TextEditingController();

  static const List<Map<String, Object>> gifts = [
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
  void initState() {
    super.initState();
    _restorePendingRequestIds();
  }

  Future<void> _restorePendingRequestIds() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString('chippi_pending_gift_requests');
    if (stored != null) {
      try {
        final decoded = jsonDecode(stored);
        if (decoded is Map<String, dynamic>) {
          _pendingRequestIds.addAll(
            decoded.map((key, value) => MapEntry(key, value.toString())),
          );
        }
      } catch (_) {
        await preferences.remove('chippi_pending_gift_requests');
      }
    }
    if (mounted) setState(() => _pendingRequestIdsLoaded = true);
  }

  Future<void> _persistPendingRequestIds() async {
    final preferences = await SharedPreferences.getInstance();
    if (_pendingRequestIds.isEmpty) {
      await preferences.remove('chippi_pending_gift_requests');
    } else {
      await preferences.setString(
        'chippi_pending_gift_requests',
        jsonEncode(_pendingRequestIds),
      );
    }
  }

  @override
  void dispose() {
    receiverController.dispose();
    super.dispose();
  }

  String _newRequestId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<void> _sendGift() async {
    final receiverId = receiverController.text.trim();
    final gift = gifts[selectedGift];
    if (receiverId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter receiver User ID.')),
      );
      return;
    }
    if (!_pendingRequestIdsLoaded) return;
    final senderUid = FirebaseAuth.instance.currentUser?.uid;
    if (senderUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in again before sending a gift.')),
      );
      return;
    }
    // Pending retry keys must be isolated per sender account on shared devices.
    final fingerprint = '$senderUid|$receiverId|${gift['name']}|${gift['price']}';
    final requestId = _pendingRequestIds.putIfAbsent(fingerprint, _newRequestId);
    await _persistPendingRequestIds();
    if (!mounted) return;
    setState(() => sending = true);
    try {
      final result = await GiftTransactionService().sendGift(
        receiverPublicId: receiverId,
        giftName: gift['name'] as String,
        price: gift['price'] as int,
        requestId: requestId,
      );
      if (_pendingRequestIds[fingerprint] == requestId) {
        _pendingRequestIds.remove(fingerprint);
        await _persistPendingRequestIds();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gift sent! ${result['diamonds']} Diamonds and ${result['cashback']} CC cashback.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gift not sent: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gift = gifts[selectedGift];
    final price = gift['price'] as int;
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
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 1.15,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: gifts.length,
              itemBuilder: (context, index) {
                final item = gifts[index];
                final selected = selectedGift == index;
                return GestureDetector(
                  onTap: () => setState(() => selectedGift = index),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF24143B),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected ? Colors.pinkAccent : Colors.white24,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(item['emoji'] as String,
                            style: const TextStyle(fontSize: 35)),
                        const SizedBox(height: 6),
                        Text(item['name'] as String),
                        Text('${item['price']} CC',
                            style: const TextStyle(color: Colors.amber)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            width: double.infinity,
            color: const Color(0xFF24143B),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text('Selected: ${gift['name']}'),
                Text('Price: $price CC',
                    style: const TextStyle(color: Colors.amber)),
                Text('Receiver Cashback: ${price * 20 ~/ 100} CC',
                    style: const TextStyle(color: Colors.greenAccent)),
                Text('Receiver Diamonds: $price',
                    style: const TextStyle(color: Colors.lightBlueAccent)),
                TextField(
                  controller: receiverController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Receiver User ID',
                    hintText: 'Enter public User ID',
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: (sending || !_pendingRequestIdsLoaded) ? null : _sendGift,
                    child: Text(sending ? 'Sending...' : (_pendingRequestIdsLoaded ? 'Send Gift' : 'Loading...')),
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
