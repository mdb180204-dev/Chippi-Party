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
        scaffoldBackgroundColor: const Color(0xFF130D24),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB34DFF),
          brightness: Brightness.dark,
        ),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chippi Party'),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.mic,
              size: 80,
              color: Color(0xFFE45BFF),
            ),
            const SizedBox(height: 20),
            const Text(
              'Welcome to Chippi Party',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            const Text('Audio & Video Live Rooms'),
            const SizedBox(height: 30),
            ElevatedButton(
              onPressed: () {},
              child: const Text('Explore Rooms'),
            ),
          ],
        ),
      ),
    );
  }
}