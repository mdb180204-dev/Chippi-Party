import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';

import 'agora_config.dart';
import 'services/audio_room_service.dart';
import 'services/agora_token_service.dart';

class AudioRoomScreen extends StatefulWidget {
  const AudioRoomScreen({super.key});

  static const List<int> seatOptions = [3, 5, 10, 16, 20, 30];

  @override
  State<AudioRoomScreen> createState() => _AudioRoomScreenState();
}

class _AudioRoomScreenState extends State<AudioRoomScreen> {
  final AudioRoomService _roomService = AudioRoomService();
  final TextEditingController _titleController = TextEditingController();
  int _selectedSeatCount = 16;
  bool _creatingRoom = false;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _createRoom() async {
    if (_creatingRoom) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('রুমের একটি নাম লিখুন।')),
      );
      return;
    }

    setState(() => _creatingRoom = true);
    try {
      final room = await _roomService.createRoom(
        title: title,
        seatCount: _selectedSeatCount,
      );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RoomSeatsScreen(
            seatCount: room.seatCount,
            channelName: room.channelName,
            roomId: room.id,
            isHost: true,
          ),
        ),
      );
      _titleController.clear();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('রুম তৈরি করা যায়নি: $error')),
      );
    } finally {
      if (mounted) setState(() => _creatingRoom = false);
    }
  }

  void _joinRoom(AudioRoomInfo room) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomSeatsScreen(
          seatCount: room.seatCount,
          channelName: room.channelName,
          roomId: room.id,
          isHost: room.hostUid == FirebaseAuth.instance.currentUser?.uid,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: const Text('Audio Rooms'),
        backgroundColor: const Color(0xFF24123D),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF24143B),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.purpleAccent.withOpacity(0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Create Your Audio Room',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleController,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    hintText: 'রুমের নাম লিখুন',
                    counterText: '',
                    filled: true,
                    fillColor: Color(0xFF170D29),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Select Microphone Seats'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AudioRoomScreen.seatOptions.map((count) {
                    return ChoiceChip(
                      label: Text('$count Seats'),
                      selected: _selectedSeatCount == count,
                      onSelected: (_) =>
                          setState(() => _selectedSeatCount = count),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _creatingRoom ? null : _createRoom,
                    icon: _creatingRoom
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add),
                    label: Text(_creatingRoom ? 'Creating...' : 'Create Room'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Live Audio Rooms',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          StreamBuilder<List<AudioRoomInfo>>(
            stream: _roomService.watchActiveRooms(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _roomMessage(
                  'রুমের তালিকা লোড করা যায়নি। Firebase Firestore access rules পরীক্ষা করুন।',
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final rooms = snapshot.data ?? [];
              if (rooms.isEmpty) {
                return _roomMessage('এখনো কোনো চালু অডিও রুম নেই।');
              }
              return Column(
                children: rooms.map((room) {
                  return Card(
                    color: const Color(0xFF2D1948),
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFF4A2674),
                        child: Icon(Icons.mic, color: Colors.pinkAccent),
                      ),
                      title: Text(
                        room.title,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${room.hostName} • ${room.seatCount} seats',
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios,
                        size: 16,
                        color: Colors.pinkAccent,
                      ),
                      onTap: () => _joinRoom(room),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _roomMessage(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF24143B),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white70),
      ),
    );
  }
}

class RoomSeatsScreen extends StatefulWidget {
  final int seatCount;
  final String channelName;
  final String roomId;
  final bool isHost;

  const RoomSeatsScreen({
    super.key,
    required this.seatCount,
    required this.channelName,
    this.roomId = '',
    required this.isHost,
  });

  @override
  State<RoomSeatsScreen> createState() => _RoomSeatsScreenState();
}

class _RoomSeatsScreenState extends State<RoomSeatsScreen> {
  final AudioRoomService _roomService = AudioRoomService();

  String get myName =>
      FirebaseAuth.instance.currentUser?.displayName ?? 'Chippi User';

  late RtcEngine _engine;
  bool _engineInitialized = false;
  bool _joined = false;
  bool _connecting = true;
  String _connectionMessage = 'Connecting to audio room...';

  int _myUid = 0;

  @override
  void initState() {
    super.initState();
    _connectAgora();
  }

  Future<void> _connectAgora() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Please login first');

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
      await _engine.initialize(RtcEngineContext(appId: AgoraConfig.appId));
      _engineInitialized = true;
      await _engine.enableAudio();
      await _engine.muteLocalAudioStream(true);
      await _engine.joinChannel(
        token: tokenData['token'] as String,
        channelId: widget.channelName,
        uid: _myUid,
        options: const ChannelMediaOptions(
          channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
        ),
      );

      if (!mounted) return;
      setState(() {
        _joined = true;
        _connecting = false;
        _connectionMessage = 'Connected to audio room';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _connectionMessage = 'Connection failed: $error';
      });
    }
  }

  // Leaving the room screen only disconnects this device.
  // The Firestore room stays active so the host can re-enter later.
  Future<void> _leaveAgora() async {
    if (!_engineInitialized) return;
    try {
      if (_joined) await _engine.leaveChannel();
      await _engine.release();
    } catch (_) {}
  }

  Future<void> _endRoom() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF24143B),
        title: const Text('End this room?'),
        content: const Text(
          'রুমটি বন্ধ করলে এটি আর Live Audio Rooms তালিকায় দেখা যাবে না।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('End Room'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      await _roomService.closeRoom(widget.roomId);
      await _leaveAgora();
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('রুম বন্ধ করা যায়নি: $error')),
        );
      }
    }
  }

  Future<void> toggleSeat(AudioRoomSeat seat) async {
    try {
      if (seat.occupantUid == FirebaseAuth.instance.currentUser?.uid) {
        await _roomService.leaveSeat(widget.roomId, seat.seatIndex);
        if (_joined) await _engine.muteLocalAudioStream(true);
      } else if (seat.occupantUid == null && !seat.isLocked) {
        await _roomService.claimSeat(widget.roomId, seat.seatIndex);
        if (_joined) await _engine.muteLocalAudioStream(false);
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('সিট নেওয়া যায়নি: $error')),
      );
    }
  }

  Future<void> toggleLock(AudioRoomSeat seat) async {
    if (!widget.isHost) return;
    try {
      await _roomService.setSeatLocked(widget.roomId, seat.seatIndex, !seat.isLocked);
      if (seat.occupantUid == FirebaseAuth.instance.currentUser?.uid && _joined) {
        await _engine.muteLocalAudioStream(true);
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('সিট লক করা যায়নি: $error')),
      );
    }
  }

  Future<void> toggleMyMute(AudioRoomSeat seat) async {
    if (seat.occupantUid != FirebaseAuth.instance.currentUser?.uid) return;
    try {
      final muted = !seat.isMuted;
      await _roomService.setMySeatMuted(widget.roomId, seat.seatIndex, muted);
      if (_joined) await _engine.muteLocalAudioStream(muted);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('মাইক্রোফোন পরিবর্তন করা যায়নি: $error')),
      );
    }
  }

  Future<void> toggleMute(AudioRoomSeat seat) async {
    if (!widget.isHost || seat.occupantUid == null) return;
    try {
      final muted = !seat.isMuted;
      await _roomService.setSeatMuted(widget.roomId, seat.seatIndex, muted);
      if (seat.occupantUid == FirebaseAuth.instance.currentUser?.uid && _joined) {
        await _engine.muteLocalAudioStream(muted);
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('মিউট পরিবর্তন করা যায়নি: $error')),
      );
    }
  }

  Future<void> removeUser(AudioRoomSeat seat) async {
    if (!widget.isHost) return;
    try {
      await _roomService.removeSeatOccupant(widget.roomId, seat.seatIndex);
      if (seat.occupantUid == FirebaseAuth.instance.currentUser?.uid && _joined) {
        await _engine.muteLocalAudioStream(true);
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ব্যবহারকারী সরানো যায়নি: $error')),
      );
    }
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
        actions: [
          if (widget.isHost)
            IconButton(
              tooltip: 'End Room',
              onPressed: _endRoom,
              icon: const Icon(Icons.stop_circle_outlined, color: Colors.redAccent),
            ),
        ],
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
            child: StreamBuilder<List<AudioRoomSeat>>(
              stream: _roomService.watchSeats(widget.roomId),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Center(child: Text('সিট লোড করা যায়নি'));
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final seatMap = <int, AudioRoomSeat>{
                  for (final seat in snapshot.data ?? []) seat.seatIndex: seat,
                };
                return GridView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: widget.seatCount,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisExtent: 165,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemBuilder: (context, index) {
                final seat = seatMap[index] ?? AudioRoomSeat(
                  seatIndex: index, occupantUid: null, occupantName: null,
                  isMuted: false, isLocked: false,
                );
                final isMine = seat.occupantUid == FirebaseAuth.instance.currentUser?.uid;
                final occupied = seat.occupantUid != null;
                final isMuted = seat.isMuted;
                final isLocked = seat.isLocked;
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
                          color: isMuted ? Colors.redAccent : Colors.white,
                          size: 28,
                        ),
                        Text(
                          isLocked
                              ? 'Locked'
                              : seat.occupantName ?? 'Seat ${index + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton(
                          onPressed: (occupied && !isMine) || (isLocked && !isMine)
                              ? null
                              : () => toggleSeat(seat),
                          child: Text(
                            isMine
                                ? 'Leave'
                                : occupied
                                    ? 'Occupied'
                                    : isLocked
                                        ? 'Locked'
                                        : 'Join Seat',
                          ),
                        ),
                        if (isMine)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => toggleMyMute(seat),
                            icon: Icon(
                              isMuted ? Icons.mic_off : Icons.mic,
                              color: isMuted ? Colors.redAccent : Colors.greenAccent,
                              size: 22,
                            ),
                            tooltip: isMuted ? 'Unmute my microphone' : 'Mute my microphone',
                          ),
                        if (widget.isHost)
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 2,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => toggleLock(seat),
                                icon: Icon(
                                  isLocked ? Icons.lock_open : Icons.lock,
                                  color: Colors.orangeAccent,
                                  size: 20,
                                ),
                              ),
                              if (occupied) ...[
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => toggleMute(seat),
                                  icon: Icon(
                                    isMuted ? Icons.mic : Icons.mic_off,
                                    color: Colors.amber,
                                    size: 20,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => removeUser(seat),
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
