
import 'package:flutter/material.dart';

class AudioRoomScreen extends StatelessWidget {
  const AudioRoomScreen({super.key});

  static const List<int> seatOptions = [3, 5, 10, 16, 20];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Create Audio Room'),
        backgroundColor: const Color(0xFF24123D),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select Microphone Seats',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: seatOptions.map((count) {
                return ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RoomSeatsScreen(
                          seatCount: count,
                          isHost: true,
                        ),
                      ),
                    );
                  },
                  child: Text('$count Seats'),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class RoomSeatsScreen extends StatefulWidget {
  final int seatCount;
  final bool isHost;

  const RoomSeatsScreen({
    super.key,
    required this.seatCount,
    required this.isHost,
  });

  @override
  State<RoomSeatsScreen> createState() => _RoomSeatsScreenState();
}

class _RoomSeatsScreenState extends State<RoomSeatsScreen> {
  late List<String?> seats;
  late List<bool> lockedSeats;
  late List<bool> mutedSeats;

  final String myName = 'Chippi User';

  @override
  void initState() {
    super.initState();
    seats = List<String?>.filled(widget.seatCount, null);
    lockedSeats = List<bool>.filled(widget.seatCount, false);
    mutedSeats = List<bool>.filled(widget.seatCount, false);
  }

  void toggleSeat(int index) {
    setState(() {
      if (seats[index] == myName) {
        seats[index] = null;
        mutedSeats[index] = false;
      } else if (seats[index] == null && !lockedSeats[index]) {
        seats[index] = myName;
      }
    });
  }

  void toggleLock(int index) {
    if (!widget.isHost) return;

    setState(() {
      lockedSeats[index] = !lockedSeats[index];

      if (lockedSeats[index]) {
        seats[index] = null;
        mutedSeats[index] = false;
      }
    });
  }

  void toggleMute(int index) {
    if (!widget.isHost || seats[index] == null) return;

    setState(() {
      mutedSeats[index] = !mutedSeats[index];
    });
  }

  void removeUser(int index) {
    if (!widget.isHost) return;

    setState(() {
      seats[index] = null;
      mutedSeats[index] = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: Text('${widget.seatCount} Seat Audio Room'),
        backgroundColor: const Color(0xFF24123D),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              widget.isHost ? 'HOST ROOM' : 'USER ROOM',
              style: const TextStyle(
                color: Colors.pinkAccent,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: widget.seatCount,
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisExtent: 165,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemBuilder: (context, index) {
                final occupied = seats[index] != null;
                final isMuted = mutedSeats[index];
                final isLocked = lockedSeats[index];

                return Card(
                  color: const Color(0xFF2A1745),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: occupied
                          ? Colors.pinkAccent
                          : Colors.deepPurpleAccent,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Icon(
                          isMuted
                              ? Icons.mic_off
                              : isLocked
                                  ? Icons.lock
                                  : occupied
                                      ? Icons.mic
                                      : Icons.mic_none,
                          color: isMuted
                              ? Colors.redAccent
                              : Colors.white,
                          size: 28,
                        ),
                        Text(
                          isLocked
                              ? 'Locked'
                              : seats[index] ?? 'Seat ${index + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton(
                          onPressed: occupied && seats[index] != myName
                              ? null
                              : isLocked
                                  ? null
                                  : () => toggleSeat(index),
                          child: Text(
                            seats[index] == myName
                                ? 'Leave'
                                : occupied
                                    ? 'Occupied'
                                    : isLocked
                                        ? 'Locked'
                                        : 'Join Seat',
                          ),
                        ),
                        if (widget.isHost)
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 2,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => toggleLock(index),
                                icon: Icon(
                                  isLocked
                                      ? Icons.lock_open
                                      : Icons.lock,
                                  color: Colors.orangeAccent,
                                  size: 20,
                                ),
                                tooltip: isLocked ? 'Unlock' : 'Lock',
                              ),
                              if (occupied) ...[
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => toggleMute(index),
                                  icon: Icon(
                                    isMuted ? Icons.mic : Icons.mic_off,
                                    color: Colors.amber,
                                    size: 20,
                                  ),
                                  tooltip: isMuted ? 'Unmute' : 'Mute',
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => removeUser(index),
                                  icon: const Icon(
                                    Icons.person_remove,
                                    color: Colors.redAccent,
                                    size: 20,
                                  ),
                                  tooltip: 'Remove User',
                                ),
                              ],
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
