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
                              : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                                  stream: service.watchAdmins(roomId),
                                  builder: (context, adminSnapshot) {
                                    final admins = adminSnapshot.data?.docs ?? [];
                                    final viewerUid = FirebaseAuth.instance.currentUser?.uid;
                                    final targetUid = data['uid'] as String? ?? '';
                                    final viewerIsAdmin = admins.any((a) => a.id == viewerUid);
                                    final targetIsAdmin = admins.any((a) => a.id == targetUid);
                                    final canModerate = isHost || viewerIsAdmin;
                                    if (!canModerate || targetUid.isEmpty) return const SizedBox.shrink();
                                    return PopupMenuButton<String>(
                                      icon: const Icon(Icons.more_vert, color: Colors.white70),
                                      color: const Color(0xFF382451),
                                      onSelected: (action) async {
                                        if (action == 'make_admin' || action == 'remove_admin') {
                                          try {
                                            if (action == 'make_admin') {
                                              await service.assignRoomAdmin(
                                                roomId, targetUid,
                                                data['name'] as String? ?? 'Chippi User',
                                              );
                                            } else {
                                              await service.removeRoomAdmin(roomId, targetUid);
                                            }
                                            if (context.mounted) _message(context, 'Room admin list updated.');
                                          } catch (error) {
                                            if (context.mounted) _message(context, 'Admin update failed: $error');
                                          }
                                        } else {
                                          await _moderateMember(
                                            context, targetUid,
                                            data['name'] as String? ?? 'Chippi User',
                                            action,
                                          );
                                        }
                                      },
                                      itemBuilder: (context) => [
                                        if (isHost)
                                          PopupMenuItem(
                                            value: targetIsAdmin ? 'remove_admin' : 'make_admin',
                                            child: Text(targetIsAdmin ? 'Remove Admin' : 'Make Admin'),
                                          ),
                                        if (!targetIsAdmin)
                                          const PopupMenuItem(value: 'mute', child: Text('Mute')),
                                        if (!targetIsAdmin)
                                          const PopupMenuItem(value: 'unmute', child: Text('Unmute')),
                                        if (!targetIsAdmin)
                                          const PopupMenuItem(value: 'invite', child: Text('Invite to seat')),
                                        if (!targetIsAdmin)
                                          const PopupMenuItem(value: 'kick', child: Text('Kick from room')),
                                      ],
                                    );
                                  },
                                ),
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

  Future<void> _inviteToSeat(BuildContext context, String uid, String name) async {
    final controller = TextEditingController();
    final seatNumber = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF24143B),
        title: const Text('Invite to seat', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            labelText: 'Seat number',
            labelStyle: TextStyle(color: Colors.white70),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value != null) Navigator.pop(dialogContext, value);
            },
            child: const Text('Invite'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (seatNumber == null) return;
    try {
      await service.inviteMemberToSeat(roomId, uid, name, seatNumber);
      if (context.mounted) _message(context, 'Seat invitation sent.');
    } catch (error) {
      if (context.mounted) _message(context, 'Invitation failed: $error');
    }
  }

  Future<void> _moderateMember(
    BuildContext context, String uid, String name, String action,
  ) async {
    try {
      if (action == 'kick') {
        await service.kickMember(roomId, uid);
        if (context.mounted) _message(context, 'Member removed from the room.');
      } else if (action == 'invite') {
        await _inviteToSeat(context, uid, name);
      } else if (action == 'mute' || action == 'unmute') {
        final seats = await service.seats(roomId).where('uid', isEqualTo: uid).get();
        if (seats.docs.isEmpty) throw StateError('This member is not seated.');
        final seatNumber = (seats.docs.first.data()['seatNumber'] as num).toInt();
        await service.setModeratedSeatMuted(roomId, seatNumber, action == 'mute');
        if (context.mounted) _message(context, action == 'mute' ? 'Member muted.' : 'Member unmuted.');
      }
    } catch (error) {
      if (context.mounted) _message(context, 'Action failed: $error');
    }
  }

  void _announcement(BuildContext context) {
    if (!isHost) {
      _message(context, 'Only the room host can manage announcements.');
      return;
    }
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF24143B),
        title: const Text('Room announcement', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          maxLength: 180,
          maxLines: 3,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Write an announcement for everyone...',
            hintStyle: TextStyle(color: Colors.white54),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await service.clearRoomAnnouncement(roomId);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (context.mounted) _message(context, 'Announcement cleared.');
              } catch (error) {
                if (context.mounted) _message(context, 'Could not clear: $error');
              }
            },
            child: const Text('Clear'),
          ),
          TextButton(
            onPressed: () async {
              try {
                await service.postRoomAnnouncement(roomId, controller.text);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (context.mounted) _message(context, 'Announcement posted.');
              } catch (error) {
                if (context.mounted) _message(context, 'Could not post: $error');
              }
            },
            child: const Text('Post'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  void _myInvites(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF24143B),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * .45,
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: service.watchMySeatInvites(roomId),
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Center(child: Text('Could not load invitations'));
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final docs = snapshot.data!.docs;
              if (docs.isEmpty) return const Center(child: Text('No pending seat invitations', style: TextStyle(color: Colors.white70)));
              return ListView(
                children: docs.map((doc) {
                  final data = doc.data();
                  final seat = (data['seatNumber'] as num?)?.toInt() ?? 0;
                  return ListTile(
                    title: Text('Invitation to Seat $seat', style: const TextStyle(color: Colors.white)),
                    subtitle: Text('From: ${data['invitedBy'] ?? 'Room Admin'}', style: const TextStyle(color: Colors.white70)),
                    trailing: Wrap(
                      children: [
                        IconButton(
                          tooltip: 'Accept invitation',
                          icon: const Icon(Icons.check_circle, color: Colors.greenAccent),
                          onPressed: () async {
                            try {
                              await service.respondToSeatInvite(roomId, doc.id, true);
                              if (sheetContext.mounted) _message(sheetContext, 'Invitation accepted. You joined the seat muted.');
                            } catch (error) {
                              if (sheetContext.mounted) _message(sheetContext, 'Could not accept: $error');
                            }
                          },
                        ),
                        IconButton(
                          tooltip: 'Decline invitation',
                          icon: const Icon(Icons.cancel, color: Colors.redAccent),
                          onPressed: () async {
                            try {
                              await service.respondToSeatInvite(roomId, doc.id, false);
                            } catch (error) {
                              if (sheetContext.mounted) _message(sheetContext, 'Could not decline: $error');
                            }
                          },
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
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
        _item(context, Icons.mark_chat_unread, 'Invites', () => _myInvites(context)),
        _item(context, Icons.campaign, 'Notice', () => _announcement(context)),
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
