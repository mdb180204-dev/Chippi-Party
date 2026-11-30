
import 'package:flutter/material.dart';

void main() {
  runApp(const ChippiPartyApp());
}

class ChippiPartyApp extends StatelessWidget {
  const ChippiPartyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Chippi Party',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF120B24),
        primaryColor: const Color(0xFF9C27B0),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB026FF),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Chippi Party 🎉',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.pinkAccent,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_none),
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.account_balance_wallet_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 15),
          const Text(
            'Welcome to Chippi Party',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.purpleAccent,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Live Audio Rooms',
            style: TextStyle(fontSize: 19),
          ),
          const SizedBox(height: 15),
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              padding: const EdgeInsets.all(12),
              children: const [
                RoomCard(title: 'Audio Room', seats: 3),
                RoomCard(title: 'Audio Room', seats: 5),
                RoomCard(title: 'Audio Room', seats: 10),
                RoomCard(title: 'Audio Room', seats: 16),
                RoomCard(title: 'Audio Room', seats: 20),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF24143B),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.search),
            label: 'Search',
          ),
          NavigationDestination(
            icon: Icon(Icons.video_call),
            label: 'Live',
          ),
          NavigationDestination(
            icon: Icon(Icons.mail_outline),
            label: 'Message',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class RoomCard extends StatelessWidget {
  final String title;
  final int seats;

  const RoomCard({
    super.key,
    required this.title,
    required this.seats,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF302047),
      margin: const EdgeInsets.all(8),
      child: InkWell(
        onTap: () {},
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.mic,
              size: 40,
              color: Colors.pinkAccent,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text('$seats Microphone Seats'),
          ],
        ),
      ),
    );
  }
}
