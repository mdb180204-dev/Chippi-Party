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
  final String publicRoomId;
  final bool isHost;

  const RoomSeatsScreen({super.key, required this.seatCount, required this.channelName, required this.roomId, required this.publicRoomId, required this.isHost});

  @override
  State<RoomSeatsScreen> createState() => _RoomSeatsScreenState();
}

class _RoomSeatsScreenState extends State<RoomSeatsScreen> {
  final AudioRoomService _service = AudioRoomService();
  final TextEditingController _messageController = TextEditingController();
  bool _sendingMessage = false;
  late RtcEngine _engine;
  bool _engineInitialized = false, _joined = false, _connecting = true;
  bool _isOwner = false, _isAdmin = false;
  bool _mySeatMuted = true;
  bool? _lastAppliedMicMuted;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _seatSubscription;
  String _connectionMessage = 'Connecting to audio room...';
  int _myUid = 0;
  String get _myId => FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _loadPermissions();
    _seatSubscription = _service.watchSeats(widget.roomId).listen(_handleSeatUpdates);
    _connectAgora();
  }

  Future<void> _loadPermissions() async {
    try {
      final owner = await _service.isRoomOwner(widget.roomId);
      final admin = await _service.isRoomAdmin(widget.roomId);
      if (mounted) setState(() { _isOwner = owner; _isAdmin = admin; });
    } catch (_) {}
  }

  void _handleSeatUpdates(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final mySeat = snapshot.docs.where((doc) => doc.data()['uid'] == _myId);
    final muted = mySeat.isEmpty
        ? true
        : (mySeat.first.data()['muted'] == true ||
            mySeat.first.data()['moderatorMuted'] == true);
    if (_mySeatMuted != muted && mounted) {
      setState(() => _mySeatMuted = muted);
    }
    if (_joined && _lastAppliedMicMuted != muted) {
      _lastAppliedMicMuted = muted;
      _engine.muteLocalAudioStream(muted).catchError((_) {});
    }
  }

  Future<void> _connectAgora() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Please login first');
      final permission = await Permission.microphone.request();
      if (!permission.isGranted) throw Exception('Microphone permission is required');
      _myUid = user.uid.hashCode & 0x7fffffff;
      if (_myUid == 0) _myUid = 1;
      final tokenData = await AgoraTokenService.getToken(channelName: widget.channelName, uid: _myUid);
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
      setState(() { _joined = true; _connecting = false; _connectionMessage = 'Connected to audio room'; });
    } catch (error) {
      if (mounted) setState(() { _connecting = false; _connectionMessage = 'Connection failed: ' + error.toString(); });
    }
  }

  Future<void> _leaveAgora() async {
    if (!_engineInitialized) return;
    try { if (_joined) await _engine.leaveChannel(); await _engine.release(); } catch (_) {}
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

  Future<void> _joinSeat(int seat) async {
    try {
      await _service.joinSeat(widget.roomId, seat);
      if (_joined) await _engine.muteLocalAudioStream(true);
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

  Future<void> _toggleMute(int seat, bool moderatorMuted, String uid) async {
    try {
      await _service.setSeatMuted(widget.roomId, seat, !moderatorMuted);
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  Future<void> _toggleMyMic(int seat, bool currentlyMuted) async {
    try {
      await _service.setOwnSeatMuted(widget.roomId, seat, !currentlyMuted);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  void dispose() { _messageController.dispose(); _seatSubscription?.cancel(); _leaveAgora(); super.dispose(); }

  Future<void> _sendRoomMessage() async {
    if (_sendingMessage) return;
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    setState(() => _sendingMessage = true);
    try {
      await _service.sendMessage(widget.roomId, text);
      _messageController.clear();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Message not sent: ${e.toString()}')),
      );
    } finally {
      if (mounted) setState(() => _sendingMessage = false);
    }
  }

  Widget _buildRoomChat() {
    return Container(
      height: 210,
      decoration: const BoxDecoration(
        color: Color(0xFF1B102D),
        border: Border(top: BorderSide(color: Color(0xFF4A2674))),
      ),
      child: Column(children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(children: [
            Icon(Icons.chat_bubble_outline, color: Colors.pinkAccent, size: 17),
            SizedBox(width: 7),
            Text('Room Chat', style: TextStyle(fontWeight: FontWeight.bold)),
          ]),
        ),
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _service.watchMessages(widget.roomId),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Center(child: Text('Chat is temporarily unavailable.', style: TextStyle(color: Colors.white60)));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
            final docs = snapshot.data!.docs;
            if (docs.isEmpty) return const Center(child: Text('No messages yet. Start the conversation!', style: TextStyle(color: Colors.white54, fontSize: 12)));
            return ListView(
              reverse: true,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              children: docs.map((doc) {
                final message = doc.data();
                final mine = message['uid'] == _myId;
                final created = message['createdAt'];
                final time = created is Timestamp ? TimeOfDay.fromDateTime(created.toDate().toLocal()).format(context) : '';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Align(
                    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 290),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: mine ? const Color(0xFF63358B) : const Color(0xFF302047),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text((message['name'] ?? 'Chippi User').toString(), style: const TextStyle(color: Colors.pinkAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                        Text((message['text'] ?? '').toString(), style: const TextStyle(color: Colors.white, fontSize: 13)),
                        if (time.isNotEmpty) Align(alignment: Alignment.centerRight, child: Text(time, style: const TextStyle(color: Colors.white54, fontSize: 9))),
                      ]),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        )),
        SafeArea(top: false, child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
          child: Row(children: [
            Expanded(child: TextField(
              controller: _messageController,
              maxLength: 300,
              minLines: 1,
              maxLines: 2,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendRoomMessage(),
              decoration: const InputDecoration(
                hintText: 'Write a message...',
                counterText: '',
                isDense: true,
                filled: true,
                fillColor: Color(0xFF302047),
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(22))),
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              ),
            )),
            const SizedBox(width: 7),
            IconButton(
              tooltip: 'Send message',
              onPressed: _sendingMessage ? null : _sendRoomMessage,
              icon: _sendingMessage ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_rounded, color: Colors.pinkAccent),
            ),
          ]),
        )),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canModerate = _isOwner || _isAdmin;
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        title: Text(widget.seatCount.toString() + ' Seat Audio Room'),
        backgroundColor: const Color(0xFF24123D),
        actions: [
          if (_isOwner) IconButton(tooltip: 'Manage Admins', icon: const Icon(Icons.admin_panel_settings), onPressed: _manageAdmins),
          if (_isOwner) IconButton(tooltip: 'Kicked Members', icon: const Icon(Icons.gavel), onPressed: _showKickList),
        ],
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(12), child: Column(children: [
          Text(_isOwner ? 'ROOM OWNER' : _isAdmin ? 'ROOM ADMIN' : 'ROOM MEMBER',
            style: const TextStyle(color: Colors.pinkAccent, fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Text('Room ID: ', style: TextStyle(color: Colors.white70, fontSize: 12)),
            Flexible(child: ColorfulPublicId(value: widget.publicRoomId, fontSize: 12)),
            IconButton(
              tooltip: 'Copy Room ID',
              icon: const Icon(Icons.copy, color: Colors.pinkAccent, size: 19),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: widget.publicRoomId));
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Room ID copied.')));
              },
            ),
          ]),
          Text(_connectionMessage, textAlign: TextAlign.center, style: TextStyle(color: _joined ? Colors.greenAccent : Colors.orangeAccent)),
          if (_connecting) const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()),
        ])),
        Expanded(flex: 6, child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _service.watchSeats(widget.roomId),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Center(child: Text('Could not load room seats.'));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final byNumber = <int, Map<String, dynamic>>{};
            for (final doc in snapshot.data!.docs) {
              final data = doc.data();
              byNumber[(data['seatNumber'] as num?)?.toInt() ?? int.tryParse(doc.id) ?? 0] = data;
            }
            return GridView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: widget.seatCount,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisExtent: 176, crossAxisSpacing: 12, mainAxisSpacing: 12),
              itemBuilder: (context, index) {
                final number = index + 1, data = byNumber[index + 1] ?? {};
                final uid = data['uid'] as String? ?? '';
                final name = data['name'] as String? ?? '';
                final occupied = uid.isNotEmpty, locked = data['locked'] == true;
                final moderatorMuted = data['moderatorMuted'] == true;
                final muted = data['muted'] == true || moderatorMuted;
                final mine = uid == _myId;
                return Card(
                  color: const Color(0xFF2A1745),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: occupied ? Colors.pinkAccent : Colors.deepPurpleAccent)),
                  child: Padding(padding: const EdgeInsets.all(8), child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Icon(locked ? Icons.lock : muted ? Icons.mic_off : occupied ? Icons.mic : Icons.mic_none, color: muted ? Colors.redAccent : Colors.white, size: 26),
                      Text(locked ? 'Locked' : occupied ? name : 'Seat ' + number.toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      if (mine) Wrap(alignment: WrapAlignment.center, children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: muted ? 'Turn Microphone On' : 'Turn Microphone Off',
                          onPressed: () => _toggleMyMic(number, data['muted'] == true),
                          icon: Icon(muted ? Icons.mic_off : Icons.mic, color: muted ? Colors.redAccent : Colors.greenAccent),
                        ),
                        TextButton(onPressed: () => _leaveSeat(number), child: const Text('Leave Seat')),
                      ])
                      else if (!occupied && !locked) TextButton(onPressed: () => _joinSeat(number), child: const Text('Join Seat'))
                      else if (occupied) const Text('Occupied', style: TextStyle(color: Colors.white60)),
                      if (canModerate) Wrap(alignment: WrapAlignment.center, spacing: 0, children: [
                        if (canModerate) IconButton(visualDensity: VisualDensity.compact, tooltip: locked ? 'Unlock Seat' : 'Lock Seat', onPressed: () => _toggleLock(number, locked), icon: Icon(locked ? Icons.lock_open : Icons.lock, color: Colors.orangeAccent, size: 19)),
                        if (occupied) ...[
                          IconButton(visualDensity: VisualDensity.compact, tooltip: moderatorMuted ? 'Allow Microphone' : 'Mute Member', onPressed: () => _toggleMute(number, moderatorMuted, uid), icon: Icon(moderatorMuted ? Icons.mic : Icons.mic_off, color: Colors.amber, size: 19)),
                          IconButton(visualDensity: VisualDensity.compact, tooltip: 'Kick', onPressed: () => _showKickOptions(uid, name), icon: const Icon(Icons.person_remove, color: Colors.redAccent, size: 19)),
                        ],
                      ]),
                    ],
                  )),
                );
              },
            );
          },
        )),
        _buildRoomChat(),
      ]),
    );
  }
}
