import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'referral_service.dart';

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});
  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  final controller = TextEditingController();
  bool loading = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => loading = true);
    try {
      final status = await ReferralService().register(controller.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Referral submitted: $status')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Referral not submitted: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Invite Friends'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Icon(Icons.card_giftcard, size: 64, color: Colors.pinkAccent),
          const Text(
            'Invite friends to Chippi Party',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (uid != null)
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .snapshots(),
              builder: (context, snapshot) {
                final id = snapshot.data?.data()?['userId']?.toString() ??
                    'Loading...';
                return Card(
                  color: const Color(0xFF302047),
                  child: ListTile(
                    title: const Text('Your User ID'),
                    subtitle: Text(
                      id,
                      style: const TextStyle(color: Colors.amber),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy),
                      onPressed: id == 'Loading...'
                          ? null
                          : () => Clipboard.setData(ClipboardData(text: id)),
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 18),
          const Text(
            'Have a referral ID?',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Referrer User ID'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: loading ? null : _submit,
            child: Text(loading ? 'Submitting...' : 'Submit Referral'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Referral rewards are not credited automatically. A platform administrator must verify eligibility and approve rewards.',
            style: TextStyle(color: Colors.white60),
          ),
        ],
      ),
    );
  }
}
