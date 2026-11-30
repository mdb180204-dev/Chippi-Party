
import 'package:flutter/material.dart';

class AgencyScreen extends StatelessWidget {
  const AgencyScreen({super.key});

  static const List<Map<String, dynamic>> roles = [
    {
      'name': 'Super Admin',
      'description': 'Full platform management',
      'icon': Icons.admin_panel_settings,
    },
    {
      'name': 'Manager',
      'description': 'Manage assigned teams',
      'icon': Icons.manage_accounts,
    },
    {
      'name': 'Agency Owner',
      'description': 'Manage agency and hosts',
      'icon': Icons.business,
    },
    {
      'name': 'Agent',
      'description': 'Manage assigned users',
      'icon': Icons.support_agent,
    },
    {
      'name': 'Host',
      'description': 'Live streaming and gifts',
      'icon': Icons.mic,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Agency Management'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Icon(
            Icons.business_center,
            size: 75,
            color: Colors.pinkAccent,
          ),
          const Center(
            child: Text(
              'Chippi Party Administration',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 25),
          ...roles.map((role) {
            return Card(
              color: const Color(0xFF302047),
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: Icon(
                  role['icon'],
                  color: Colors.pinkAccent,
                  size: 32,
                ),
                title: Text(
                  role['name'],
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(role['description']),
                trailing: const Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                ),
              ),
            );
          }),
          const SizedBox(height: 15),
          const Card(
            color: Color(0xFF302047),
            child: ListTile(
              leading: Icon(
                Icons.analytics,
                color: Colors.amber,
              ),
              title: Text('Commission Overview'),
              subtitle: Text('View commission reports'),
            ),
          ),
        ],
      ),
    );
  }
}
