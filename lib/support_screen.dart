import 'package:cloud_functions/cloud_functions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});
  @override
  State<SupportScreen> createState() => _SupportScreenState();
}
class _SupportScreenState extends State<SupportScreen> {
  final message = TextEditingController();
  String category = 'Account';
  bool sending = false;
  late final Future<String> supportContact = _loadSupportContact();
  Future<String> _loadSupportContact() async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('platformConfig').doc('global').get();
      final settings = snapshot.data()?['settings'];
      final support = settings is Map ? settings['support'] : null;
      final value = support is Map ? support['contactText'] : null;
      return value?.toString().trim() ?? '';
    } catch (_) { return ''; }
  }
  static const categories = ['Account', 'Audio Room', 'Gift or Wallet', 'Safety', 'Feedback', 'Other'];
  @override
  void dispose() { message.dispose(); super.dispose(); }
  Future<void> submit() async {
    setState(() => sending = true);
    try {
      final fn = FirebaseFunctions.instanceFor(region: 'asia-south1').httpsCallable('submitSupportTicket');
      final result = await fn.call({'category': category, 'message': message.text.trim()});
      if (!mounted) return;
      message.clear();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ticket submitted: ${result.data['ticketId']}')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not submit: $e')));
    } finally { if (mounted) setState(() => sending = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF120B24),
    appBar: AppBar(title: const Text('Online Service & Feedback'), backgroundColor: const Color(0xFF24143B)),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      const Icon(Icons.support_agent, size: 68, color: Colors.pinkAccent),
      const Text('Contact Chippi Party Support', textAlign: TextAlign.center, style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
      const SizedBox(height: 20),
      DropdownButtonFormField<String>(
        value: category,
        decoration: const InputDecoration(labelText: 'Issue category'),
        items: categories.map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
        onChanged: sending ? null : (v) { if (v != null) setState(() => category = v); },
      ),
      const SizedBox(height: 12),
      TextField(controller: message, minLines: 5, maxLines: 8, maxLength: 2000, decoration: const InputDecoration(labelText: 'Describe your issue or feedback', alignLabelWithHint: true, border: OutlineInputBorder())),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: sending ? null : submit, icon: const Icon(Icons.send), label: Text(sending ? 'Submitting...' : 'Submit Ticket')),
      const SizedBox(height: 12),
      FutureBuilder<String>(
        future: supportContact,
        builder: (context, snapshot) {
          final contact = snapshot.data?.trim() ?? '';
          if (contact.isEmpty) return const Text('Support tickets are stored securely for the platform team. Response time depends on staff availability.', style: TextStyle(color: Colors.white60));
          return Card(
            color: const Color(0xFF24143B),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Official Support Contact', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                SelectableText(contact, style: const TextStyle(color: Colors.white70)),
              ]),
            ),
          );
        },
      ),
    ]),
  );
}
