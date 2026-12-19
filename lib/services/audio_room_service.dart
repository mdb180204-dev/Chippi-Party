import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AudioRoomInfo {
  final String id, title, channelName, hostUid, hostName;
  final int seatCount;
  const AudioRoomInfo({required this.id, required this.title, required this.channelName, required this.hostUid, required this.hostName, required this.seatCount});
  factory AudioRoomInfo.fromDocument(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    return AudioRoomInfo(
      id: document.id,
      title: data['title'] as String? ?? 'Chippi Audio Room',
      channelName: data['channelName'] as String? ?? '',
      hostUid: data['hostUid'] as String? ?? '',
      hostName: data['hostName'] as String? ?? 'Chippi User',
      seatCount: (data['seatCount'] as num?)?.toInt() ?? 16,
    );
  }
}

class AudioRoomService {
  AudioRoomService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  CollectionReference<Map<String, dynamic>> get _rooms => _firestore.collection('audioRooms');
  DocumentReference<Map<String, dynamic>> room(String id) => _rooms.doc(id);
  CollectionReference<Map<String, dynamic>> seats(String id) => room(id).collection('seats');
  CollectionReference<Map<String, dynamic>> messages(String id) => room(id).collection('messages');
  CollectionReference<Map<String, dynamic>> participants(String id) => room(id).collection('participants');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchParticipants(String roomId) =>
      participants(roomId).orderBy('name').snapshots();

  CollectionReference<Map<String, dynamic>> admins(String roomId) =>
      room(roomId).collection('admins');

  CollectionReference<Map<String, dynamic>> seatInvites(String roomId) =>
      room(roomId).collection('seatInvites');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchMySeatInvites(String roomId) =>
      seatInvites(roomId)
          .where('targetUid', isEqualTo: _uid)
          .where('status', isEqualTo: 'pending')
          .snapshots();

  Future<void> respondToSeatInvite(
    String roomId, String inviteId, bool accept,
  ) async {
    final inviteRef = seatInvites(roomId).doc(inviteId);
    await _firestore.runTransaction((tx) async {
      final inviteSnap = await tx.get(inviteRef);
      final invite = inviteSnap.data();
      if (!inviteSnap.exists || invite == null ||
          invite['targetUid'] != _uid || invite['status'] != 'pending') {
        throw StateError('This invitation is no longer available.');
      }
      if (!accept) {
        tx.update(inviteRef, {'status': 'declined'});
        return;
      }
      final seatNumber = (invite['seatNumber'] as num?)?.toInt();
      if (seatNumber == null || seatNumber < 1) {
        throw StateError('Invalid seat invitation.');
      }
      final seatRef = seats(roomId).doc('$seatNumber');
      final seatSnap = await tx.get(seatRef);
      final seat = seatSnap.data();
      if (seat?['locked'] == true ||
          (seat?['uid'] != null && seat?['uid'] != _uid)) {
        throw StateError('The invited seat is no longer available.');
      }
      tx.set(seatRef, {
        'seatNumber': seatNumber,
        'uid': _uid,
        'name': _name,
        'muted': true,
        'locked': false,
        'joinedAt': FieldValue.serverTimestamp(),
      });
      tx.update(inviteRef, {'status': 'accepted'});
    });
  }

  Future<void> postRoomAnnouncement(String roomId, String message) async {
    await _verifyHost(roomId);
    final clean = message.trim();
    if (clean.isEmpty || clean.length > 180) {
      throw ArgumentError('Announcement must be 1–180 characters.');
    }
    await room(roomId).update({
      'announcement': clean,
      'announcementAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> clearRoomAnnouncement(String roomId) async {
    await _verifyHost(roomId);
    await room(roomId).update({
      'announcement': FieldValue.delete(),
      'announcementAt': FieldValue.delete(),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchAdmins(String roomId) =>
      admins(roomId).orderBy('name').snapshots();

  Future<void> assignRoomAdmin(String roomId, String targetUid, String targetName) async {
    await _verifyHost(roomId);
    final uid = targetUid.trim();
    final name = targetName.trim();
    if (uid.isEmpty || uid.length > 128) throw ArgumentError('Invalid member ID.');
    if (name.isEmpty || name.length > 40) throw ArgumentError('Invalid member name.');
    if (uid == _uid) throw ArgumentError('The room host is already the owner.');
    await admins(roomId).doc(uid).set({
      'uid': uid,
      'name': name,
      'assignedBy': _uid,
      'assignedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeRoomAdmin(String roomId, String targetUid) async {
    await _verifyHost(roomId);
    if (targetUid == _uid) throw ArgumentError('The room host cannot be removed.');
    await admins(roomId).doc(targetUid).delete();
  }

  Future<void> joinRoomPresence(String roomId) async {
    final uid = _uid;
    final ref = participants(roomId).doc(uid);
    final existing = await ref.get();
    final now = FieldValue.serverTimestamp();
    if (existing.exists) {
      await ref.update({'name': _name, 'lastSeen': now});
    } else {
      await ref.set({'uid': uid, 'name': _name, 'joinedAt': now, 'lastSeen': now});
    }
  }

  Future<void> touchRoomPresence(String roomId) async {
    final uid = _uid;
    final ref = participants(roomId).doc(uid);
    final existing = await ref.get();
    if (!existing.exists) {
      await joinRoomPresence(roomId);
      return;
    }
    await ref.update({'lastSeen': FieldValue.serverTimestamp()});
  }

  Future<void> leaveRoomPresence(String roomId) async {
    if (roomId.isEmpty || _auth.currentUser == null) return;
    await participants(roomId).doc(_uid).delete();
  }
  String get _uid => _auth.currentUser?.uid ?? (throw StateError('Please login first.'));
  String get _name {
    final user = _auth.currentUser!;
    return user.displayName?.trim().isNotEmpty == true ? user.displayName!.trim() : 'Chippi User';
  }

  Stream<List<AudioRoomInfo>> watchActiveRooms() => _rooms.where('isActive', isEqualTo: true).snapshots().map((s) {
    final rooms = s.docs.map(AudioRoomInfo.fromDocument).where((r) => r.channelName.isNotEmpty).toList();
    rooms.sort((a,b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return rooms;
  });

  Future<AudioRoomInfo> createRoom({required String title, required int seatCount}) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please login first.');
    if (![3,5,10,16,20,30].contains(seatCount)) throw ArgumentError('Invalid seat count.');
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty || cleanTitle.length > 40) throw ArgumentError('Enter a room name (up to 40 characters).');
    final channel = 'chippi_${DateTime.now().microsecondsSinceEpoch}_${user.uid.hashCode.abs()}';
    final doc = await _rooms.add({
      'title': cleanTitle, 'channelName': channel, 'hostUid': user.uid,
      'hostName': user.displayName?.trim().isNotEmpty == true ? user.displayName!.trim() : 'Chippi User',
      'seatCount': seatCount, 'isActive': true, 'createdAt': FieldValue.serverTimestamp(),
    });
    return AudioRoomInfo(id: doc.id, title: cleanTitle, channelName: channel, hostUid: user.uid,
      hostName: user.displayName?.trim().isNotEmpty == true ? user.displayName!.trim() : 'Chippi User', seatCount: seatCount);
  }

  Stream<QuerySnapshot<Map<String,dynamic>>> watchSeats(String roomId) =>
      seats(roomId).orderBy('seatNumber').snapshots();
  Stream<QuerySnapshot<Map<String,dynamic>>> watchMessages(String roomId) =>
      messages(roomId).orderBy('createdAt', descending: true).limit(100).snapshots();

  Future<void> _verifyHost(String roomId) async {
    final snap = await room(roomId).get();
    if (!snap.exists || snap.data()?['hostUid'] != _uid) {
      throw StateError('Only the room host can do this.');
    }
  }

  Future<void> joinSeat(String roomId, int seatNumber) async {
    if (seatNumber < 1) throw ArgumentError('Invalid seat number.');
    final roomSnap = await room(roomId).get();
    if (!roomSnap.exists || roomSnap.data()?['isActive'] != true) {
      throw StateError('This room is no longer active.');
    }
    final maxSeats = (roomSnap.data()?['seatCount'] as num?)?.toInt() ?? 0;
    if (seatNumber > maxSeats) throw ArgumentError('Invalid seat number.');
    final existingSeats = await seats(roomId).where('uid', isEqualTo: _uid).get();
    if (existingSeats.docs.any((doc) => doc.id != '$seatNumber')) {
      throw StateError('You are already sitting on another seat.');
    }
    final ref = seats(roomId).doc('$seatNumber');
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (data?['locked'] == true) throw StateError('This seat is locked.');
      if (data?['uid'] != null && data?['uid'] != _uid) {
        throw StateError('This seat is occupied.');
      }
      tx.set(ref, {
        'seatNumber': seatNumber,
        'uid': _uid,
        'name': _name,
        'muted': true,
        'locked': false,
        'joinedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> leaveSeat(String roomId, int seatNumber) async {
    final ref = seats(roomId).doc('$seatNumber');
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (snap.data()?['uid'] == _uid) tx.delete(ref);
    });
  }

  Future<void> setModeratedSeatMuted(String roomId, int seatNumber, bool muted) async {
    await _verifyModerator(roomId);
    final ref = seats(roomId).doc('$seatNumber');
    final snap = await ref.get();
    final uid = snap.data()?['uid'] as String?;
    if (uid == null) throw StateError('This seat is empty.');
    if (uid != _uid && await _isProtectedUser(roomId, uid) && !await _isHost(roomId)) {
      throw StateError('Room admins cannot mute the host or another admin.');
    }
    await ref.update({'muted': muted});
  }

  Future<void> kickMember(String roomId, String targetUid) async {
    await _verifyModerator(roomId);
    if (targetUid == _uid) throw StateError('You cannot kick yourself.');
    if (await _isProtectedUser(roomId, targetUid) && !await _isHost(roomId)) {
      throw StateError('Room admins cannot kick the host or another admin.');
    }
    final occupied = await seats(roomId).where('uid', isEqualTo: targetUid).get();
    final batch = _firestore.batch();
    for (final seat in occupied.docs) {
      batch.delete(seat.reference);
    }
    batch.delete(participants(roomId).doc(targetUid));
    await batch.commit();
  }

  Future<void> inviteMemberToSeat(
    String roomId, String targetUid, String targetName, int seatNumber,
  ) async {
    await _verifyModerator(roomId);
    if (targetUid == _uid || await _isProtectedUser(roomId, targetUid)) {
      throw StateError('Choose an ordinary room member.');
    }
    final roomSnap = await room(roomId).get();
    final maxSeats = (roomSnap.data()?['seatCount'] as num?)?.toInt() ?? 0;
    if (seatNumber < 1 || seatNumber > maxSeats) throw ArgumentError('Invalid seat.');
    final seat = await seats(roomId).doc('$seatNumber').get();
    if (seat.exists && (seat.data()?['locked'] == true || seat.data()?['uid'] != null)) {
      throw StateError('That seat is not available.');
    }
    final cleanName = targetName.trim();
    if (cleanName.isEmpty || cleanName.length > 40) throw ArgumentError('Invalid member name.');
    await room(roomId).collection('seatInvites').doc(targetUid).set({
      'targetUid': targetUid,
      'targetName': cleanName,
      'seatNumber': seatNumber,
      'status': 'pending',
      'invitedBy': _uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _verifyModerator(String roomId) async {
    final snap = await room(roomId).get();
    if (!snap.exists || snap.data()?['isActive'] != true) {
      throw StateError('This room is no longer active.');
    }
    if (snap.data()?['hostUid'] == _uid) return;
    final admin = await admins(roomId).doc(_uid).get();
    if (!admin.exists) throw StateError('Only the room host or an assigned admin can do this.');
  }

  Future<bool> _isHost(String roomId) async {
    final snap = await room(roomId).get();
    return snap.data()?['hostUid'] == _uid;
  }

  Future<bool> _isProtectedUser(String roomId, String uid) async {
    final roomSnap = await room(roomId).get();
    if (roomSnap.data()?['hostUid'] == uid) return true;
    return (await admins(roomId).doc(uid).get()).exists;
  }

  Future<void> setOwnSeatMuted(String roomId, int seatNumber, bool muted) async {
    final ref = seats(roomId).doc('$seatNumber');
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (snap.data()?['uid'] != _uid) {
        throw StateError('You no longer own this microphone seat.');
      }
      tx.update(ref, {'muted': muted});
    });
  }

  Future<void> setSeatLocked(String roomId, int seatNumber, bool locked) async {
    await _verifyHost(roomId);
    final ref = seats(roomId).doc('$seatNumber');
    if (locked) {
      await ref.set({
        'seatNumber': seatNumber,
        'uid': null,
        'name': '',
        'muted': true,
        'locked': true,
      });
    } else {
      await ref.delete();
    }
  }

  Future<void> setSeatMuted(String roomId, int seatNumber, bool muted) async {
    await _verifyHost(roomId);
    final ref = seats(roomId).doc('$seatNumber');
    await ref.update({'muted': muted});
  }

  Future<void> removeSeatMember(String roomId, int seatNumber) async {
    await _verifyHost(roomId);
    final ref = seats(roomId).doc('$seatNumber');
    final snap = await ref.get();
    if (snap.data()?['locked'] == true) {
      await ref.set({
        'seatNumber': seatNumber,
        'uid': null,
        'name': '',
        'muted': true,
        'locked': true,
      });
    } else {
      await ref.delete();
    }
  }

  Future<void> sendMessage(String roomId, String message) async {
    final clean = message.trim();
    if (clean.isEmpty) return;
    if (clean.length > 300) throw ArgumentError('Message is too long.');
    await messages(roomId).add({'uid': _uid, 'name': _name, 'text': clean, 'createdAt': FieldValue.serverTimestamp()});
  }

  Future<void> closeRoom(String roomId) async {
    if (roomId.isEmpty) return;
    final doc = room(roomId);
    final snap = await doc.get();
    if (snap.data()?['hostUid'] != _uid) throw StateError('Only the host can close this room.');
    await doc.update({'isActive': false, 'closedAt': FieldValue.serverTimestamp()});
  }
}
