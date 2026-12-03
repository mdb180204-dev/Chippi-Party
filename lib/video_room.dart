
import 'package:flutter/material.dart';

class VideoRoomScreen extends StatefulWidget {
  const VideoRoomScreen({super.key});

  @override
  State<VideoRoomScreen> createState() => _VideoRoomScreenState();
}

class _VideoRoomScreenState extends State<VideoRoomScreen> {
  bool micMuted = false;
  bool cameraOff = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Chippi Party Live Video'),
        backgroundColor: const Color(0xFF24143B),
        actions: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 15),
          const Text(
            'LIVE NOW 🔴',
            style: TextStyle(
              color: Colors.pinkAccent,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 15),
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              padding: const EdgeInsets.all(12),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              children: [
                VideoSeat(
                  name: 'Host',
                  icon: cameraOff ? Icons.videocam_off : Icons.person,
                ),
                const VideoSeat(
                  name: 'Guest 1',
                  icon: Icons.person,
                ),
                const VideoSeat(
                  name: 'Guest 2',
                  icon: Icons.person,
                ),
                const VideoSeat(
                  name: 'Guest 3',
                  icon: Icons.person,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(15),
            color: const Color(0xFF24143B),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                controlButton(
                  micMuted ? Icons.mic_off : Icons.mic,
                  micMuted ? 'Unmute' : 'Mic',
                  () {
                    setState(() {
                      micMuted = !micMuted;
                    });
                  },
                ),
                controlButton(
                  cameraOff ? Icons.videocam_off : Icons.videocam,
                  cameraOff ? 'Camera On' : 'Camera',
                  () {
                    setState(() {
                      cameraOff = !cameraOff;
                    });
                  },
                ),
                controlButton(
                  Icons.card_giftcard,
                  'Gift',
                  () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Gift feature coming soon!'),
                      ),
                    );
                  },
                ),
                controlButton(
                  Icons.call_end,
                  'Leave',
                  () {
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget controlButton(
    IconData icon,
    String label,
    VoidCallback onPressed,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: onPressed,
          icon: Icon(
            icon,
            color: label == 'Leave'
                ? Colors.red
                : Colors.pinkAccent,
            size: 28,
          ),
        ),
        Text(label),
      ],
    );
  }
}

class VideoSeat extends StatelessWidget {
  final String name;
  final IconData icon;

  const VideoSeat({
    super.key,
    required this.name,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF302047),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.purpleAccent,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 55,
            color: Colors.pinkAccent,
          ),
          const SizedBox(height: 10),
          Text(name),
        ],
      ),
    );
  }
}
