import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key, this.onExplore});
  final VoidCallback? onExplore;

  String _name(Map<String, dynamic> data) =>
      (data['name'] ?? 'Chippi Party User').toString();

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Please sign in to view messages.')));
    }
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: const Text('Messages'), backgroundColor: const Color(0xFF24143B)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('conversations')
            .where('participants', arrayContains: uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('Could not load messages: ${snapshot.error}'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs.toList()
            ..sort((a, b) {
              final at = a.data()['updatedAt'];
              final bt = b.data()['updatedAt'];
              final aTime = at is Timestamp ? at : Timestamp(0, 0);
              final bTime = bt is Timestamp ? bt : Timestamp(0, 0);
              return bTime.compareTo(aTime);
            });
          if (docs.isEmpty) {
            return Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(
              mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.forum_rounded, size: 62, color: Color(0xFFFF83BE)),
                const SizedBox(height: 16),
                const Text('Your conversations will appear here',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('Open a friend’s profile and start a private conversation.',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
                if (onExplore != null) TextButton.icon(onPressed: onExplore,
                  icon: const Icon(Icons.explore), label: const Text('Explore people')),
              ],
            )));
          }
          return ListView.builder(itemCount: docs.length, itemBuilder: (context, index) {
            final doc = docs[index], data = doc.data();
            final names = Map<String, dynamic>.from(data['participantNames'] as Map? ?? {});
            final otherUid = (data['participants'] as List).cast<String>().firstWhere((id) => id != uid, orElse: () => uid);
            final otherName = _name({'name': names[otherUid]});
            return ListTile(
              leading: const CircleAvatar(backgroundColor: Color(0xFF7133B7),
                child: Icon(Icons.person, color: Colors.white)),
              title: Text(otherName, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text((data['lastMessage'] ?? 'Start a conversation').toString(),
                maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => ChatConversationScreen(
                  conversationId: doc.id, otherUid: otherUid, userName: otherName))),
            );
          });
        },
      ),
    );
  }
}

class ChatConversationScreen extends StatefulWidget {
  final String conversationId;
  final String otherUid;
  final String userName;
  const ChatConversationScreen({super.key, required this.conversationId,
    required this.otherUid, required this.userName});

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _controller = TextEditingController();
  final _picker = ImagePicker();
  final _recorder = AudioRecorder();
  bool _sending = false;
  bool _recording = false;
  DateTime? _recordingStartedAt;
  String? _recordingPath;
  String get _uid => _auth.currentUser!.uid;
  DocumentReference<Map<String, dynamic>> get _conversation =>
      _db.collection('conversations').doc(widget.conversationId);
  CollectionReference<Map<String, dynamic>> get _messages =>
      _conversation.collection('messages');

  Future<void> _send({String? imageBase64, String? audioBase64, int? audioDurationMs}) async {
    final text = _controller.text.trim();
    if (text.isEmpty && (imageBase64 == null || imageBase64.isEmpty) && (audioBase64 == null || audioBase64.isEmpty)) return;
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await _messages.add({
        'uid': _uid,
        'text': text,
        if (imageBase64 != null) 'imageBase64': imageBase64,
        if (audioBase64 != null) 'audioBase64': audioBase64,
        if (audioDurationMs != null) 'audioDurationMs': audioDurationMs,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await _conversation.update({
        'lastMessage': audioBase64 != null ? '🎤 Voice message' : (imageBase64 != null ? (text.isEmpty ? '📷 Photo' : '📷 $text') : text),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _controller.clear();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Message not sent: $error')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleVoiceRecording() async {
    if (_sending) return;
    if (_recording) {
      await _finishVoiceRecording();
      return;
    }
    try {
      final permission = await Permission.microphone.request();
      if (!permission.isGranted) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission is required to record a voice message.')));
        return;
      }
      if (!await _recorder.hasPermission()) return;
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/chippi_voice_${DateTime.now().microsecondsSinceEpoch}.m4a';
      await _recorder.start(const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 24000,
        sampleRate: 16000,
        numChannels: 1,
      ), path: path);
      if (!mounted) return;
      setState(() {
        _recording = true;
        _recordingStartedAt = DateTime.now();
        _recordingPath = path;
      });
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start recording: $error')));
    }
  }

  Future<void> _finishVoiceRecording() async {
    try {
      final path = await _recorder.stop();
      final started = _recordingStartedAt;
      if (mounted) setState(() => _recording = false);
      if (path == null || started == null) return;
      final duration = DateTime.now().difference(started).inMilliseconds;
      final file = File(path);
      if (!await file.exists()) return;
      final bytes = await file.readAsBytes();
      if (duration < 700) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Voice message is too short.')));
        return;
      }
      if (duration > 30000 || bytes.length > 280000) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Voice messages must be 30 seconds or less and under 280 KB.')));
        return;
      }
      await _send(audioBase64: base64Encode(bytes), audioDurationMs: duration);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Voice message could not be sent: $error')));
    } finally {
      _recordingStartedAt = null;
      _recordingPath = null;
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery,
        imageQuality: 55, maxWidth: 900, maxHeight: 900);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 350000) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a smaller photo (under 350 KB after compression).')));
        return;
      }
      await _send(imageBase64: base64Encode(bytes));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Photo could not be sent: $error')));
    }
  }

  @override
  void dispose() { _controller.dispose(); _recorder.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120B24),
      appBar: AppBar(title: Text(widget.userName), backgroundColor: const Color(0xFF24143B)),
      body: Column(children: [
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _messages.orderBy('createdAt').limit(100).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return Center(child: Text('Chat unavailable: ${snapshot.error}'));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snapshot.data!.docs;
            if (docs.isEmpty) return const Center(child: Text('Start your conversation!'));
            return ListView.builder(reverse: true, padding: const EdgeInsets.all(12),
              itemCount: docs.length, itemBuilder: (context, index) {
                final data = docs[docs.length - 1 - index].data();
                final mine = data['uid'] == _uid;
                final image = data['imageBase64'] as String?;
                final audio = data['audioBase64'] as String?;
                final audioDuration = (data['audioDurationMs'] as num?)?.toInt() ?? 0;
                final text = (data['text'] ?? '').toString();
                return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.all(10), constraints: const BoxConstraints(maxWidth: 260),
                    decoration: BoxDecoration(color: mine ? const Color(0xFF7133B7) : const Color(0xFF302047),
                      borderRadius: BorderRadius.circular(14)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (image != null && image.isNotEmpty)
                        ClipRRect(borderRadius: BorderRadius.circular(9),
                          child: Image.memory(base64Decode(image), width: 220, fit: BoxFit.cover)),
                      if (audio != null && audio.isNotEmpty)
                        VoiceMessageBubble(audioBase64: audio, durationMs: audioDuration),
                      if (text.isNotEmpty) Text(text),
                    ]),
                  ),
                );
              });
          },
        )),
        SafeArea(child: Padding(padding: const EdgeInsets.all(10), child: Row(children: [
          IconButton(tooltip: 'Send photo', onPressed: _sending ? null : _pickPhoto,
            icon: const Icon(Icons.image_outlined, color: Color(0xFFFF83BE))),
          IconButton(tooltip: _recording ? 'Stop and send voice' : 'Record voice',
            onPressed: _sending ? null : _toggleVoiceRecording,
            icon: Icon(_recording ? Icons.stop_circle : Icons.mic,
              color: _recording ? Colors.redAccent : const Color(0xFFFF83BE))),
          Expanded(child: TextField(controller: _controller, maxLength: 1000,
            textInputAction: TextInputAction.send, onSubmitted: (_) => _send(),
            decoration: InputDecoration(counterText: '', hintText: _recording ? 'Recording voice...' : 'Write a message...',
              filled: true, fillColor: const Color(0xFF302047),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(22),
                borderSide: BorderSide.none)))),
          IconButton.filled(onPressed: _sending ? null : () => _send(),
            icon: const Icon(Icons.send_rounded)),
        ]))),
      ]),
    );
  }
}


class VoiceMessageBubble extends StatefulWidget {
  final String audioBase64;
  final int durationMs;
  const VoiceMessageBubble({super.key, required this.audioBase64, required this.durationMs});

  @override
  State<VoiceMessageBubble> createState() => _VoiceMessageBubbleState();
}

class _VoiceMessageBubbleState extends State<VoiceMessageBubble> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;
  bool _ready = false;

  String get _duration {
    final seconds = (widget.durationMs / 1000).ceil();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _toggle() async {
    try {
      if (_playing) {
        await _player.pause();
        if (mounted) setState(() => _playing = false);
        return;
      }
      if (!_ready) {
        await _player.setSource(BytesSource(base64Decode(widget.audioBase64), mimeType: 'audio/mp4'));
        _ready = true;
      }
      await _player.resume();
      if (mounted) setState(() => _playing = true);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not play voice message: $error')));
    }
  }

  @override
  void initState() {
    super.initState();
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = false);
    });
  }

  @override
  void dispose() { _player.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    IconButton(onPressed: _toggle, icon: Icon(_playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
      color: const Color(0xFFFF83BE), size: 34)),
    const Icon(Icons.graphic_eq, color: Color(0xFFCEAAFF)),
    const SizedBox(width: 8),
    Text(_duration, style: const TextStyle(fontSize: 12)),
  ]);
}
