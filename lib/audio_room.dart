import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';

import 'agora_config.dart';
import 'services/audio_room_service.dart';
import 'services/agora_token_service.dart';
import 'room_tools.dart';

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
        const SnackBar(content: Text('Please enter a room name.')),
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
        SnackBar(content: Text('Could not create room: $error')),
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
              border: Border.all(color: Colors.purpleAccent.withValues(alpha: 0.5)),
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
                    hintText: 'Enter room name',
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
                  'Could not load rooms. Please check your internet connection and Firestore access rules.',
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
                return _roomMessage('There are no active audio rooms yet.');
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

class _RoomSeatsScreenState extends State<RoomSeatsScreen> with WidgetsBindingObserver {
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _seatSubscription;
  Timer? _presenceTimer;
  int? _mySeatNumber;
  final AudioRoomService _roomService = AudioRoomService();
  bool _micEnabled = false;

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
    WidgetsBinding.instance.addObserver(this);
    _startRoomPresence();
    _watchRoomSeats();
    _connectAgora();
  }

  Future<void> _startRoomPresence() async {
    if (widget.roomId.isEmpty) return;
    try {
      await _roomService.joinRoomPresence(widget.roomId);
      _presenceTimer = Timer.periodic(const Duration(seconds: 45), (_) {
        _roomService.touchRoomPresence(widget.roomId).catchError((Object error) {
          debugPrint('Room presence update failed: $error');
        });
      });
    } catch (error) {
      debugPrint('Could not register room presence: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.roomId.isNotEmpty) {
      _roomService.touchRoomPresence(widget.roomId).catchError((Object error) {
        debugPrint('Room presence resume failed: $error');
      });
    }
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
      await _engine.muteLocalAudioStream(_mySeatNumber == null || !_micEnabled);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _connectionMessage = 'Connection failed: $error';
      });
    }
  }

  void _watchRoomSeats() {
    if (widget.roomId.isEmpty) return;
    _seatSubscription = _roomService.watchSeats(widget.roomId).listen((snapshot) async {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      int? mySeat;
      bool muted = true;
      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['uid'] == uid) {
          mySeat = (data['seatNumber'] as num?)?.toInt();
          muted = data['muted'] != false;
          break;
        }
      }
      if (!mounted) return;
      setState(() {
        _mySeatNumber = mySeat;
        _micEnabled = mySeat != null && !muted;
      });
      if (_engineInitialized && _joined) {
        await _engine.muteLocalAudioStream(mySeat == null || muted);
      }
    }, onError: (Object error) {
      if (mounted) {
        setState(() => _connectionMessage = 'Seat sync failed: $error');
      }
    });
  }

  Future<void> _toggleRoomMic() async {
    final seat = _mySeatNumber;
    if (seat == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('আগে একটি মাইক্রোফোন সিটে Join করুন।')),
      );
      return;
    }
    final nextMuted = _micEnabled;
    try {
      await _roomService.setOwnSeatMuted(widget.roomId, seat, nextMuted);
      if (_engineInitialized && _joined) {
        await _engine.muteLocalAudioStream(nextMuted);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Mic control failed: $error')),
        );
      }
    }
  }

  Future<void> _toggleSeat(int seatNumber, Map<String, dynamic>? data) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      if (data?['uid'] == uid) {
        await _roomService.leaveSeat(widget.roomId, seatNumber);
      } else if (data == null || data['uid'] == null) {
        await _roomService.joinSeat(widget.roomId, seatNumber);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('এই সিটটি অন্য সদস্য ব্যবহার করছেন।')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$error')),
        );
      }
    }
  }

  Future<void> _hostSeatAction(String action, int seatNumber) async {
    if (!widget.isHost) return;
    try {
      if (action == 'lock') {
        final doc = _roomService.seats(widget.roomId).doc('$seatNumber');
        final snap = await doc.get();
        await _roomService.setSeatLocked(
          widget.roomId,
          seatNumber,
          snap.data()?['locked'] != true,
        );
      } else if (action == 'mute') {
        final doc = _roomService.seats(widget.roomId).doc('$seatNumber');
        final snap = await doc.get();
        await _roomService.setSeatMuted(
          widget.roomId,
          seatNumber,
          snap.data()?['muted'] != true,
        );
      } else if (action == 'remove') {
        await _roomService.removeSeatMember(widget.roomId, seatNumber);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Host control failed: $error')),
        );
      }
    }
  }

  Future<void> _leaveAgora() async {
    // Leaving the screen must not close the room. The host can return later.
    if (!_engineInitialized) return;
    try {
      if (_joined) await _engine.leaveChannel();
      await _engine.release();
    } catch (_) {}
  }


  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _presenceTimer?.cancel();
    _seatSubscription?.cancel();
    _roomService.leaveRoomPresence(widget.roomId).catchError((Object error) {
      debugPrint('Could not clear room presence: $error');
    });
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
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        'Room ID: ${widget.roomId}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Copy Room ID',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.copy, color: Colors.pinkAccent, size: 19),
                      onPressed: widget.roomId.isEmpty ? null : () async {
                        await Clipboard.setData(ClipboardData(text: widget.roomId));
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Room ID copied.')),
                        );
                      },
                    ),
                  ],
                ),
                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: _roomService.room(widget.roomId).snapshots(),
                  builder: (context, snapshot) {
                    final announcement = snapshot.data?.data()?['announcement'] as String?;
                    if (announcement == null || announcement.trim().isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4A2674),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.pinkAccent.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.campaign, color: Colors.amberAccent, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              announcement,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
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
          const SizedBox(height: 4),
          RoomToolsBar(roomId: widget.roomId, isHost: widget.isHost, micEnabled: _micEnabled, onToggleMic: _toggleRoomMic),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _roomService.watchSeats(widget.roomId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Seat data error: ${snapshot.error}', style: const TextStyle(color: Colors.white70)));
                }
                final seatMap = <int, Map<String, dynamic>>{};
                for (final doc in snapshot.data?.docs ?? []) {
                  final data = doc.data();
                  final number = (data['seatNumber'] as num?)?.toInt();
                  if (number != null) seatMap[number] = data;
                }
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
                    final number = index + 1;
                    final data = seatMap[number];
                    final uid = data?['uid'] as String?;
                    final occupied = uid != null && uid.isNotEmpty;
                    final locked = data?['locked'] == true;
                    final muted = data?['muted'] != false;
                    final mine = uid == FirebaseAuth.instance.currentUser?.uid;
                    return Card(
                      color: const Color(0xFF2A1745),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: mine ? Colors.pinkAccent : Colors.deepPurpleAccent),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Icon(
                              locked ? Icons.lock : muted ? Icons.mic_off : Icons.mic,
                              color: locked ? Colors.orangeAccent : muted ? Colors.white70 : Colors.greenAccent,
                              size: 28,
                            ),
                            Text(
                              locked ? 'Locked' : occupied ? (data?['name'] as String? ?? 'Member') : 'Seat $number',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                            if (mine)
                              TextButton(
                                onPressed: () => _toggleSeat(number, data),
                                child: const Text('Leave Seat'),
                              )
                            else
                              TextButton(
                                onPressed: locked || occupied ? null : () => _toggleSeat(number, data),
                                child: Text(locked ? 'Locked' : occupied ? 'Occupied' : 'Join Seat'),
                              ),
                            if (widget.isHost)
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 0,
                                children: [
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: locked ? 'Unlock seat' : 'Lock seat',
                                    onPressed: () => _hostSeatAction('lock', number),
                                    icon: Icon(locked ? Icons.lock_open : Icons.lock, color: Colors.orangeAccent, size: 20),
                                  ),
                                  if (occupied) ...[
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: muted ? 'Unmute member' : 'Mute member',
                                      onPressed: () => _hostSeatAction('mute', number),
                                      icon: Icon(muted ? Icons.mic : Icons.mic_off, color: Colors.amber, size: 20),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Remove member',
                                      onPressed: () => _hostSeatAction('remove', number),
                                      icon: const Icon(Icons.person_remove, color: Colors.redAccent, size: 20),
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
