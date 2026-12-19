import 'package:flutter/material.dart';

class CommunityRulesScreen extends StatelessWidget {
  const CommunityRulesScreen({super.key});
  static const rules = [
    ('Be respectful', 'Treat every member with respect. Harassment, hate speech, threats and bullying are not allowed.'),
    ('Protect privacy', 'Do not share another person’s private information, photos or contact details without permission.'),
    ('Keep rooms safe', 'Hosts and room admins must moderate fairly. Do not misuse mute, kick or room controls.'),
    ('No fraud or impersonation', 'Do not scam users, impersonate staff, sell fake services or manipulate gifts and balances.'),
    ('Keep content appropriate', 'Do not share illegal, harmful, sexually exploitative or otherwise prohibited content.'),
    ('Report problems', 'Use the support channel to report abuse, payment issues or suspicious activity.'),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF120B24),
    appBar: AppBar(title: const Text('Community Rules'), backgroundColor: const Color(0xFF24143B)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Help keep Chippi Party welcoming and safe.', style: TextStyle(color: Colors.white70)),
        const SizedBox(height: 12),
        ...rules.map((r) => Card(
          color: const Color(0xFF302047),
          child: ListTile(
            leading: const Icon(Icons.verified_user, color: Colors.pinkAccent),
            title: Text(r.$1, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(r.$2),
          ),
        )),
      ],
    ),
  );
}
