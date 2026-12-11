
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';

import 'agora_config.dart';
import 'services/agora_token_service.dart';

class AudioRoomScreen extends StatelessWidget {
  const AudioRoomScreen({super.key});

  static const List<int> seatOptions = [3, 5, 10, 16, 20, 30];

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
                    final channelName =
                        'chippi_${DateTime.now().millisecondsSinceEpoch}';

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RoomSeatsScreen(
                          seatCount: count,
                          channelName: channelName,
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
  final String channelName;
  final bool isHost;

  const RoomSeatsScreen({
    super.key,
    required this.seatCount,
    required this.channelName,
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

  late RtcEngine _engine;
  bool _engineInitialized = false;
  bool _joined = false;
  bool _connecting = true;
  String _connectionMessage = 'Connecting to audio room...';

  int _myUid = 0;

  @override
  void initState() {
    super.initState();

    seats = List<String?>.filled(widget.seatCount, null);
    lockedSeats = List<bool>.filled(widget.seatCount, false);
    mutedSeats = List<bool>.filled(widget.seatCount, false);

    _connectAgora();
  }

  Future<void> _connectAgora() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please login first');
      }

      final permission = await Permission.microphone.request();

      if (!permission.isGranted) {
        throw Exception('Microphone permission is required');
      }

      _myUid = user.uid.hashCode & 0x7fffffff;
      if (_myUid == 0) _myUid = 1;

      final tokenData = await AgoraTokenService.getToken(
        channelName: widget.channelName,
        uid: _myUid,
      );

      _engine = createAgoraRtcEngine();

      await _engine.initialize(
        RtcEngineContext(appId: AgoraConfig.appId),
      );

      _engineInitialized = true;

      await _engine.enableAudio();
      await _engine.muteLocalAudioStream(true);

      await _engine.joinChannel(
        token: tokenData['token'] as String,
        channelId: widget.channelName,
        uid: _myUid,
        options: const ChannelMediaOptions(
          channelProfile:
              ChannelProfileType.channelProfileLiveBroadcasting,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
        ),
      );

      if (!mounted) return;

      setState(() {
        _joined = true;
        _connecting = false;
        _connectionMessage = 'Connected to audio room';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _connecting = false;
        _connectionMessage = 'Connection failed: $e';
      });
    }
  }

  Future<void> _leaveAgora() async {
    if (!_engineInitialized) return;

    try {
      if (_joined) {
        await _engine.leaveChannel();
      }
      await _engine.release();
    } catch (_) {}
  }

  Future<void> toggleSeat(int index) async {
    if (seats[index] == myName) {
      setState(() {
        seats[index] = null;
        mutedSeats[index] = false;
      });

      if (_joined) {
        await _engine.muteLocalAudioStream(true);
      }
    } else if (seats[index] == null && !lockedSeats[index]) {
      setState(() {
        seats[index] = myName;
      });

      if (_joined) {
        await _engine.muteLocalAudioStream(false);
      }
    }
  }

  void toggleLock(int index) {
    if (!widget.isHost) return;

    setState(() {
      lockedSeats[index] = !lockedSeats[index];

      if (lockedSeats[index]) {
        if (seats[index] == myName && _joined) {
          _engine.muteLocalAudioStream(true);
        }
        seats[index] = null;
        mutedSeats[index] = false;
      }
    });
  }

  Future<void> toggleMute(int index) async {
    if (!widget.isHost || seats[index] == null) return;

    setState(() {
      mutedSeats[index] = !mutedSeats[index];
    });

    if (seats[index] == myName && _joined) {
      await _engine.muteLocalAudioStream(mutedSeats[index]);
    }
  }

  Future<void> removeUser(int index) async {
    if (!widget.isHost) return;

    if (seats[index] == myName && _joined) {
      await _engine.muteLocalAudioStream(true);
    }

    setState(() {
      seats[index] = null;
      mutedSeats[index] = false;
    });
  }

  @override
  void dispose() {
    _leaveAgora();
    super.dispose();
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
            child: Column(
              children: [
                Text(
                  widget.isHost ? 'HOST ROOM' : 'USER ROOM',
                  style: const TextStyle(
                    color: Colors.pinkAccent,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _connectionMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _joined ? Colors.greenAccent : Colors.orangeAccent,
                  ),
                ),
                if (_connecting)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: CircularProgressIndicator(),
                  ),
              ],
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
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => removeUser(index),
                                  icon: const Icon(
                                    Icons.person_remove,
                                    color: Colors.redAccent,
                                    size: 20,
                                  ),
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
