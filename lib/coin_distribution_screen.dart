import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class CoinDistributionScreen extends StatefulWidget {
  const CoinDistributionScreen({super.key});
  @override
  State<CoinDistributionScreen> createState() => _CoinDistributionScreenState();
}
class _CoinDistributionScreenState extends State<CoinDistributionScreen> {
  final _recipient = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  bool _busy = false;
  String? _message;
  @override
  void dispose() { _recipient.dispose(); _amount.dispose(); _note.dispose(); super.dispose(); }
  Future<void> _send() async {
    final amount = int.tryParse(_amount.text.trim());
    if (_recipient.text.trim().isEmpty || amount == null || amount <= 0) {
      setState(() => _message = 'Enter a valid recipient User ID and whole CC amount.'); return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      final result = await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('transferCc').call({'recipientPublicId': _recipient.text.trim(), 'amount': amount, 'note': _note.text.trim()});
      if (!mounted) return;
      setState(() => _message = 'Successfully transferred $amount CC to ${result.data['recipientPublicId']}.');
      _amount.clear(); _note.clear();
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => _message = e.message ?? 'Transfer failed.');
    } catch (_) { if (mounted) setState(() => _message = 'Transfer failed. Please try again.'); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF120B24),
    appBar: AppBar(title: const Text('CC Distribution'), backgroundColor: const Color(0xFF24143B)),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      const Text('Secure role-based CC distribution', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('Owner → Manager / Super Admin → Seller → User. Only direct subordinate accounts are eligible.', style: TextStyle(color: Colors.white70)),
      const SizedBox(height: 20),
      TextField(controller: _recipient, decoration: const InputDecoration(labelText: 'Recipient public User ID', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextField(controller: _amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (whole CC)', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextField(controller: _note, maxLength: 160, decoration: const InputDecoration(labelText: 'Note / reference', border: OutlineInputBorder())),
      const SizedBox(height: 16),
      FilledButton.icon(onPressed: _busy ? null : _send, icon: const Icon(Icons.send), label: Text(_busy ? 'Processing…' : 'Transfer CC')),
      if (_busy) const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())),
      if (_message != null) Padding(padding: const EdgeInsets.only(top: 16), child: Text(_message!, style: const TextStyle(color: Colors.pinkAccent))),
    ]),
  );
}
