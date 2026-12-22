import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';

class AudioRoomInfo {
  final String id, publicRoomId, title, channelName, hostUid, hostName;
  final int seatCount;
  const AudioRoomInfo({required this.id, required this.publicRoomId, required this.title, required this.channelName, required this.hostUid, required this.hostName, required this.seatCount});
  factory AudioRoomInfo.fromDocument(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    return AudioRoomInfo(
      id: document.id,
      publicRoomId: data['publicRoomId'] as String? ?? document.id,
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
  CollectionReference<Map<String, dynamic>> admins(String id) => room(id).collection('admins');
  CollectionReference<Map<String, dynamic>> kicks(String id) => room(id).collection('kicks');
  String get _uid => _auth.currentUser?.uid ?? (throw StateError('Please login first.'));
  String get _name {
    final user = _auth.currentUser!;
    return user.displayName?.trim().isNotEmpty == true ? user.displayName!.trim() : 'Chippi User';
  }

  static const Map<String, Duration> kickDurations = {
    '5 minutes': Duration(minutes: 5),
    '1 hour': Duration(hours: 1),
    '1 day': Duration(days: 1),
    '1 month': Duration(days: 30),
  };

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
    final roomRef = _rooms.doc();
    final candidates = <String>[];
    final registryRefs = <DocumentReference<Map<String, dynamic>>>[];
    final random = Random.secure();
    for (var i = 0; i < 30; i++) {
      final candidate = (1000000 + random.nextInt(9000000)).toString();
      if (candidates.contains(candidate)) continue;
      candidates.add(candidate);
      registryRefs.add(_firestore.collection('roomIds').doc(candidate));
    }
    final publicRoomId = await _firestore.runTransaction<String>((tx) async {
      final snapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final ref in registryRefs) {
        snapshots.add(await tx.get(ref));
      }
      var selected = -1;
      for (var i = 0; i < snapshots.length; i++) {
        if (!snapshots[i].exists) { selected = i; break; }
      }
      if (selected < 0) throw StateError('Could not allocate a Room ID. Please try again.');
      tx.set(registryRefs[selected], {
        'roomDocId': roomRef.id,
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(roomRef, {
        'title': cleanTitle, 'publicRoomId': candidates[selected],
        'channelName': channel, 'hostUid': user.uid,
        'hostName': user.displayName?.trim().isNotEmpty == true ? user.displayName!.trim() : 'Chippi User',
        'seatCount': seatCount, 'isActive': true, 'createdAt': FieldValue.serverTimestamp(),
      });
      return candidates[selected];
    });
    return AudioRoomInfo(id: roomRef.id, publicRoomId: publicRoomId, title: cleanTitle, channelName: channel, hostUid: user.uid,
      hostName: user.displayName?.trim().isNotEmpty == true ? user.displayName!.trim() : 'Chippi User', seatCount: seatCount);
  }

  Future<bool> isRoomOwner(String roomId) async {
    final snap = await room(roomId).get();
    return snap.data()?['hostUid'] == _uid;
  }

  Future<bool> isRoomAdmin(String roomId) async =>
      (await admins(roomId).doc(_uid).get()).exists;

  Future<bool> canKick(String roomId) async =>
      await isRoomOwner(roomId) || await isRoomAdmin(roomId);


  Stream<QuerySnapshot<Map<String, dynamic>>> watchRoomEntryEffects(String roomId) =>
      room(roomId).collection('entryEffects')
          .orderBy('createdAt', descending: true).limit(20).snapshots();

  Future<void> announceRoomEntry(String roomId) async {
    final uid = _uid;
    final profile = await _firestore.collection('users').doc(uid).get();
    final data = profile.data() ?? {};
    final effectId = (data['activeEntryEffectId'] ?? '').toString();
    if (effectId.isEmpty) return;
    final name = (data['name'] ?? _name).toString();
    final photoBase64 = (data['imageBase64'] ?? '').toString();
    final event = <String, dynamic>{
      'uid': uid,
      'name': name,
      'effectId': effectId,
      'createdAt': FieldValue.serverTimestamp(),
    };
    if (photoBase64.isNotEmpty && photoBase64.length <= 850000) {
      event['photoBase64'] = photoBase64;
    }
    await room(roomId).collection('entryEffects').add(event);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchSeats(String roomId) =>
      seats(roomId).orderBy('seatNumber').snapshots();

  Stream<QuerySnapshot<Map<String,dynamic>>> watchAdmins(String roomId) =>
      admins(roomId).orderBy('appointedAt').snapshots();

  Stream<QuerySnapshot<Map<String,dynamic>>> watchKicks(String roomId) =>
      kicks(roomId).orderBy('createdAt', descending: true).snapshots();

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchMyKick(String roomId) =>
      kicks(roomId).doc(_uid).snapshots();

  Future<void> ensureNotKicked(String roomId) async {
    final snap = await kicks(roomId).doc(_uid).get();
    if (!snap.exists) return;
    final data = snap.data()!;
    final permanent = data['permanent'] == true;
    final expiry = data['expiresAt'];
    final active = permanent || (expiry is Timestamp && expiry.toDate().isAfter(DateTime.now()));
    if (active) throw StateError('You are kicked from this room.');
    await snap.reference.delete();
  }

  Future<void> appointAdmin(String roomId, {required String userId, required String name}) async {
    if (!await isRoomOwner(roomId)) throw StateError('Only the Room Owner can appoint Admins.');
    if (userId == _uid) throw StateError('Room Owner does not need Admin permission.');
    await admins(roomId).doc(userId).set({
      'uid': userId, 'name': name, 'appointedBy': _uid,
      'appointedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeAdmin(String roomId, String userId) async {
    if (!await isRoomOwner(roomId)) throw StateError('Only the Room Owner can remove Admins.');
    await admins(roomId).doc(userId).delete();
  }

  Future<void> joinSeat(String roomId, int seatNumber) async {
    final kick = await kicks(roomId).doc(_uid).get();
    if (kick.exists) {
      final data = kick.data()!;
      final permanent = data['permanent'] == true;
      final expiry = data['expiresAt'];
      final active = permanent || (expiry is Timestamp && expiry.toDate().isAfter(DateTime.now()));
      if (active) throw StateError('You are kicked from this room.');
      await kick.reference.delete();
    }
    final ref = seats(roomId).doc('$seatNumber');
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (data?['locked'] == true) throw StateError('This seat is locked.');
      if (data?['uid'] != null && data?['uid'] != _uid) throw StateError('This seat is occupied.');
      tx.set(ref, {'seatNumber': seatNumber, 'uid': _uid, 'name': _name, 'muted': true, 'moderatorMuted': false, 'locked': false, 'joinedAt': FieldValue.serverTimestamp()});
    });
  }

  Future<void> leaveSeat(String roomId, int seatNumber) async {
    final ref = seats(roomId).doc('$seatNumber');
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (snap.data()?['uid'] == _uid) tx.delete(ref);
    });
  }

  Future<void> kickUser(String roomId, {required String targetUid, required String targetName, required String duration}) async {
    final owner = await isRoomOwner(roomId);
    final admin = await isRoomAdmin(roomId);
    if (!owner && !admin) throw StateError('Only appointed Room Admins can kick members.');
    if (targetUid == _uid && !owner) throw StateError('You cannot kick yourself.');
    if (!owner && (await admins(roomId).doc(targetUid).get()).exists) {
      throw StateError('Admins cannot kick another Admin.');
    }
    if (targetUid == (await room(roomId).get()).data()?['hostUid'] && !owner) {
      throw StateError('Admins cannot kick the Room Owner.');
    }
    final permanent = duration == 'Permanent';
    final length = kickDurations[duration];
    if (!permanent && length == null) throw ArgumentError('Invalid kick duration.');
    final now = DateTime.now();
    await kicks(roomId).doc(targetUid).set({
      'uid': targetUid, 'name': targetName, 'duration': duration,
      'permanent': permanent,
      'expiresAt': permanent ? null : Timestamp.fromDate(now.add(length!)),
      'createdBy': _uid, 'createdAt': FieldValue.serverTimestamp(),
    });
    final occupied = await seats(roomId).where('uid', isEqualTo: targetUid).get();
    final batch = _firestore.batch();
    for (final doc in occupied.docs) { batch.delete(doc.reference); }
    if (occupied.docs.isNotEmpty) await batch.commit();
  }

  Future<void> unkickUser(String roomId, String targetUid) async {
    if (!await isRoomOwner(roomId)) throw StateError('Only the Room Owner can remove a Kick.');
    await kicks(roomId).doc(targetUid).delete();
  }

  Future<void> setSeatLocked(String roomId, int seatNumber, bool locked) async {
    if (!await canKick(roomId)) {
      throw StateError('Only the Room Owner or appointed Room Admins can manage seat locks.');
    }
    final ref = seats(roomId).doc('$seatNumber');
    final snap = await ref.get();
    if (!snap.exists) {
      if (!locked) return;
      await ref.set({
        'seatNumber': seatNumber,
        'uid': null,
        'name': '',
        'muted': true,
        'locked': true,
      });
      return;
    }
    await ref.update({'locked': locked});
  }

  Future<void> setSeatMuted(String roomId, int seatNumber, bool muted) async {
    if (!await canKick(roomId)) throw StateError('Only the Room Owner or appointed Admins can mute members.');
    await seats(roomId).doc('$seatNumber').update({'moderatorMuted': muted});
  }

  Future<void> setOwnSeatMuted(String roomId, int seatNumber, bool muted) async {
    final ref = seats(roomId).doc('$seatNumber');
    final snap = await ref.get();
    if (snap.data()?['uid'] != _uid) {
      throw StateError('You can change the microphone only on your own seat.');
    }
    await ref.update({'muted': muted});
  }

  Future<void> removeSeatMember(String roomId, int seatNumber) async {
    final owner = await isRoomOwner(roomId);
    final admin = await isRoomAdmin(roomId);
    if (!owner && !admin) {
      throw StateError('Only the Room Owner or appointed Admins can remove a member from the microphone.');
    }
    final ref = seats(roomId).doc('$seatNumber');
    final snap = await ref.get();
    if (!snap.exists) return;
    final targetUid = snap.data()?['uid'] as String? ?? '';
    if (targetUid.isEmpty) return;
    final roomData = (await room(roomId).get()).data() ?? {};
    if (!owner && targetUid == (roomData['hostUid'] as String? ?? '')) {
      throw StateError('Room Admins cannot remove the Room Owner from the microphone.');
    }
    if (!owner && (await admins(roomId).doc(targetUid).get()).exists) {
      throw StateError('Room Admins cannot remove another Room Admin from the microphone.');
    }
    if (snap.data()?['locked'] == true) {
      await ref.set({
        'seatNumber': seatNumber,
        'uid': null,
        'name': '',
        'muted': true,
        'moderatorMuted': false,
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
    if (snap.data()?['hostUid'] != _uid) throw StateError('Only the Room Owner can close this room.');
    await doc.update({'isActive': false, 'closedAt': FieldValue.serverTimestamp()});
  }
}
