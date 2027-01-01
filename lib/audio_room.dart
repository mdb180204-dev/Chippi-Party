import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';

import 'agora_config.dart';
import 'services/audio_room_service.dart';
import 'widgets/colorful_public_id.dart';
import 'services/agora_token_service.dart';

class AudioRoomScreen extends StatefulWidget {
  final String initialCategory;
  const AudioRoomScreen({super.key, this.initialCategory = 'Chippi Room'});

  static const List<int> seatOptions = [3, 5, 10, 16, 20, 30];

  @override
  State<AudioRoomScreen> createState() => _AudioRoomScreenState();
}

class _AudioRoomScreenState extends State<AudioRoomScreen> {
  final AudioRoomService _roomService = AudioRoomService();
  final TextEditingController _titleController = TextEditingController();
  int _selectedSeatCount = 16;
  late String _selectedCategory;
  bool _creatingRoom = false;

  @override
  void initState() {
    super.initState();
    _selectedCategory = const ['Boss Room', 'Chippi Room', 'Birthday Room'].contains(widget.initialCategory)
        ? widget.initialCategory
        : 'Chippi Room';
  }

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
        category: _selectedCategory,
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
            publicRoomId: room.publicRoomId,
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
          publicRoomId: room.publicRoomId,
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
                const Text('Room Category'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _selectedCategory,
                  decoration: const InputDecoration(filled: true, fillColor: Color(0xFF170D29), border: OutlineInputBorder()),
                  items: const ['Boss Room', 'Chippi Room', 'Birthday Room'].map((category) => DropdownMenuItem(value: category, child: Text(category))).toList(),
                  onChanged: (value) { if (value != null) setState(() => _selectedCategory = value); },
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
              const categories = ['Boss Room', 'Chippi Room', 'Birthday Room'];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: categories.map((category) {
                  final categoryRooms = rooms.where((room) => room.category == category).toList();
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.fromLTRB(2, 14, 2, 8), child: Text(category, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.pinkAccent))),
                    if (categoryRooms.isEmpty) _roomMessage('No $category rooms yet.'),
                    ...categoryRooms.map((room) {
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
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${room.hostName} • ${room.seatCount} seats'),
                          const SizedBox(height: 3),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Room ID: '),
                              Flexible(child: ColorfulPublicId(
                                value: room.publicRoomId,
                                fontSize: 12,
                              )),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                                padding: EdgeInsets.zero,
                                tooltip: 'Copy Room ID',
                                icon: const Icon(Icons.copy, size: 14, color: Colors.pinkAccent),
                                onPressed: () async {
                                  await Clipboard.setData(ClipboardData(text: room.publicRoomId));
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Room ID copied')),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios,
                        size: 16,
                        color: Colors.pinkAccent,
                      ),
                      onTap: () => _joinRoom(room),
                    ),
                  );
                    }),
                  ]);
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
  final String publicRoomId;
  final bool isHost;

  const RoomSeatsScreen({super.key, required this.seatCount, required this.channelName, required this.roomId, required this.publicRoomId, required this.isHost});

  @override
  State<RoomSeatsScreen> createState() => _RoomSeatsScreenState();
}

class _RoomSeatsScreenState extends State<RoomSeatsScreen> {
  final AudioRoomService _service = AudioRoomService();
  final TextEditingController _messageController = TextEditingController();
  late RtcEngine _engine;
  bool _engineInitialized = false, _joined = false, _connecting = true;
  bool _isOwner = false, _isAdmin = false;
  bool _speakerEnabled = true;
  String _connectionMessage = 'Connecting to audio room...';
  int _myUid = 0;
  final Map<int, double> _voiceLevels = <int, double>{};
  final Map<int, DateTime> _voiceLastUpdated = <int, DateTime>{};
  Timer? _voiceCleanupTimer;
  String get _myId => FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _voiceCleanupTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final now = DateTime.now();
      final stale = _voiceLastUpdated.entries
          .where((entry) => now.difference(entry.value).inMilliseconds > 700)
          .map((entry) => entry.key)
          .toList();
      if (stale.isEmpty || !mounted) return;
      setState(() {
        for (final uid in stale) {
          _voiceLastUpdated.remove(uid);
          _voiceLevels.remove(uid);
        }
      });
    });
    _connectAgora();
  }

  Future<void> _loadPermissions() async {
    try {
      final owner = await _service.isRoomOwner(widget.roomId);
      final admin = await _service.isRoomAdmin(widget.roomId);
      if (mounted) setState(() { _isOwner = owner; _isAdmin = admin; });
    } catch (_) {}
  }

  Future<void> _connectAgora() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Please login first');
      // Enforce active room kicks before requesting an Agora token or joining the channel.
      await _service.ensureNotKicked(widget.roomId);
      final permission = await Permission.microphone.request();
      if (!permission.isGranted) throw Exception('Microphone permission is required');
      _myUid = user.uid.hashCode & 0x7fffffff;
      if (_myUid == 0) _myUid = 1;
      final tokenData = await AgoraTokenService.getToken(channelName: widget.channelName, uid: _myUid);
      _engine = createAgoraRtcEngine();
      await _engine.initialize(RtcEngineContext(appId: AgoraConfig.appId));
      _engineInitialized = true;
      _engine.registerEventHandler(RtcEngineEventHandler(
        onAudioVolumeIndication: (
          RtcConnection connection,
          List<AudioVolumeInfo> speakers,
          int speakerNumber,
          int totalVolume,
        ) {
          if (!mounted) return;
          final now = DateTime.now();
          setState(() {
            for (final speaker in speakers) {
              final reportedUid = speaker.uid ?? 0;
              final uid = reportedUid == 0 ? _myUid : reportedUid;
              final rawVolume = (speaker.volume ?? 0).clamp(0, 255).toDouble();
              final level = rawVolume < 9 ? 0.0 : rawVolume / 255.0;
              if (level == 0) {
                _voiceLevels.remove(uid);
                _voiceLastUpdated.remove(uid);
              } else {
                _voiceLevels[uid] = level;
                _voiceLastUpdated[uid] = now;
              }
            }
          });
        },
      ));
      await _engine.enableAudio();
      await _engine.enableAudioVolumeIndication(
        interval: 200,
        smooth: 3,
        reportVad: true,
      );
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
      setState(() { _joined = true; _connecting = false; _connectionMessage = 'Connected to audio room'; });
    } catch (error) {
      if (mounted) setState(() { _connecting = false; _connectionMessage = 'Connection failed: ' + error.toString(); });
    }
  }

  Future<void> _leaveAgora() async {
    if (!_engineInitialized) return;
    try {
      if (_joined) await _engine.leaveChannel();
      await _engine.release();
    } catch (_) {}
  }

  Future<void> _showKickOptions(String uid, String name) async {
    const options = ['5 minutes', '1 hour', '1 day', '1 month', 'Permanent'];
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF24143B),
      builder: (ctx) => SafeArea(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(padding: EdgeInsets.all(16), child: Text('Select Kick Duration', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
          for (final option in options)
            ListTile(
              leading: Icon(option == 'Permanent' ? Icons.block : Icons.timer, color: option == 'Permanent' ? Colors.redAccent : Colors.pinkAccent),
              title: Text(option),
              onTap: () => Navigator.pop(ctx, option),
            ),
        ],
      )),
    );
    if (selected == null) return;
    try {
      await _service.kickUser(widget.roomId, targetUid: uid, targetName: name, duration: selected);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(name + ' kicked: ' + selected)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kick failed: ' + e.toString())));
    }
  }

  Future<void> _manageAdmins() async {
    final uidController = TextEditingController();
    final nameController = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF24143B),
        title: const Text('Room Admins'),
        content: SizedBox(width: double.maxFinite, child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StreamBuilder(
              stream: _service.watchAdmins(widget.roomId),
              builder: (context, snapshot) {
                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) return const Text('No Admins appointed yet.');
                return Flexible(child: ListView(shrinkWrap: true, children: docs.map((doc) {
                  final data = doc.data();
                  return ListTile(
                    dense: true,
                    title: Text(data['name'] as String? ?? 'Chippi User'),
                    subtitle: Text(doc.id, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      icon: const Icon(Icons.remove_circle, color: Colors.redAccent),
                      onPressed: () async {
                        try { await _service.removeAdmin(widget.roomId, doc.id); }
                        catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
                      },
                    ),
                  );
                }).toList()));
              },
            ),
            const Divider(),
            TextField(controller: uidController, decoration: const InputDecoration(labelText: 'User ID (UID)')),
            TextField(controller: nameController, decoration: const InputDecoration(labelText: 'User name')),
          ],
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton(
            onPressed: () async {
              final uid = uidController.text.trim(), name = nameController.text.trim();
              if (uid.isEmpty || name.isEmpty) return;
              try {
                await _service.appointAdmin(widget.roomId, userId: uid, name: name);
                uidController.clear(); nameController.clear();
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
              }
            },
            child: const Text('Appoint Admin'),
          ),
        ],
      ),
    );
    uidController.dispose(); nameController.dispose();
  }

  Future<void> _showKickList() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF24143B),
        title: const Text('Kicked Members'),
        content: SizedBox(width: double.maxFinite, child: StreamBuilder(
          stream: _service.watchKicks(widget.roomId),
          builder: (context, snapshot) {
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) return const Text('No kick records.');
            return ListView(shrinkWrap: true, children: docs.map((doc) {
              final data = doc.data();
              return ListTile(
                title: Text(data['name'] as String? ?? 'Chippi User'),
                subtitle: Text(data['duration'] as String? ?? ''),
                trailing: IconButton(
                  tooltip: 'Remove Kick',
                  icon: const Icon(Icons.lock_open, color: Colors.greenAccent),
                  onPressed: () async {
                    try { await _service.unkickUser(widget.roomId, doc.id); }
                    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
                  },
                ),
              );
            }).toList());
          },
        )),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }

  Future<void> _sendRoomMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;
    _messageController.clear();
    try {
      await _service.sendMessage(widget.roomId, message);
    } catch (e) {
      if (mounted) {
        _messageController.text = message;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Message could not be sent: $e')),
        );
      }
    }
  }

  Future<void> _joinSeat(int seat) async {
    try {
      await _service.joinSeat(widget.roomId, seat);
      if (_joined) await _engine.muteLocalAudioStream(false);
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  Future<void> _leaveSeat(int seat) async {
    try {
      await _service.leaveSeat(widget.roomId, seat);
      if (_joined) await _engine.muteLocalAudioStream(true);
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  Future<void> _toggleLock(int seat, bool locked) async {
    try { await _service.setSeatLocked(widget.roomId, seat, !locked); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  Future<void> _toggleMute(int seat, bool muted, String uid) async {
    try {
      await _service.setSeatMuted(widget.roomId, seat, !muted);
      if (uid == _myId && _joined) await _engine.muteLocalAudioStream(!muted);
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _voiceCleanupTimer?.cancel();
    _voiceLevels.clear();
    _voiceLastUpdated.clear();
    _leaveAgora();
    super.dispose();
  }

  int _agoraUidForFirebaseUid(String uid) {
    final value = uid.hashCode & 0x7fffffff;
    return value == 0 ? 1 : value;
  }

  Widget _voiceWave(int agoraUid, double tileHeight) {
    final level = (_voiceLevels[agoraUid] ?? 0).clamp(0.0, 1.0);
    if (level <= 0 || tileHeight < 58) return const SizedBox(height: 2);
    const pattern = <double>[0.35, 0.62, 1.0, 0.68, 0.42];
    return SizedBox(
      height: 16,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(pattern.length, (index) {
          final height = 3.0 + (level * 12.0 * pattern[index]);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: 2.5,
            height: height,
            margin: const EdgeInsets.symmetric(horizontal: 1.2),
            decoration: BoxDecoration(
              color: index == 2 ? Colors.amberAccent : Colors.pinkAccent,
              borderRadius: BorderRadius.circular(3),
              boxShadow: [
                BoxShadow(
                  color: Colors.pinkAccent.withValues(alpha: 0.55),
                  blurRadius: 4,
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Future<void> _sendQuickMessage(String value) async {
    try {
      await _service.sendMessage(widget.roomId, value);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Message could not be sent: ' + e.toString())),
        );
      }
    }
  }

  Future<void> _toggleSpeaker() async {
    final next = !_speakerEnabled;
    try {
      if (_engineInitialized) await _engine.setEnableSpeakerphone(next);
      if (mounted) setState(() => _speakerEnabled = next);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Speaker setting failed: ' + e.toString())),
      );
    }
  }

  void _showEmojiPicker() {
    const emojis = ['😀', '😍', '🥰', '👏', '❤️', '🎉', '🌹', '🔥', '👍', '😂'];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF24143B),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            alignment: WrapAlignment.spaceEvenly,
            spacing: 14,
            runSpacing: 14,
            children: emojis.map((emoji) => InkWell(
              onTap: () {
                Navigator.pop(sheetContext);
                _sendQuickMessage(emoji);
              },
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(emoji, style: const TextStyle(fontSize: 28)),
              ),
            )).toList(),
          ),
        ),
      ),
    );
  }

  void _showMoreOptions() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF24143B),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Text('Room Tools', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline, color: Colors.pinkAccent),
              title: const Text('Room Information'),
              subtitle: Text('Room ID: ' + widget.publicRoomId),
              onTap: () {
                Navigator.pop(sheetContext);
                Clipboard.setData(ClipboardData(text: widget.publicRoomId));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Room ID copied.')));
              },
            ),
            ListTile(
              leading: const Icon(Icons.music_note, color: Colors.pinkAccent),
              title: const Text('Music'),
              onTap: () {
                Navigator.pop(sheetContext);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Music controls will be added after the room layout is approved.')));
              },
            ),
            ListTile(
              leading: const Icon(Icons.video_library_outlined, color: Colors.pinkAccent),
              title: const Text('YouTube'),
              onTap: () {
                Navigator.pop(sheetContext);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('YouTube controls will be added after the room layout is approved.')));
              },
            ),
            ListTile(
              leading: const Icon(Icons.auto_awesome, color: Colors.pinkAccent),
              title: const Text('Effects'),
              onTap: () {
                Navigator.pop(sheetContext);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Room effects will be added after the room layout is approved.')));
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canModerate = _isOwner || _isAdmin;
    final rows = (widget.seatCount + 4) ~/ 5;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFF120B24),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF120B24),
        resizeToAvoidBottomInset: false,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF24143B), Color(0xFF120B24), Color(0xFF090613)],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 3, 8, 0),
                  child: SizedBox(
                    height: 44,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 19),
                        ),
                        const Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Chippi Party', maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                              Text('VOICE ROOM', style: TextStyle(color: Colors.pinkAccent, fontSize: 9, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                        if (_isOwner)
                          IconButton(
                            tooltip: 'Manage Admins',
                            visualDensity: VisualDensity.compact,
                            onPressed: _manageAdmins,
                            icon: const Icon(Icons.admin_panel_settings_outlined, color: Colors.amberAccent, size: 21),
                          ),
                        if (_isOwner)
                          IconButton(
                            tooltip: 'Kicked Members',
                            visualDensity: VisualDensity.compact,
                            onPressed: _showKickList,
                            icon: const Icon(Icons.gavel, color: Colors.white70, size: 20),
                          ),
                        IconButton(
                          tooltip: 'Room Tools',
                          visualDensity: VisualDensity.compact,
                          onPressed: _showMoreOptions,
                          icon: const Icon(Icons.more_horiz, color: Colors.white, size: 23),
                        ),
                        IconButton(
                          tooltip: 'Leave Room',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(Icons.close, color: Colors.pinkAccent, size: 22),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 1, 12, 2),
                  child: Row(
                    children: [
                      const Icon(Icons.meeting_room_outlined, color: Colors.amberAccent, size: 15),
                      const SizedBox(width: 5),
                      const Text('ROOM ID', style: TextStyle(color: Colors.white60, fontSize: 9, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 5),
                      Flexible(child: ColorfulPublicId(value: widget.publicRoomId, fontSize: 11)),
                      IconButton(
                        tooltip: 'Copy Room ID',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        padding: EdgeInsets.zero,
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: widget.publicRoomId));
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Room ID copied.')));
                        },
                        icon: const Icon(Icons.copy, color: Colors.pinkAccent, size: 15),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.people_alt_outlined, color: Colors.pinkAccent, size: 15),
                      const SizedBox(width: 3),
                      Text(widget.seatCount.toString(), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xFF4A1734), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.pinkAccent.withValues(alpha: 0.65))),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.circle, color: Colors.greenAccent, size: 6),
                          SizedBox(width: 4),
                          Text('LIVE', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                        ]),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  child: Row(
                    children: [
                      Icon(_isOwner ? Icons.workspace_premium : _isAdmin ? Icons.shield : Icons.mic,
                        color: Colors.amberAccent, size: 13),
                      const SizedBox(width: 5),
                      Text(_isOwner ? 'ROOM OWNER' : _isAdmin ? 'ROOM ADMIN' : 'VOICE PARTY',
                        style: const TextStyle(color: Colors.amberAccent, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
                      const Spacer(),
                      Icon(_joined ? Icons.wifi : Icons.wifi_off,
                        color: _joined ? Colors.greenAccent : Colors.orangeAccent, size: 12),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(_connectionMessage,
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _joined ? Colors.greenAccent : Colors.orangeAccent, fontSize: 9)),
                      ),
                      if (_connecting) ...[
                        const SizedBox(width: 5),
                        const SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 1.5)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Expanded(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _service.watchSeats(widget.roomId),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Center(child: Text('Could not load room seats.', style: TextStyle(color: Colors.white70)));
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final byNumber = <int, Map<String, dynamic>>{};
                      for (final doc in snapshot.data!.docs) {
                        final data = doc.data();
                        byNumber[(data['seatNumber'] as num?)?.toInt() ?? int.tryParse(doc.id) ?? 0] = data;
                      }
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final tileHeight = ((constraints.maxHeight - ((rows - 1) * 5)) / rows).clamp(38.0, 86.0).toDouble();
                          final avatarRadius = tileHeight < 54 ? 12.0 : tileHeight < 68 ? 16.0 : 20.0;
                          return GridView.builder(
                            physics: const NeverScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
                            itemCount: widget.seatCount,
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 5,
                              mainAxisExtent: tileHeight,
                              crossAxisSpacing: 5,
                              mainAxisSpacing: 5,
                            ),
                            itemBuilder: (context, index) {
                              final number = index + 1;
                              final data = byNumber[number] ?? {};
                              final uid = data['uid'] as String? ?? '';
                              final name = data['name'] as String? ?? '';
                              final occupied = uid.isNotEmpty;
                              final locked = data['locked'] == true;
                              final muted = data['muted'] == true;
                              final mine = uid == _myId;
                              final agoraUid = occupied ? (mine ? _myUid : _agoraUidForFirebaseUid(uid)) : 0;
                              final borderColor = locked ? Colors.orangeAccent : occupied ? Colors.pinkAccent : const Color(0xFFD7B66B);
                              return Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(13),
                                  onTap: () {
                                    if (locked && !mine) {
                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This seat is locked.')));
                                    } else if (mine) {
                                      _leaveSeat(number);
                                    } else if (!occupied) {
                                      _joinSeat(number);
                                    } else {
                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This seat is occupied.')));
                                    }
                                  },
                                  child: Ink(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.30),
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(color: borderColor.withValues(alpha: 0.9), width: 1.1),
                                      boxShadow: [BoxShadow(color: borderColor.withValues(alpha: 0.12), blurRadius: 8)],
                                    ),
                                    child: Stack(
                                      children: [
                                        Positioned(
                                          top: 2,
                                          left: 4,
                                          child: Text(number.toString(),
                                            style: const TextStyle(color: Colors.white54, fontSize: 8, fontWeight: FontWeight.bold)),
                                        ),
                                        if (canModerate)
                                          Positioned(
                                            top: -7,
                                            right: -7,
                                            child: PopupMenuButton<String>(
                                              padding: EdgeInsets.zero,
                                              iconSize: 15,
                                              icon: const Icon(Icons.more_vert, color: Colors.white70, size: 15),
                                              onSelected: (action) {
                                                if (action == 'lock') _toggleLock(number, locked);
                                                if (action == 'mute') _toggleMute(number, muted, uid);
                                                if (action == 'kick') _showKickOptions(uid, name);
                                              },
                                              itemBuilder: (context) => [
                                                PopupMenuItem(value: 'lock', child: Text(locked ? 'Unlock seat' : 'Lock seat')),
                                                if (occupied) PopupMenuItem(value: 'mute', child: Text(muted ? 'Unmute member' : 'Mute member')),
                                                if (occupied) const PopupMenuItem(value: 'kick', child: Text('Remove member')),
                                              ],
                                            ),
                                          ),
                                        Center(
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(2, 5, 2, 2),
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.workspace_premium_rounded,
                                                  color: locked ? Colors.orangeAccent : const Color(0xFFFFD66B),
                                                  size: tileHeight < 54 ? 12 : 16),
                                                Container(
                                                  width: double.infinity,
                                                  constraints: BoxConstraints(
                                                    maxWidth: tileHeight < 54 ? 36 : 48,
                                                    minHeight: tileHeight < 54 ? 23 : 31),
                                                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    gradient: LinearGradient(
                                                      begin: Alignment.topCenter,
                                                      end: Alignment.bottomCenter,
                                                      colors: locked
                                                        ? const [Color(0xFF553A25), Color(0xFF24152B)]
                                                        : const [Color(0xFF63318A), Color(0xFF210D3C)]),
                                                    borderRadius: BorderRadius.circular(10),
                                                    border: Border.all(
                                                      color: locked ? Colors.orangeAccent : const Color(0xFFFFD66B),
                                                      width: 1.4),
                                                    boxShadow: [BoxShadow(
                                                      color: const Color(0xFFFFC857).withValues(alpha: 0.22),
                                                      blurRadius: 7, spreadRadius: 1)]),
                                                  child: Center(child: Icon(
                                                    locked ? Icons.lock_rounded
                                                      : muted ? Icons.mic_off_rounded
                                                      : occupied ? Icons.person_rounded : Icons.add_rounded,
                                                    color: locked ? Colors.orangeAccent : mine ? Colors.amberAccent : Colors.white,
                                                    size: tileHeight < 54 ? 17 : 22)),
                                                ),
                                                Container(
                                                  width: tileHeight < 54 ? 31 : 42,
                                                  height: 4,
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFFFFD66B),
                                                    borderRadius: BorderRadius.circular(5),
                                                    boxShadow: [BoxShadow(
                                                      color: Colors.pinkAccent.withValues(alpha: 0.55),
                                                      blurRadius: 5)])),
                                                const SizedBox(height: 2),
                                                Text(
                                                  locked ? 'LOCKED' : occupied ? (mine ? 'YOU' : name) : 'Join Seat',
                                                  maxLines: 1, overflow: TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(color: Colors.white,
                                                    fontSize: tileHeight < 54 ? 7 : 9,
                                                    fontWeight: FontWeight.w700)),
                                                if (occupied && !muted)
                                                  _voiceWave(agoraUid, tileHeight),
                                              ],
                                            ),
                                          ),
                                        ),
                                        if (mine)
                                          const Positioned(bottom: 2, right: 3, child: Icon(Icons.check_circle, color: Colors.greenAccent, size: 11)),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
                Container(
                  height: 43,
                  margin: const EdgeInsets.fromLTRB(10, 1, 10, 1),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _service.messages(widget.roomId)
                        .orderBy('createdAt', descending: true).limit(2).snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Chat is temporarily unavailable.',
                            maxLines: 1, style: TextStyle(color: Colors.white54, fontSize: 9)),
                        );
                      }
                      final docs = snapshot.data?.docs ?? [];
                      if (docs.isEmpty) {
                        return const Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Welcome to the room! Say hello 👋',
                            maxLines: 1, style: TextStyle(color: Colors.white70, fontSize: 10)),
                        );
                      }
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: docs.reversed.map((doc) {
                          final data = doc.data();
                          final name = data['name'] as String? ?? 'Chippi User';
                          final message = data['text'] as String? ?? '';
                          return Text('$name: $message',
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 9));
                        }).toList(),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(9, 2, 9, 1),
                  child: SizedBox(
                    height: 25,
                    child: Row(
                      children: [
                        _quickPhrase('Hello 👋'),
                        _quickPhrase('Thank you ❤️'),
                        _quickPhrase('Give me the mic'),
                      ],
                    ),
                  ),
                ),
                Container(
                  height: 48,
                  margin: const EdgeInsets.fromLTRB(9, 1, 9, 3),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B102B).withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.deepPurpleAccent.withValues(alpha: 0.65)),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: _showEmojiPicker,
                        icon: const Icon(Icons.emoji_emotions_outlined, color: Colors.amberAccent, size: 20),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          maxLength: 300,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendRoomMessage(),
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                          decoration: const InputDecoration(
                            hintText: 'Say something...',
                            hintStyle: TextStyle(color: Colors.white54, fontSize: 12),
                            counterText: '',
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: _sendRoomMessage,
                        icon: const Icon(Icons.send_rounded, color: Colors.pinkAccent, size: 20),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 57,
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D0818).withValues(alpha: 0.82),
                    border: Border(top: BorderSide(color: Colors.deepPurpleAccent.withValues(alpha: 0.45))),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _roomControl(
                        icon: _speakerEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                        label: _speakerEnabled ? 'Sound On' : 'Sound Off',
                        color: _speakerEnabled ? Colors.white : Colors.orangeAccent,
                        onTap: _toggleSpeaker,
                      ),
                      _roomControl(icon: Icons.emoji_emotions_outlined, label: 'Emoji', color: Colors.white, onTap: _showEmojiPicker),
                      _roomControl(icon: Icons.grid_view_rounded, label: 'More', color: Colors.white, onTap: _showMoreOptions),
                      _roomControl(
                        icon: Icons.card_giftcard_rounded,
                        label: 'Gift',
                        color: Colors.pinkAccent,
                        onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gift panel will be connected after the room layout is approved.'))),
                      ),
                      _roomControl(
                        icon: Icons.exit_to_app_rounded,
                        label: 'Leave',
                        color: Colors.redAccent,
                        onTap: () => Navigator.maybePop(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickPhrase(String value) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _sendQuickMessage(value),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF34204B),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.pinkAccent.withValues(alpha: 0.25)),
            ),
            child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }

  Widget _roomControl({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
}
