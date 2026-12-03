
import 'package:flutter/material.dart';

class AudioRoomScreen extends StatelessWidget {
  const AudioRoomScreen({super.key});

  static const List<int> seatOptions = [3, 5, 10, 16, 20];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Chippi Party Audio Room'),
        backgroundColor: const Color(0xFF24143B),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text(
              'Choose Microphone Seats',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: Colors.pinkAccent,
              ),
            ),
            const SizedBox(height: 25),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                children: seatOptions.map((seats) {
                  return Card(
                    color: const Color(0xFF302047),
                    child: InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                RoomSeatsScreen(seatCount: seats),
                          ),
                        );
                      },
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.mic,
                              color: Colors.pinkAccent,
                              size: 38,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '$seats Seats',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RoomSeatsScreen extends StatefulWidget {
  final int seatCount;

  const RoomSeatsScreen({
    super.key,
    required this.seatCount,
  });

  @override
  State<RoomSeatsScreen> createState() => _RoomSeatsScreenState();
}

class _RoomSeatsScreenState extends State<RoomSeatsScreen> {
  late List<String?> seats;

  final String myName = 'Chippi User';

  @override
  void initState() {
    super.initState();
    seats = List<String?>.filled(widget.seatCount, null);
  }

  void toggleSeat(int index) {
    setState(() {
      if (seats[index] == myName) {
        seats[index] = null;
      } else if (seats[index] == null &&
          !seats.contains(myName)) {
        seats[index] = myName;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: Text('${widget.seatCount} Microphone Seats'),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: widget.seatCount,
        gridDelegate:
            const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 15,
          crossAxisSpacing: 15,
        ),
        itemBuilder: (context, index) {
          final occupied = seats[index] != null;

          return InkWell(
            onTap: () => toggleSeat(index),
            child: Container(
              decoration: BoxDecoration(
                color: occupied
                    ? const Color(0xFF633B83)
                    : const Color(0xFF302047),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: occupied
                      ? Colors.pinkAccent
                      : Colors.purpleAccent,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    occupied ? Icons.mic : Icons.mic_none,
                    color: Colors.pinkAccent,
                    size: 28,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    occupied ? seats[index]! : 'Seat ${index + 1}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
