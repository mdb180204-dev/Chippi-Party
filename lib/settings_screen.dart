
import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Settings ⚙️'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          settingItem(Icons.person, 'Account Settings'),
          settingItem(Icons.language, 'Language'),
          settingItem(Icons.lock, 'Privacy & Security'),
          settingItem(Icons.volume_up, 'Sound Settings'),
          settingItem(Icons.notifications, 'Notification Settings'),
          settingItem(Icons.help, 'Help & Support'),
          settingItem(Icons.info, 'About Chippi Party'),
          const SizedBox(height: 20),
          Card(
            color: const Color(0xFF542047),
            child: ListTile(
              leading: const Icon(
                Icons.logout,
                color: Colors.white,
              ),
              title: const Text(
                'Logout',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () {},
            ),
          ),
        ],
      ),
    );
  }

  Widget settingItem(IconData icon, String title) {
    return Card(
      color: const Color(0xFF302047),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(
          icon,
          color: Colors.pinkAccent,
          size: 28,
        ),
        title: Text(title),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          size: 15,
        ),
        onTap: () {},
      ),
    );
  }
}
