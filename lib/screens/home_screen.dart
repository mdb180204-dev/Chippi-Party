import 'package:flutter/material.dart';
import '../audio_room.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const Color _background = Color(0xFF120B24);
  static const Color _panel = Color(0xFF24143B);
  static const Color _pink = Color(0xFFFF4FA3);
  static const Color _gold = Color(0xFFFFC45C);

  void _openAudioRooms(BuildContext context, {String category = 'Chippi Room'}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AudioRoomScreen(initialCategory: category),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                gradient: const LinearGradient(
                  colors: [_pink, Color(0xFF8C55FF)],
                ),
              ),
              alignment: Alignment.center,
              child: const Text(
                'CP',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Chippi Party',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () {},
            icon: const Icon(Icons.notifications_none_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF7133B7),
                  Color(0xFFB52F83),
                  Color(0xFF38206F),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x554F1A83),
                  blurRadius: 22,
                  offset: Offset(0, 9),
                ),
              ],
            ),
            child: Stack(
              children: [
                const Positioned(
                  right: -5,
                  top: 0,
                  child: Icon(
                    Icons.graphic_eq_rounded,
                    size: 92,
                    color: Color(0x33FFFFFF),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x33FFFFFF),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Text(
                        'YOUR VOICE. YOUR PARTY.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 13),
                    const Text(
                      'Meet friends and\nshare the moment',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        height: 1.12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Join a voice room, make new friends, and have fun.',
                      style: TextStyle(
                        color: Color(0xFFEEDFFF),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 17),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _gold,
                        foregroundColor: const Color(0xFF32144F),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 17,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      onPressed: () => _openAudioRooms(context),
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      label: const Text(
                        'Create Audio Room',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 23),
          const Text(
            'Room Categories',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: _categoryCard(
                  context,
                  'Boss Room',
                  Icons.workspace_premium_rounded,
                  _gold,
                  const Color(0xFF53351E),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _categoryCard(
                  context,
                  'Chippi Room',
                  Icons.mic_rounded,
                  _pink,
                  const Color(0xFF55234F),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _categoryCard(
                  context,
                  'Birthday Room',
                  Icons.cake_rounded,
                  const Color(0xFFB58CFF),
                  const Color(0xFF39275E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF70459A)),
            ),
            child: const Row(
              children: [
                Icon(Icons.headset_mic_rounded, color: _pink, size: 25),
                SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Only voice, all the fun',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Find your people in Chippi Party audio rooms.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded,
                    color: Color(0xFFFF83BE), size: 15),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryCard(
    BuildContext context,
    String title,
    IconData icon,
    Color accent,
    Color background,
  ) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openAudioRooms(context, category: title),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: .55)),
          ),
          child: Column(
            children: [
              Icon(icon, color: accent, size: 25),
              const SizedBox(height: 8),
              Text(
                title.replaceAll(' Room', ''),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
