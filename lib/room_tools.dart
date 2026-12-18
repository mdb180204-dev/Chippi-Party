import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'services/audio_room_service.dart';

class RoomToolsBar extends StatelessWidget {
  const RoomToolsBar({super.key, required this.roomId, required this.isHost, required this.micEnabled, required this.onToggleMic});
  final String roomId;
  final bool isHost;
  final bool micEnabled;
  final VoidCallback onToggleMic;
  AudioRoomService get service => AudioRoomService();

  void _message(BuildContext context, String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: roomId));
    _message(context, 'Room ID copied. Share it with your friends.');
  }

  void _members(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF24143B),
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * .65,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Room Members',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: service.watchParticipants(roomId),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) return const Center(child: Text('Could not load members'));
                    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                    final now = DateTime.now();
                    final docs = snapshot.data!.docs.where((doc) {
                      final lastSeen = doc.data()['lastSeen'];
                      return lastSeen is Timestamp &&
                          now.difference(lastSeen.toDate()) <= const Duration(minutes: 2);
                    }).toList();
                    if (docs.isEmpty) {
                      return const Center(
                        child: Text('No members in this room yet', style: TextStyle(color: Colors.white70)),
                      );
                    }
                    return ListView(
                      children: docs.map((doc) {
                        final data = doc.data();
                        final isMe = data['uid'] == FirebaseAuth.instance.currentUser?.uid;
                        return ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFF69349A),
                            child: Icon(Icons.person, color: Colors.white),
                          ),
                          title: Text(
                            data['name'] as String? ?? 'Chippi User',
                            style: const TextStyle(color: Colors.white),
                          ),
                          subtitle: const Text('In this room', style: TextStyle(color: Colors.greenAccent)),
                          trailing: isMe
                              ? const Text('You', style: TextStyle(color: Colors.pinkAccent))
                              : isHost
                                  ? StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                                      stream: service.watchAdmins(roomId),
                                      builder: (context, adminSnapshot) {
                                        final isAdmin = adminSnapshot.data?.docs
                                                .any((admin) => admin.id == data['uid']) ??
                                            false;
                                        return IconButton(
                                          tooltip: isAdmin ? 'Remove room admin' : 'Make room admin',
                                          icon: Icon(
                                            isAdmin ? Icons.admin_panel_settings : Icons.admin_panel_settings_outlined,
                                            color: isAdmin ? Colors.amber : Colors.white70,
                                          ),
                                          onPressed: adminSnapshot.hasError
                                              ? null
                                              : () async {
                                                  try {
                                                    if (isAdmin) {
                                                      await service.removeRoomAdmin(roomId, data['uid'] as String);
                                                    } else {
                                                      await service.assignRoomAdmin(
                                                        roomId,
                                                        data['uid'] as String,
                                                        data['name'] as String? ?? 'Chippi User',
                                                      );
                                                    }
                                                  } catch (error) {
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(context).showSnackBar(
                                                        SnackBar(content: Text('Admin update failed: $error')),
                                                      );
                                                    }
                                                  }
                                                },
                                        );
                                      },
                                    )
                                  : null,
                        );
                      }).toList(),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _chat(BuildContext context) {
    final controller = TextEditingController();
    bool sending = false;
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      backgroundColor: const Color(0xFF24143B),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * .72,
            child: Column(children: [
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text('Room Chat', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: service.watchMessages(roomId),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) return const Center(child: Text('Chat could not load'));
                    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                    final docs = snapshot.data!.docs;
                    if (docs.isEmpty) return const Center(child: Text('Be the first to say hello!', style: TextStyle(color: Colors.white70)));
                    return ListView.builder(
                      reverse: true, padding: const EdgeInsets.all(12), itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final data = docs[index].data();
                        final mine = data['uid'] == FirebaseAuth.instance.currentUser?.uid;
                        return Align(
                          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.all(10),
                            constraints: const BoxConstraints(maxWidth: 280),
                            decoration: BoxDecoration(
                              color: mine ? const Color(0xFF7137A5) : const Color(0xFF382451),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(data['name'] as String? ?? 'Member', style: const TextStyle(color: Colors.pinkAccent, fontSize: 11)),
                              Text(data['text'] as String? ?? '', style: const TextStyle(color: Colors.white)),
                            ]),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                  child: Row(children: [
                    Expanded(child: TextField(
                      controller: controller, maxLength: 300,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        hintText: 'Write a room message...', counterText: '',
                        filled: true, fillColor: Color(0xFF170D29), border: OutlineInputBorder(),
                      ),
                    )),
                    IconButton(
                      onPressed: sending ? null : () async {
                        final value = controller.text.trim();
                        if (value.isEmpty) return;
                        setSheetState(() => sending = true);
                        try {
                          await service.sendMessage(roomId, value);
                          controller.clear();
                        } catch (error) {
                          if (sheetContext.mounted) {
                            ScaffoldMessenger.of(sheetContext).showSnackBar(SnackBar(content: Text('Message failed: ' + error.toString())));
                          }
                        } finally {
                          if (sheetContext.mounted) setSheetState(() => sending = false);
                        }
                      },
                      icon: const Icon(Icons.send, color: Colors.pinkAccent),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    ).whenComplete(controller.dispose);
  }

  void _gifts(BuildContext context) {
    const gifts = [
      ['🌹', 'Rose', '100 CC'], ['❤️', 'Heart', '500 CC'],
      ['💝', 'Love Gift', '1,000 CC'], ['👑', 'Crown', '5,000 CC'],
      ['🎁', 'Premium', '10,000 CC'], ['💎', 'Mega Gift', '500,000 CC'],
    ];
    showModalBottomSheet(
      context: context, backgroundColor: const Color(0xFF24143B),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Room Gifts', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            GridView.count(
              shrinkWrap: true, crossAxisCount: 3, childAspectRatio: 1.2,
              children: gifts.map((gift) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(gift[0], style: const TextStyle(fontSize: 30)),
                Text(gift[1], style: const TextStyle(color: Colors.white)),
                Text(gift[2], style: const TextStyle(color: Colors.amber, fontSize: 11)),
              ])).toList(),
            ),
            const SizedBox(height: 8),
            const Text(
              'Gift catalogue preview only. Sending is disabled until a secure server-side wallet transaction is deployed. No CC will be charged here.',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
    decoration: const BoxDecoration(color: Color(0xFF24143B)),
    child: SafeArea(
      top: false,
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _item(context, Icons.people_alt, 'Members', () => _members(context)),
        _item(context, Icons.chat_bubble_outline, 'Chat', () => _chat(context)),
        _item(context, Icons.card_giftcard, 'Gift', () => _gifts(context)),
        _item(context, micEnabled ? Icons.mic : Icons.mic_off, micEnabled ? 'Mute' : 'Unmute', onToggleMic),
        _item(context, Icons.copy, 'Copy ID', () => _copy(context)),
      ]),
    ),
  );

  Widget _item(BuildContext context, IconData icon, String label, VoidCallback onTap) => InkWell(
    onTap: onTap, borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: Colors.pinkAccent, size: 23),
        const SizedBox(height: 3),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ]),
    ),
  );
}
