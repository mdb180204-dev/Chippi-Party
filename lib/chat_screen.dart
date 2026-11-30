
import 'package:flutter/material.dart';

class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key});

  static const List<Map<String, dynamic>> chats = [
    {
      'name': 'Chippi User 1',
      'message': 'Hello! How are you?',
      'time': '10:30 AM',
      'online': true,
    },
    {
      'name': 'Chippi User 2',
      'message': 'Thank you for the gift!',
      'time': '09:45 AM',
      'online': true,
    },
    {
      'name': 'Chippi User 3',
      'message': 'Join my live room!',
      'time': 'Yesterday',
      'online': false,
    },
    {
      'name': 'Chippi User 4',
      'message': 'Nice to meet you!',
      'time': 'Yesterday',
      'online': false,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Messages 💬'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: chats.length,
        itemBuilder: (context, index) {
          final chat = chats[index];

          return Card(
            color: const Color(0xFF302047),
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: Stack(
                children: [
                  const CircleAvatar(
                    backgroundColor: Color(0xFF9C27B0),
                    child: Icon(Icons.person, color: Colors.white),
                  ),
                  if (chat['online'])
                    const Positioned(
                      right: 0,
                      bottom: 0,
                      child: CircleAvatar(
                        radius: 5,
                        backgroundColor: Colors.green,
                      ),
                    ),
                ],
              ),
              title: Text(
                chat['name'],
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(chat['message']),
              trailing: Text(
                chat['time'],
                style: const TextStyle(fontSize: 11),
              ),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatConversationScreen(
                      userName: chat['name'],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class ChatConversationScreen extends StatelessWidget {
  final String userName;

  const ChatConversationScreen({
    super.key,
    required this.userName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: Text(userName),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: Column(
        children: [
          const Expanded(
            child: Center(
              child: Text(
                'Start your conversation!',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(
                      Icons.image,
                      color: Colors.pinkAccent,
                    ),
                  ),
                  const Expanded(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Write a message...',
                        filled: true,
                        fillColor: Color(0xFF302047),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(
                      Icons.send,
                      color: Colors.pinkAccent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
