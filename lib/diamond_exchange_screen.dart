import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'diamond_exchange_service.dart';

class DiamondExchangeScreen extends StatefulWidget {
  const DiamondExchangeScreen({super.key});
  @override
  State<DiamondExchangeScreen> createState() => _DiamondExchangeScreenState();
}

class _DiamondExchangeScreenState extends State<DiamondExchangeScreen> {
  bool loading = false;

  Future<void> _request() async {
    setState(() => loading = true);
    try {
      final result = await DiamondExchangeService().request();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Request submitted: ${result['requestId']}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Request not submitted: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Please sign in.')));
    }
    final wallet = FirebaseFirestore.instance.collection('wallets').doc(uid);
    final requests = FirebaseFirestore.instance
        .collection('diamondExchangeRequests')
        .where('uid', isEqualTo: uid)
        .orderBy('createdAt', descending: true);

    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Diamond Exchange'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Icon(Icons.diamond, size: 65, color: Colors.lightBlueAccent),
          const Text(
            'Host Diamond Exchange',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: wallet.snapshots(),
            builder: (context, snapshot) {
              final diamonds =
                  (snapshot.data?.data()?['diamondBalance'] as num?)
                          ?.toInt() ??
                      0;
              final gross = diamonds / 100000 * 0.81;
              final host = diamonds / 100000 * 0.71;
              return Card(
                color: const Color(0xFF302047),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        'Available Diamonds: $diamonds',
                        style: const TextStyle(fontSize: 18),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Estimated Host share: ' +
                            r'$' +
                            host.toStringAsFixed(2),
                      ),
                      Text(
                        'Gross pool estimate: ' +
                            r'$' +
                            gross.toStringAsFixed(2),
                        style: const TextStyle(color: Colors.white60),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: loading ? null : _request,
            child: Text(
              loading ? 'Submitting...' : 'Request Exchange (100,000 minimum)',
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Only approved Hosts can request. Estimates use the platform reference rate; payment requires Agency/Owner review and is not automatic.',
              style: TextStyle(color: Colors.white60),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'My Requests',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: requests.snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('Could not load requests.');
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.data!.docs.isEmpty) {
                return const Text(
                  'No exchange requests yet.',
                  style: TextStyle(color: Colors.white60),
                );
              }
              return Column(
                children: snapshot.data!.docs.map((doc) {
                  final data = doc.data();
                  final status = data['status'] ?? 'pending';
                  final amount = data['diamondsRequested'] ?? 0;
                  final estimate =
                      (data['hostUsdEstimate'] as num? ?? 0).toStringAsFixed(2);
                  return Card(
                    color: const Color(0xFF302047),
                    child: ListTile(
                      title: Text('$amount Diamonds'),
                      subtitle: Text('Status: $status'),
                      trailing: Text('\$$estimate'),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
