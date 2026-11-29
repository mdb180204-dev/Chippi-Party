import 'package:flutter/material.dart';
import 'main_navigation.dart';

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
        useMaterial3: true,
      ),
      home: const MainNavigation(),
    );
  }
}