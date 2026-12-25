import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'gift_screen.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'agora_config.dart';
import 'services/audio_room_service.dart';
import 'services/room_music_service.dart';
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
      appBar: AppBar(backgroundColor: const Color(0xFF120B24),
        title: const Text('Audio Rooms', style: TextStyle(fontWeight: FontWeight.w800))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 26), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(colors: [Color(0xFF7133B7), Color(0xFFB52F83), Color(0xFF38206F)],
              begin: Alignment.topLeft, end: Alignment.bottomRight),
            boxShadow: const [BoxShadow(color: Color(0x554F1A83), blurRadius: 18, offset: Offset(0, 7))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('MAKE YOUR OWN SPACE', style: TextStyle(color: Colors.white70,
              fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
            const SizedBox(height: 7),
            const Text('Create an Audio Room', style: TextStyle(color: Colors.white,
              fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            const Text('Bring your friends together and start talking.',
              style: TextStyle(color: Color(0xFFEEDFFF), fontSize: 12)),
            const SizedBox(height: 16),
            TextField(controller: _titleController, maxLength: 40,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              decoration: InputDecoration(hintText: 'Enter room name', counterText: '',
                filled: true, fillColor: const Color(0x55170D29),
                prefixIcon: const Icon(Icons.edit_rounded, color: Colors.white70),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0x66FFFFFF))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFFFC45C), width: 1.5)))),
            const SizedBox(height: 14),
            const Text('ROOM CATEGORY', style: TextStyle(color: Colors.white70,
              fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _categoryChoice('Boss Room', Icons.workspace_premium_rounded, const Color(0xFFFFC45C)),
              _categoryChoice('Chippi Room', Icons.mic_rounded, const Color(0xFFFF75B8)),
              _categoryChoice('Birthday Room', Icons.cake_rounded, const Color(0xFFCEAAFF)),
            ]),
            const SizedBox(height: 16),
            const Text('MICROPHONE SEATS', style: TextStyle(color: Colors.white70,
              fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1)),
            const SizedBox(height: 9),
            Wrap(spacing: 8, runSpacing: 8, children: AudioRoomScreen.seatOptions.map((count) =>
              ChoiceChip(label: Text('$count Seats'), selected: _selectedSeatCount == count,
                showCheckmark: false, selectedColor: const Color(0xFFFFC45C),
                backgroundColor: const Color(0x5530164C),
                labelStyle: TextStyle(color: _selectedSeatCount == count
                  ? const Color(0xFF32144F) : Colors.white, fontWeight: FontWeight.w800),
                side: BorderSide(color: _selectedSeatCount == count
                  ? const Color(0xFFFFC45C) : const Color(0x66FFFFFF)),
                onSelected: (_) => setState(() => _selectedSeatCount = count))).toList()),
            const SizedBox(height: 18),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFC45C),
                foregroundColor: const Color(0xFF32144F), padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: _creatingRoom ? null : _createRoom,
              icon: _creatingRoom ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_circle_outline_rounded),
              label: Text(_creatingRoom ? 'Creating Room...' : 'Create Room',
                style: const TextStyle(fontWeight: FontWeight.w900)))),
          ]),
        ),
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Live Audio Rooms', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(color: const Color(0x33FF4FA3), borderRadius: BorderRadius.circular(20)),
            child: const Text('LIVE', style: TextStyle(color: Color(0xFFFF8CC3),
              fontSize: 10, fontWeight: FontWeight.w900))),
        ]),
        const SizedBox(height: 10),
        StreamBuilder<List<AudioRoomInfo>>(stream: _roomService.watchActiveRooms(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return _roomMessage('Could not load rooms. Please check your internet connection and Firestore access rules.');
            if (snapshot.connectionState == ConnectionState.waiting) return const Padding(
              padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
            final rooms = snapshot.data ?? [];
            if (rooms.isEmpty) return _roomMessage('There are no active audio rooms yet.');
            const categories = ['Boss Room', 'Chippi Room', 'Birthday Room'];
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: categories.map((category) {
              final categoryRooms = rooms.where((room) => room.category == category).toList();
              if (categoryRooms.isEmpty) return const SizedBox.shrink();
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
                  child: Text(category, style: const TextStyle(fontSize: 15,
                    fontWeight: FontWeight.w800, color: Color(0xFFFF75B8)))),
                ...categoryRooms.map((room) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(color: const Color(0xFF2D1948),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .5))),
                  child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
                    leading: Container(width: 44, height: 44,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(13),
                        gradient: const LinearGradient(colors: [Color(0xFF8C55FF), Color(0xFFFF4FA3)])),
                      child: const Icon(Icons.graphic_eq_rounded, color: Colors.white)),
                    title: Text(room.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Padding(padding: const EdgeInsets.only(top: 4),
                      child: Row(children: [
                        Expanded(child: Text(room.hostName + ' • ' + room.seatCount.toString() + ' seats',
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 11))),
                        const SizedBox(width: 5),
                        ColorfulPublicId(value: room.publicRoomId, fontSize: 11),
                      ])),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded,
                      color: Color(0xFFFF75B8), size: 16),
                    onTap: () => _joinRoom(room)))),
              ]);
            }).toList());
          }),
      ]),
    );
  }

  Widget _categoryChoice(String category, IconData icon, Color accent) {
    final selected = _selectedCategory == category;
    return ChoiceChip(avatar: Icon(icon, size: 17,
        color: selected ? const Color(0xFF32144F) : accent),
      label: Text(category), selected: selected, showCheckmark: false,
      selectedColor: const Color(0xFFFFC45C), backgroundColor: const Color(0x5530164C),
      labelStyle: TextStyle(color: selected ? const Color(0xFF32144F) : Colors.white,
        fontSize: 11, fontWeight: FontWeight.w800),
      side: BorderSide(color: selected ? const Color(0xFFFFC45C) : const Color(0x66FFFFFF)),
      onSelected: (_) => setState(() => _selectedCategory = category));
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
  final RoomMusicService _musicService = RoomMusicService();
  StreamSubscription<RoomMusicState?>? _musicSubscription;
  YoutubePlayerController? _youtubeController;
  String _currentYoutubeId = '';
  RoomMusicState? _roomMusicState;
  RoomMusicState? _lastRoomMusicState;
  late RtcEngine _engine;
  bool _engineInitialized = false, _joined = false, _connecting = true;
  bool _isOwner = false, _isAdmin = false;
  bool _roomAccessReady = false;
  String _connectionMessage = 'Connecting to audio room...';
  int _myUid = 0;
  bool _localMicMuted = true;
  final TextEditingController _messageController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  final List<String> _pendingMentions = [];
  String get _myId => FirebaseAuth.instance.currentUser?.uid ?? '';
  bool get _canControlRoomMusic => _isOwner || _isAdmin;

  @override
  void initState() {
    super.initState();
    _initializeRoomAccess();
  }

  // Establish the member record before starting listeners whose rules require
  // room membership. Starting chat/seats/music streams first causes an initial
  // permission-denied error that permanently terminates those snapshots.
  Future<void> _initializeRoomAccess() async {
    try {
      if (FirebaseAuth.instance.currentUser == null) {
        throw StateError('Please login first.');
      }
      await _service.ensureCanEnterRoom(widget.roomId);
      final owner = await _service.isRoomOwner(widget.roomId);
      final admin = await _service.isRoomAdmin(widget.roomId);
      if (!mounted) return;
      setState(() {
        _isOwner = owner;
        _isAdmin = admin;
        _roomAccessReady = true;
      });
      _watchRoomMusic();
      await _connectAgora();
    } catch (error) {
      if (mounted) {
        setState(() {
          _connecting = false;
          _connectionMessage = 'Connection failed: ' + error.toString();
        });
      }
    }
  }

  Future<void> _connectAgora() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Please login first');
      await _service.ensureCanEnterRoom(widget.roomId);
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
      // Re-check after Agora connects in case a Room Owner issued a kick
      // while the token request or channel join was in progress.
      await _service.ensureCanEnterRoom(widget.roomId);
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


  void _watchRoomMusic() {
    _musicSubscription = _musicService.watchPlayback(widget.roomId).listen(
      (state) async {
        if (!mounted || state == null ||
            (state.source == 'youtube' && state.videoId.isEmpty)) return;
        final previous = _lastRoomMusicState;
        _lastRoomMusicState = state;
        _roomMusicState = state;
        if (state.source == 'phone') {
          if (_currentYoutubeId.isNotEmpty) {
            _youtubeController?.close();
            _youtubeController = null;
            _currentYoutubeId = '';
          }
          // The phone that published this local audio mix is responsible for
          // applying remote Owner/Admin pause, resume, and stop commands.
          if (state.publisherUid == _myId &&
              previous != null &&
              previous.status != state.status &&
              _engineInitialized) {
            if (state.status == 'paused') {
              await _engine.pauseAudioMixing();
            } else if (state.status == 'playing') {
              await _engine.resumeAudioMixing();
            } else if (state.status == 'stopped') {
              await _engine.stopAudioMixing();
            }
          }
          if (mounted) setState(() {});
          return;
        }
        if (state.source != 'youtube') return;
        if (_currentYoutubeId != state.videoId) {
          _youtubeController?.close();
          _currentYoutubeId = state.videoId;
          final controller = YoutubePlayerController.fromVideoId(
            videoId: state.videoId,
            autoPlay: state.status == 'playing',
            params: const YoutubePlayerParams(
              showControls: false,
              showFullscreenButton: false,
              mute: false,
              playsInline: true,
            ),
          );
          setState(() => _youtubeController = controller);
          controller.setVolume(state.volume);
          if (state.positionMs > 0) {
            controller.seekTo(seconds: state.positionMs / 1000);
          }
          return;
        }
        final controller = _youtubeController;
        if (controller != null && previous != null &&
            (previous.status != state.status ||
             previous.positionMs != state.positionMs)) {
          if (state.status == 'playing') {
            controller.seekTo(seconds: state.positionMs / 1000);
            controller.playVideo();
          } else if (state.status == 'paused') {
            controller.seekTo(seconds: state.positionMs / 1000);
            controller.pauseVideo();
          } else if (state.status == 'stopped') {
            controller.stopVideo();
          }
        }
        if (controller != null && previous?.volume != state.volume) {
          controller.setVolume(state.volume);
        }
        setState(() {});
      },
      onError: (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Room music sync error: $error')),
        );
      },
    );
  }

  Future<void> _addYouTubeVideo() async {
    if (!_canControlRoomMusic) return;
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF24143B),
        title: const Text('Play YouTube in Room'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'YouTube video link',
            hintText: 'Paste a YouTube URL',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Play for Everyone'),
          ),
        ],
      ),
    );
    final id = value == null ? null : RoomMusicService.extractYouTubeVideoId(value);
    controller.dispose();
    if (id == null) {
      if (value != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a valid YouTube video link.')),
        );
      }
      return;
    }
    try {
      if (_roomMusicState?.source == 'phone' && _joined) {
        await _engine.stopAudioMixing();
      }
      await _musicService.setYouTubeVideo(widget.roomId, videoId: id, play: true);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start YouTube: $error')),
      );
    }
  }

  Future<void> _pickPhoneAudio() async {
    if (!_canControlRoomMusic || !_joined) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
        withData: false,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      final path = file.path;
      if (path == null || path.isEmpty) {
        throw StateError('The selected audio file could not be opened.');
      }
      // Agora publishes this local file together with the live microphone.
      // No audio bytes are uploaded to Firestore or Firebase Storage.
      await _engine.stopAudioMixing();
      await _engine.startAudioMixing(
        filePath: path,
        loopback: false,
        cycle: 0,
      );
      await _engine.adjustAudioMixingPublishVolume(100);
      await _engine.adjustAudioMixingPlayoutVolume(100);
      await _musicService.setPhoneTrack(
        widget.roomId,
        title: file.name,
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not share phone audio: $error')),
      );
    }
  }

  Future<void> _applyPhoneAudioStatus(String status) async {
    if (!_canControlRoomMusic || _roomMusicState == null ||
        _roomMusicState!.source != 'phone') return;
    try {
      final state = _roomMusicState!;
      if (state.publisherUid != _myId) {
        // The Owner/Admin sends the command to the phone that is publishing
        // the local audio mix. That device applies it from the playback listener.
        await _musicService.setPlayback(
          widget.roomId, status: status, positionMs: state.positionMs,
        );
        return;
      }
      if (!_joined || !_engineInitialized) return;
      final position = await _engine.getAudioMixingCurrentPosition();
      if (status == 'playing') {
        await _engine.resumeAudioMixing();
      } else if (status == 'paused') {
        await _engine.pauseAudioMixing();
      } else {
        await _engine.stopAudioMixing();
      }
      await _musicService.setPlayback(
        widget.roomId, status: status, positionMs: position,
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Phone audio control failed: $error')),
      );
    }
  }

  Future<void> _toggleRoomYouTube() async {
    if (!_canControlRoomMusic || _roomMusicState == null) return;
    final next = _roomMusicState!.status == 'playing' ? 'paused' : 'playing';
    if (_roomMusicState!.source == 'phone') {
      await _applyPhoneAudioStatus(next);
      return;
    }
    try {
      final position = await _youtubeController?.currentTime ?? 0;
      await _musicService.setPlayback(
        widget.roomId,
        status: next,
        positionMs: (position * 1000).round(),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Playback control failed: $error')),
      );
    }
  }

  Future<void> _stopRoomYouTube() async {
    if (!_canControlRoomMusic || _roomMusicState == null) return;
    if (_roomMusicState!.source == 'phone') {
      await _applyPhoneAudioStatus('stopped');
      return;
    }
    try {
      await _musicService.setPlayback(
        widget.roomId, status: 'stopped', positionMs: 0,
      );
      await _youtubeController?.stopVideo();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not stop room music: $error')),
      );
    }
  }

  Widget _roomMusicPanel() {
    final state = _roomMusicState;
    final controller = _youtubeController;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF24143B),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.smart_display_rounded, color: Color(0xFFFF75B8), size: 19),
            const SizedBox(width: 7),
            const Expanded(child: Text('ROOM MUSIC • YOUTUBE',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .7))),
            if (_canControlRoomMusic)
              TextButton.icon(
                onPressed: _addYouTubeVideo,
                icon: const Icon(Icons.link_rounded, size: 16),
                label: Text(state == null ? 'YouTube' : 'Change'),
              ),
            if (_canControlRoomMusic)
              TextButton.icon(
                onPressed: _pickPhoneAudio,
                icon: const Icon(Icons.library_music_rounded, size: 16),
                label: const Text('Phone Audio'),
              ),
            if (_canControlRoomMusic && state != null)
              IconButton(
                tooltip: state.status == 'playing' ? 'Pause for everyone' : 'Play for everyone',
                visualDensity: VisualDensity.compact,
                onPressed: _toggleRoomYouTube,
                icon: Icon(state.status == 'playing' ? Icons.pause_circle_filled : Icons.play_circle_fill,
                  color: const Color(0xFFFF75B8)),
              ),
            if (_canControlRoomMusic && state != null)
              IconButton(
                tooltip: 'Stop for everyone',
                visualDensity: VisualDensity.compact,
                onPressed: _stopRoomYouTube,
                icon: const Icon(Icons.stop_circle, color: Colors.orangeAccent),
              ),
          ]),
          if (controller != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: YoutubePlayer(controller: controller, aspectRatio: 16 / 9),
            )
          else
            Container(
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFF180F2A),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                state == null ? 'The Room Owner can share a YouTube video or phone audio.' :
                  state.source == 'phone' ? 'Phone audio: ${state.title}' :
                  'Loading shared YouTube video...',
                style: const TextStyle(color: Colors.white60, fontSize: 11),
              ),
            ),
          if (_canControlRoomMusic && state != null)
            Row(children: [
              const Icon(Icons.volume_down_rounded, size: 17, color: Colors.white60),
              Expanded(child: Slider(
                value: state.volume.clamp(0, 100).toDouble(),
                min: 0, max: 100,
                activeColor: const Color(0xFFFF75B8),
                inactiveColor: Colors.white24,
                onChanged: (value) {
                  final volume = value.round();
                  if (state.source == 'youtube') {
                    _youtubeController?.setVolume(volume);
                  } else if (_joined) {
                    _engine.adjustAudioMixingPublishVolume(volume);
                    _engine.adjustAudioMixingPlayoutVolume(volume);
                  }
                  setState(() => _roomMusicState = RoomMusicState(
                    source: state.source, videoId: state.videoId, title: state.title,
                    publisherUid: state.publisherUid,
                    status: state.status, positionMs: state.positionMs,
                    volume: volume, updatedBy: state.updatedBy, updatedAt: state.updatedAt,
                  ));
                },
                onChangeEnd: (value) => _musicService.setVolume(widget.roomId, value.round()),
              )),
              const Icon(Icons.volume_up_rounded, size: 17, color: Colors.white60),
            ]),
          if (state != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                state.status == 'playing' ? 'Playing for room members' :
                  state.status == 'paused' ? 'Paused by Room Owner' : 'Playback stopped',
                style: const TextStyle(color: Colors.white60, fontSize: 10),
              ),
            ),
        ],
      ),
    );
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
      if (mounted) setState(() => _localMicMuted = true);
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  Future<void> _leaveSeat(int seat) async {
    try {
      await _service.leaveSeat(widget.roomId, seat);
      if (_joined) await _engine.muteLocalAudioStream(true);
      if (mounted) setState(() => _localMicMuted = true);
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


  Future<void> _toggleLocalMic() async {
    final nextMuted = !_localMicMuted;
    try {
      final mySeat = await _service.seats(widget.roomId)
          .where('uid', isEqualTo: _myId).limit(1).get();
      if (!nextMuted && mySeat.docs.isEmpty) {
        throw StateError('Take a microphone seat before turning your mic on.');
      }
      if (_joined) await _engine.muteLocalAudioStream(nextMuted);
      if (mySeat.docs.isNotEmpty) {
        await _service.setMySeatMuted(
          widget.roomId,
          (mySeat.docs.first.data()['seatNumber'] as num).toInt(),
          nextMuted,
        );
      }
      if (mounted) setState(() => _localMicMuted = nextMuted);
    } catch (error) {
      if (_joined) await _engine.muteLocalAudioStream(_localMicMuted);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Microphone update failed: ' + error.toString())));
    }
  }

  Future<void> _pickRoomImage() async {
    try {
      final picked = await _imagePicker.pickImage(source: ImageSource.gallery,
        imageQuality: 55, maxWidth: 900, maxHeight: 900);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 350000) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a smaller photo (under 350 KB after compression).')));
        return;
      }
      await _service.sendMessage(widget.roomId, _messageController.text,
        imageBase64: base64Encode(bytes), mentions: _pendingMentions);
      _messageController.clear();
      _pendingMentions.clear();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Photo not sent: $error')));
    }
  }

  Future<void> _mentionRoomMember() async {
    try {
      final targets = await _service.mentionTargets(widget.roomId);
      if (!mounted) return;
      final selected = await showModalBottomSheet<Map<String, String>>(
        context: context, backgroundColor: const Color(0xFF24143B),
        builder: (ctx) => SafeArea(child: ListView(
          shrinkWrap: true, children: [
            const ListTile(title: Text('Mention a room member', style: TextStyle(fontWeight: FontWeight.w800))),
            ...targets.map((person) => ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(person['name'] ?? 'Chippi User'),
              subtitle: Text(person['uid'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.pop(ctx, person),
            )),
          ],
        )),
      );
      if (selected == null) return;
      final uid = selected['uid']!;
      final name = selected['name'] ?? 'Chippi User';
      if (!_pendingMentions.contains(uid)) _pendingMentions.add(uid);
      final controller = _messageController;
      controller.text = '${controller.text}${controller.text.isEmpty ? '' : ' '}@$name ';
      controller.selection = TextSelection.collapsed(offset: controller.text.length);
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load room members: $error')));
    }
  }

  Future<void> _sendRoomMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;
    try {
      await _service.sendMessage(widget.roomId, message, mentions: _pendingMentions);
      _messageController.clear();
      _pendingMentions.clear();
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Message not sent: ' + error.toString())));
    }
  }

  Future<void> _closeRoom() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF24143B),
        title: const Text('Close this room?'),
        content: const Text('Everyone will be disconnected and this room will no longer appear as live.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Close Room')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.closeRoom(widget.roomId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Room closed.')));
      Navigator.pop(context);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not close room: ' + error.toString())));
    }
  }

  Future<void> _copyRoomInvite() async {
    await Clipboard.setData(ClipboardData(
      text: 'Join my Chippi Party audio room! Room ID: ' + widget.publicRoomId));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Room invite copied.')));
  }

  @override
  void dispose() {
    _musicSubscription?.cancel();
    if (_engineInitialized && _canControlRoomMusic && _roomMusicState?.source == 'phone') {
      _engine.stopAudioMixing();
    }
    _youtubeController?.close();
    _service.leaveAllMySeats(widget.roomId);
    _messageController.dispose();
    _leaveAgora();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canModerate = _isOwner || _isAdmin;
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(
        backgroundColor: const Color(0xFF120B24),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Chippi Audio Room', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          Text(widget.seatCount.toString() + ' microphone seats',
            style: const TextStyle(fontSize: 10, color: Colors.white60)),
        ]),
        actions: [
          IconButton(tooltip: 'Copy room invite', icon: const Icon(Icons.share_outlined), onPressed: _copyRoomInvite),
          if (_isOwner) IconButton(tooltip: 'Manage Admins',
            icon: const Icon(Icons.admin_panel_settings_outlined), onPressed: _manageAdmins),
          if (_isOwner) PopupMenuButton<String>(
            tooltip: 'Room Owner Controls',
            color: const Color(0xFF2D1948),
            onSelected: (value) {
              if (value == 'kicks') _showKickList();
              if (value == 'close') _closeRoom();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'kicks', child: ListTile(
                leading: Icon(Icons.gavel_rounded), title: Text('Kicked Members'))),
              PopupMenuItem(value: 'close', child: ListTile(
                leading: Icon(Icons.meeting_room_outlined, color: Colors.redAccent),
                title: Text('Close Room', style: TextStyle(color: Colors.redAccent)))),
            ],
            icon: const Icon(Icons.more_vert_rounded)),
        ],
      ),
      body: SafeArea(child: Column(children: [
        Container(
          margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(color: const Color(0xFF24143B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF70459A).withValues(alpha: .55))),
          child: Row(children: [
            Container(width: 38, height: 38,
              decoration: const BoxDecoration(shape: BoxShape.circle,
                gradient: LinearGradient(colors: [Color(0xFF8C55FF), Color(0xFFFF4FA3)])),
              child: const Icon(Icons.graphic_eq_rounded, color: Colors.white)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_isOwner ? 'ROOM OWNER' : _isAdmin ? 'ROOM ADMIN' : 'ROOM MEMBER',
                style: const TextStyle(color: Color(0xFFFF83BE), fontSize: 10,
                  fontWeight: FontWeight.w900, letterSpacing: .8)),
              const SizedBox(height: 3),
              Row(children: [
                const Text('ID ', style: TextStyle(color: Colors.white54, fontSize: 11)),
                Flexible(child: ColorfulPublicId(value: widget.publicRoomId, fontSize: 12)),
                IconButton(constraints: const BoxConstraints.tightFor(width: 28, height: 28),
                  padding: EdgeInsets.zero, visualDensity: VisualDensity.compact,
                  tooltip: 'Copy Room ID', icon: const Icon(Icons.copy_rounded, size: 14, color: Color(0xFFFF83BE)),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: widget.publicRoomId));
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Room ID copied.')));
                  }),
              ]),
            ])),
            Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle,
              color: _joined ? Colors.greenAccent : Colors.orangeAccent)),
            const SizedBox(width: 5),
            Text(_connecting ? 'Connecting' : _joined ? 'Live' : 'Offline',
              style: const TextStyle(fontSize: 10, color: Colors.white70)),
          ]),
        ),
        if (!_joined && !_connecting) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Text(_connectionMessage, textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.orangeAccent, fontSize: 11))),
        if (_connecting) const Padding(padding: EdgeInsets.only(bottom: 8),
          child: LinearProgressIndicator(minHeight: 2, color: Color(0xFFFF4FA3))),
        _roomMusicPanel(),
        Expanded(child: !_roomAccessReady
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _service.watchSeats(widget.roomId),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Center(child: Text('Could not load room seats.'));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final byNumber = <int, Map<String, dynamic>>{};
            for (final doc in snapshot.data!.docs) {
              final data = doc.data();
              byNumber[(data['seatNumber'] as num?)?.toInt() ?? int.tryParse(doc.id) ?? 0] = data;
            }
            final columns = widget.seatCount <= 5 ? 3 : widget.seatCount <= 10 ? 3 : 4;
            return GridView.builder(
              padding: const EdgeInsets.fromLTRB(14, 3, 14, 12),
              itemCount: widget.seatCount,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns, mainAxisExtent: 116, crossAxisSpacing: 9, mainAxisSpacing: 9),
              itemBuilder: (context, index) {
                final number = index + 1;
                final data = byNumber[number] ?? {};
                final uid = data['uid'] as String? ?? '';
                final name = data['name'] as String? ?? '';
                final occupied = uid.isNotEmpty;
                final locked = data['locked'] == true;
                final muted = data['muted'] == true;
                final mine = uid == _myId;
                final accent = locked ? Colors.orangeAccent :
                  occupied ? const Color(0xFFFF6DB3) : const Color(0xFF9672C5);
                return Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: locked
                          ? const [Color(0xFF392B36), Color(0xFF24143B)]
                          : occupied
                              ? [const Color(0xFF382044), const Color(0xFF24143B)]
                              : const [Color(0xFF302047), Color(0xFF211333)],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: accent.withValues(alpha: occupied || locked ? .88 : .42),
                      width: occupied ? 1.4 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: occupied ? .16 : .045),
                        blurRadius: occupied ? 15 : 7,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 39,
                              height: 39,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    accent.withValues(alpha: .30),
                                    accent.withValues(alpha: .08),
                                  ],
                                ),
                                border: Border.all(
                                  color: accent.withValues(alpha: .55),
                                ),
                              ),
                              child: Icon(
                                locked
                                    ? Icons.lock_rounded
                                    : muted
                                        ? Icons.mic_off_rounded
                                        : occupied
                                            ? Icons.person_rounded
                                            : Icons.add_rounded,
                                color: accent,
                                size: 19,
                              ),
                            ),
                            if (occupied && !muted)
                              Positioned(
                                right: -1,
                                bottom: -1,
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: Colors.greenAccent,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFF24143B),
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          locked ? 'Locked' : occupied ? name : 'Seat ' + number.toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        if (mine)
                          GestureDetector(
                            onTap: () => _leaveSeat(number),
                            child: const Text('Leave', style: TextStyle(
                              color: Color(0xFFFF83BE), fontSize: 10, fontWeight: FontWeight.w800)),
                          )
                        else if (!occupied && !locked)
                          GestureDetector(
                            onTap: () => _joinSeat(number),
                            child: const Text('Take seat', style: TextStyle(
                              color: Color(0xFFBDA1FF), fontSize: 10, fontWeight: FontWeight.w800)),
                          )
                        else if (occupied)
                          Text(
                            muted ? 'Muted' : 'Speaking',
                            style: TextStyle(
                              color: muted ? Colors.white54 : Colors.greenAccent,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        if (canModerate && (occupied || _isOwner))
                          SizedBox(
                            height: 21,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_isOwner)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints.tightFor(width: 25, height: 22),
                                    padding: EdgeInsets.zero,
                                    tooltip: locked ? 'Unlock Seat' : 'Lock Seat',
                                    onPressed: () => _toggleLock(number, locked),
                                    icon: Icon(
                                      locked ? Icons.lock_open_rounded : Icons.lock_outline,
                                      color: Colors.orangeAccent,
                                      size: 14,
                                    ),
                                  ),
                                if (occupied)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints.tightFor(width: 25, height: 22),
                                    padding: EdgeInsets.zero,
                                    tooltip: muted ? 'Unmute' : 'Mute',
                                    onPressed: mine ? _toggleLocalMic : () => _toggleMute(number, muted, uid),
                                    icon: Icon(
                                      muted ? Icons.mic_rounded : Icons.mic_off_rounded,
                                      color: Colors.amber,
                                      size: 14,
                                    ),
                                  ),
                                if (occupied)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints.tightFor(width: 25, height: 22),
                                    padding: EdgeInsets.zero,
                                    tooltip: 'Kick',
                                    onPressed: () => _showKickOptions(uid, name),
                                    icon: const Icon(
                                      Icons.person_remove_alt_1_rounded,
                                      color: Colors.redAccent,
                                      size: 14,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        )),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: const BoxDecoration(color: Color(0xFF1D1131),
            border: Border(top: BorderSide(color: Color(0xFF493064)))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Icon(Icons.forum_outlined, color: Color(0xFFFF83BE), size: 17),
              const SizedBox(width: 7),
              const Text('Room Chat', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
              const Spacer(),
              Text('Live messages', style: TextStyle(color: Colors.white.withValues(alpha: .45), fontSize: 10)),
            ]),
            const SizedBox(height: 7),
            SizedBox(height: 128, child: !_roomAccessReady
              ? const Center(child: CircularProgressIndicator())
              : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _service.messages(widget.roomId).orderBy('createdAt').limit(40).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Center(child: Text('Chat is temporarily unavailable.',
                  style: TextStyle(fontSize: 10, color: Colors.white54)));
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(
                  child: Text('Say hello to everyone in the room!',
                    style: TextStyle(fontSize: 10, color: Colors.white54)));
                final docs = snapshot.data!.docs;
                return ListView.builder(reverse: true, itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[docs.length - 1 - index].data();
                    final sender = data['name'] as String? ?? 'Chippi User';
                    final message = data['text'] as String? ?? '';
                    final image = data['imageBase64'] as String?;
                    final mine = data['uid'] == _myId;
                    return Padding(padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        RichText(text: TextSpan(children: [
                          TextSpan(text: sender + ': ', style: TextStyle(
                            color: mine ? const Color(0xFFFF83BE) : const Color(0xFFBDA1FF),
                            fontWeight: FontWeight.w800, fontSize: 10)),
                          TextSpan(text: message, style: const TextStyle(color: Colors.white, fontSize: 10)),
                        ])),
                        if (image != null && image.isNotEmpty)
                          Padding(padding: const EdgeInsets.only(top: 4), child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(base64Decode(image), width: 150, height: 100, fit: BoxFit.cover))),
                      ]));
                  });
              },
            )),
            const SizedBox(height: 8),
            Row(children: [
              IconButton(tooltip: 'Mention member', onPressed: _mentionRoomMember,
                icon: const Icon(Icons.alternate_email_rounded, color: Color(0xFFCEAAFF))),
              IconButton(tooltip: 'Send photo', onPressed: _pickRoomImage,
                icon: const Icon(Icons.image_outlined, color: Color(0xFFFF83BE))),
              Expanded(child: TextField(controller: _messageController,
                textInputAction: TextInputAction.send, onSubmitted: (_) => _sendRoomMessage(),
                maxLength: 300,
                decoration: InputDecoration(counterText: '', hintText: 'Write a message...',
                  isDense: true, filled: true, fillColor: const Color(0xFF2A1941),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))),
              const SizedBox(width: 7),
              IconButton.filled(style: IconButton.styleFrom(backgroundColor: const Color(0xFFFF4FA3),
                foregroundColor: Colors.white), onPressed: _sendRoomMessage,
                icon: const Icon(Icons.send_rounded, size: 18)),
            ]),
            const SizedBox(height: 7),
            Row(children: [
              Expanded(child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _localMicMuted ? Colors.white : const Color(0xFF32144F),
                  backgroundColor: _localMicMuted ? const Color(0xFF382451) : const Color(0xFFFFC45C),
                  side: BorderSide.none, padding: const EdgeInsets.symmetric(vertical: 10)),
                onPressed: _joined ? _toggleLocalMic : null,
                icon: Icon(_localMicMuted ? Icons.mic_off_rounded : Icons.mic_rounded, size: 17),
                label: Text(_localMicMuted ? 'Mic Off' : 'Mic On',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFFF83BE),
                  side: const BorderSide(color: Color(0x66FF83BE)),
                  padding: const EdgeInsets.symmetric(vertical: 10)),
                onPressed: _copyRoomInvite, icon: const Icon(Icons.share_outlined, size: 17),
                label: const Text('Invite', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFFFC45C),
                  side: const BorderSide(color: Color(0x66FFC45C)),
                  padding: const EdgeInsets.symmetric(vertical: 10)),
                onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const GiftScreen())),
                icon: const Icon(Icons.card_giftcard_rounded, size: 17),
                label: const Text('Gift', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)))),
            ]),
          ]),
        ),
      ])),
    );
  }

}
