import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class WalletHistoryScreen extends StatelessWidget {
  const WalletHistoryScreen({super.key});

  String _dateLabel(dynamic value) {
    if (value is! Timestamp) return 'Time not available';
    final date = value.toDate().toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}  ${two(date.hour)}:${two(date.minute)}';
  }

  String _title(String type) {
    switch (type) {
      case 'gift_sent':
        return 'Gift sent';
      case 'gift_received':
        return 'Gift received';
      case 'gift_self_received':
        return 'Self-gift reward';
      default:
        return type.replaceAll('_', ' ').trim().isEmpty
            ? 'Wallet transaction'
            : type.replaceAll('_', ' ');
    }
  }

  void _showDetails(BuildContext context, Map<String, dynamic> data, String id) {
    final counterparty = (data['counterpartyUid'] ?? '').toString();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF24143B),
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Transaction details',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 14),
              Text('Type: ${_title((data['type'] ?? '').toString())}'),
              const SizedBox(height: 8),
              Text('Date: ${_dateLabel(data['createdAt'])}'),
              if (counterparty.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('Other account'),
                SelectableText(counterparty),
              ],
              const SizedBox(height: 8),
              const Text('Transaction ID'),
              Row(
                children: [
                  Expanded(child: SelectableText(id)),
                  IconButton(
                    tooltip: 'Copy transaction ID',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: id));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Transaction ID copied.')),
                      );
                    },
                    icon: const Icon(Icons.copy),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Please sign in.')));
    }

    final query = FirebaseFirestore.instance
        .collection('walletTransactions')
        .where('uid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(100);

    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Wallet History'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Wallet history is temporarily unavailable. Please try again later.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(
              child: Text('No wallet transactions yet.',
                  style: TextStyle(color: Colors.white70)),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data();
              final type = (data['type'] ?? '').toString();
              final cc = (data['amountCC'] as num?)?.toInt();
              final diamonds = (data['amountDiamonds'] as num?)?.toInt();
              final sent = type == 'gift_sent';
              final received = type == 'gift_received' || type == 'gift_self_received';
              final icon = sent
                  ? Icons.card_giftcard
                  : received
                      ? Icons.redeem
                      : (cc ?? 0) < 0
                          ? Icons.call_made
                          : Icons.call_received;

              return Card(
                color: const Color(0xFF302047),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFF4A2674),
                    child: Icon(icon, color: sent ? Colors.orangeAccent : Colors.pinkAccent),
                  ),
                  title: Text(_title(type),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(_dateLabel(data['createdAt'])),
                  trailing: SizedBox(
                    width: 118,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (cc != null)
                          Text(
                            '${cc > 0 ? '+' : ''}$cc CC',
                            maxLines: 1,
                            style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.w600),
                          ),
                        if (diamonds != null)
                          Text(
                            '${diamonds > 0 ? '+' : ''}$diamonds Diamonds',
                            maxLines: 1,
                            style: const TextStyle(color: Colors.lightBlueAccent, fontSize: 12),
                          ),
                        const SizedBox(height: 2),
                        const Text('Details', style: TextStyle(color: Colors.white60, fontSize: 11)),
                      ],
                    ),
                  ),
                  onTap: () => _showDetails(context, data, doc.id),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
