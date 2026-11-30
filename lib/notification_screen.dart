
import 'package:flutter/material.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  static const List<Map<String, dynamic>> notifications = [
    {
      'icon': Icons.card_giftcard,
      'title': 'New Gift Received',
      'message': 'You received a new gift!',
    },
    {
      'icon': Icons.mail,
      'title': 'New Message',
      'message': 'You have a new message.',
    },
    {
      'icon': Icons.meeting_room,
      'title': 'Room Invitation',
      'message': 'You are invited to join a live room.',
    },
    {
      'icon': Icons.person_add,
      'title': 'New Follower',
      'message': 'Someone started following you.',
    },
    {
      'icon': Icons.campaign,
      'title': 'System Announcement',
      'message': 'Welcome to Chippi Party!',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: notifications.length,
        itemBuilder: (context, index) {
          final item = notifications[index];

          return Card(
            color: const Color(0xFF302047),
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: Icon(
                item['icon'],
                color: Colors.pinkAccent,
                size: 30,
              ),
              title: Text(
                item['title'],
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(item['message']),
              trailing: const Icon(
                Icons.arrow_forward_ios,
                size: 15,
              ),
            ),
          );
        },
      ),
    );
  }
}
