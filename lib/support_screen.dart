import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});
  static const String supportEmail = 'support@chippiparty.com';
  Future<void> _contact() async {
    final uri = Uri(scheme: 'mailto', path: supportEmail, queryParameters: {'subject': 'Chippi Party Support'});
    await launchUrl(uri);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF120B24),
    appBar: AppBar(title: const Text('Online Service & Feedback'), backgroundColor: const Color(0xFF24143B)),
    body: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Icon(Icons.support_agent, size: 72, color: Colors.pinkAccent),
          const SizedBox(height: 14),
          const Text('Chippi Party Support', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('For account, room, gift or safety concerns, contact the official support team.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 20),
          const SelectableText(supportEmail),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _contact, icon: const Icon(Icons.email), label: const Text('Email Support')),
          const SizedBox(height: 10),
          const Text('The support email must be configured and monitored by the Chippi Party owner before release.', style: TextStyle(color: Colors.amber)),
        ],
      ),
    ),
  );
}
