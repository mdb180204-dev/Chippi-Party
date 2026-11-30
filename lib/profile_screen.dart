
import 'package:flutter/material.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const CircleAvatar(
                radius: 55,
                backgroundColor: Color(0xFF9C27B0),
                child: Icon(
                  Icons.person,
                  size: 65,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 15),
              const Text(
                'Chippi Party User',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'User ID: CP000001',
                style: TextStyle(color: Colors.pinkAccent),
              ),
              const SizedBox(height: 25),
              profileItem(Icons.star, 'Level', 'Level 1'),
              profileItem(Icons.workspace_premium, 'VIP Status', 'Normal'),
              profileItem(Icons.monetization_on, 'Chippi Coin', '0 CC'),
              profileItem(Icons.diamond, 'Diamonds', '0'),
              profileItem(Icons.settings, 'Settings', 'Manage Account'),
              profileItem(Icons.security, 'Privacy', 'Privacy Settings'),
            ],
          ),
        ),
      ),
    );
  }

  Widget profileItem(IconData icon, String title, String value) {
    return Card(
      color: const Color(0xFF302047),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: Colors.pinkAccent),
        title: Text(title),
        trailing: Text(
          value,
          style: const TextStyle(color: Colors.white70),
        ),
      ),
    );
  }
}
