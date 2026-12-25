import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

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
  bool _sending = false;
  String get _uid => _auth.currentUser!.uid;
  DocumentReference<Map<String, dynamic>> get _conversation =>
      _db.collection('conversations').doc(widget.conversationId);
  CollectionReference<Map<String, dynamic>> get _messages =>
      _conversation.collection('messages');

  Future<void> _send({String? imageBase64}) async {
    final text = _controller.text.trim();
    if (text.isEmpty && (imageBase64 == null || imageBase64.isEmpty)) return;
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await _messages.add({
        'uid': _uid,
        'text': text,
        if (imageBase64 != null) 'imageBase64': imageBase64,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await _conversation.update({
        'lastMessage': imageBase64 != null ? (text.isEmpty ? '📷 Photo' : '📷 $text') : text,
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
  void dispose() { _controller.dispose(); super.dispose(); }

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
          Expanded(child: TextField(controller: _controller, maxLength: 1000,
            textInputAction: TextInputAction.send, onSubmitted: (_) => _send(),
            decoration: InputDecoration(counterText: '', hintText: 'Write a message...',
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
