import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('Please sign in again.')));
    }
    final walletRef = FirebaseFirestore.instance.collection('wallets').doc(user.uid);

    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('My Wallet'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: walletRef.snapshots(),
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
          final usd = (data['usdBalance'] as num?)?.toDouble() ?? 0;

          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const SizedBox(height: 20),
              const Text(
                'Chippi Party Wallet',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.pinkAccent),
              ),
              const SizedBox(height: 25),
              _balanceCard('Chippi Coin (CC)', '$cc CC', Icons.monetization_on),
              _balanceCard('Diamonds', '$diamonds Diamonds', Icons.diamond),
              _balanceCard('USD Balance', '\$ ${usd.toStringAsFixed(2)}', Icons.attach_money),
              const SizedBox(height: 8),
              const _SellerRechargePanel(),

              const _OwnerCcReversalPanel(),

              const SizedBox(height: 12),
              const Text(
                'Card recharge will be enabled after a supported payment gateway and merchant account are configured.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 12),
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

  Widget _balanceCard(String title, String balance, IconData icon) => Card(
    color: const Color(0xFF302047),
    margin: const EdgeInsets.only(bottom: 15),
    child: ListTile(
      leading: Icon(icon, color: Colors.pinkAccent, size: 32),
      title: Text(title),
      trailing: Text(balance, style: const TextStyle(fontWeight: FontWeight.bold)),
    ),
  );
}

class _SellerRechargePanel extends StatefulWidget {
  const _SellerRechargePanel();

  @override
  State<_SellerRechargePanel> createState() => _SellerRechargePanelState();
}

class _SellerRechargePanelState extends State<_SellerRechargePanel> {
  static const String _serverBase = 'https://chippi-party-token-server.onrender.com';
  bool _loading = true;
  bool _isSeller = false;
  int _stock = 0;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSellerStatus();
  }

  Future<Map<String, dynamic>> _request(String path, {Map<String, dynamic>? body}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Please sign in again.');
    final token = await user.getIdToken();
    if (token == null) throw Exception('Login token is unavailable.');

    final client = HttpClient();
    try {
      final uri = Uri.parse('$_serverBase$path');
      final request = body == null ? await client.getUrl(uri) : await client.postUrl(uri);
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.contentType = ContentType.json;
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close();
      final responseText = await response.transform(utf8.decoder).join();
      final result = jsonDecode(responseText) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(result['error'] ?? 'Request failed.');
      }
      return result;
    } finally {
      client.close();
    }
  }

  Future<void> _loadSellerStatus() async {
    try {
      final result = await _request('/seller/recharge/me');
      if (!mounted) return;
      setState(() {
        _isSeller = result['isSeller'] == true;
        _stock = (result['ccStock'] as num?)?.toInt() ?? 0;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _openIssueDialog() async {
    final userId = TextEditingController();
    final amount = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF24143B),
        title: const Text('Send CC to User'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: userId,
                decoration: const InputDecoration(labelText: 'User ID'),
                validator: (value) => value == null || !RegExp(r'^[A-Za-z0-9_-]{1,32}$').hasMatch(value.trim())
                    ? 'Enter a valid User ID' : null,
              ),
              TextFormField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'CC amount'),
                validator: (value) {
                  final parsed = int.tryParse((value ?? '').trim());
                  if (parsed == null || parsed < 1 || parsed > _stock) return 'Enter an amount up to $_stock CC';
                  return null;
                },
              ),
              const SizedBox(height: 8),
              const Text(
                'Only send CC after you have personally received and confirmed the user’s payment.',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true);
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );

    if (result != true || !mounted) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF24143B),
        title: const Text('Confirm payment received'),
        content: Text('You are about to send ${amount.text.trim()} CC to User ID ${userId.text.trim()}. Confirm that you received the payment.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Back')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Payment received')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _submitting = true);
    try {
      final response = await _request('/seller/recharge/issue', body: {
        'userId': userId.text.trim(),
        'amountCC': int.parse(amount.text.trim()),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${response['creditedCC']} CC sent successfully.')),
      );
      await _loadSellerStatus();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()));
    if (!_isSeller) {
      if (_error != null) {
        return Text('Recharge services are temporarily unavailable: $_error', style: const TextStyle(color: Colors.white54));
      }
      return const SizedBox.shrink();
    }

    return Card(
      color: const Color(0xFF302047),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Seller Recharge Desk', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.pinkAccent)),
            const SizedBox(height: 8),
            Text('Available CC stock: $_stock CC'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _submitting ? null : _openIssueDialog,
                icon: const Icon(Icons.send),
                label: Text(_submitting ? 'Processing...' : 'Send CC to User'),
              ),
            ),
            const Text(
              'The Seller must confirm receipt of direct payment before sending CC. Every transfer is recorded.',
              style: TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ],
        ),
      ),
    );
  }
}


class _OwnerCcReversalPanel extends StatefulWidget {
  const _OwnerCcReversalPanel();

  @override
  State<_OwnerCcReversalPanel> createState() => _OwnerCcReversalPanelState();
}

class _OwnerCcReversalPanelState extends State<_OwnerCcReversalPanel> {
  static const String _serverBase = 'https://chippi-party-token-server.onrender.com';
  bool _loading = true;
  bool _owner = false;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _transactions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Map<String, dynamic>> _request(String path, {Map<String, dynamic>? body}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Please sign in again.');
    final token = await user.getIdToken();
    if (token == null) throw Exception('Login token is unavailable.');
    final client = HttpClient();
    try {
      final uri = Uri.parse('$_serverBase$path');
      final request = body == null ? await client.getUrl(uri) : await client.postUrl(uri);
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.contentType = ContentType.json;
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close();
      final raw = await response.transform(utf8.decoder).join();
      final result = jsonDecode(raw) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(result['error'] ?? 'Request failed.');
      }
      return result;
    } finally {
      client.close();
    }
  }

  Future<void> _load() async {
    try {
      final result = await _request('/owner/cc/seller-recharges');
      if (!mounted) return;
      setState(() {
        _owner = true;
        _transactions = (result['transactions'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().replaceFirst('Exception: ', '');
      setState(() {
        _owner = !message.toLowerCase().contains('owner permission');
        _loading = false;
        _error = message;
      });
    }
  }

  Future<void> _reverse(Map<String, dynamic> item) async {
    final reason = TextEditingController(text: 'Seller sent CC to the wrong User ID');
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF24143B),
        title: const Text('Reverse mistaken CC transfer?'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('User ID: ${item['userId']}\nAmount: ${item['amountCC']} CC\nTransaction: ${item['transactionId']}'),
              const SizedBox(height: 12),
              TextFormField(
                controller: reason,
                maxLength: 300,
                decoration: const InputDecoration(labelText: 'Reason'),
                validator: (value) => (value ?? '').trim().length < 5 ? 'Enter at least 5 characters' : null,
              ),
              const Text('The recipient must still have the full credited CC. Otherwise no balance will be changed.', style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true);
            },
            child: const Text('Confirm reversal'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final result = await _request('/owner/cc/reverse-seller-recharge', body: {
        'transactionId': item['transactionId'],
        'reason': reason.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${result['reversedCC']} CC reversed and returned to Seller.')),
      );
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()));
    if (!_owner) return const SizedBox.shrink();
    return Card(
      color: const Color(0xFF302047),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Owner: Seller CC Reversal', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.pinkAccent)),
            const SizedBox(height: 6),
            const Text('Review recent Seller transfers. Only Owner can reverse a transfer.', style: TextStyle(color: Colors.white70, fontSize: 12)),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Colors.orangeAccent))),
            if (_transactions.isEmpty) const Padding(padding: EdgeInsets.only(top: 12), child: Text('No Seller direct recharge records found.')),
            ..._transactions.map((item) {
              final reversed = item['reversed'] == true;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${item['amountCC']} CC → User ID ${item['userId']}'),
                subtitle: Text('Seller: ${item['sellerUid']}\nTransaction: ${item['transactionId']}'),
                trailing: reversed
                    ? const Text('Reversed', style: TextStyle(color: Colors.greenAccent))
                    : TextButton(
                        onPressed: _busy ? null : () => _reverse(item),
                        child: const Text('Reverse'),
                      ),
              );
            }),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _busy ? null : () { setState(() => _loading = true); _load(); },
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
