import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';
import 'package:characters/characters.dart';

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
    final publicRoomId = await _firestore.runTransaction<String>((tx) async {
      // Read the Owner-controlled policy in the same transaction as allocation.
      final policyRef = _firestore.collection('platformConfig').doc('identifierPolicy');
      final policySnap = await tx.get(policyRef);
      final digits = (policySnap.data()?['roomIdDigits'] as num?)?.toInt() ?? 7;
      if (digits < 3 || digits > 12) {
        throw StateError('The configured Room ID length is invalid.');
      }
      final candidates = <String>[];
      final registryRefs = <DocumentReference<Map<String, dynamic>>>[];
      final random = Random.secure();
      for (var i = 0; i < 30; i++) {
        final buffer = StringBuffer(random.nextInt(9) + 1);
        for (var j = 1; j < digits; j++) {
          buffer.write(random.nextInt(10));
        }
        final candidate = buffer.toString();
        if (candidates.contains(candidate)) continue;
        candidates.add(candidate);
        registryRefs.add(_firestore.collection('roomIds').doc(candidate));
      }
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

  /// Resolves a public Room ID through its registry, then verifies that the
  /// room is still active and that its current ID matches the registry entry.
  /// Retired IDs and stale/tampered registry entries never open a room.
  Future<AudioRoomInfo?> findActiveRoomByPublicId(String rawPublicId) async {
    final publicId = rawPublicId.trim();
    if (publicId.isEmpty || publicId.runes.length > 32 ||
        publicId.contains('/') || publicId.contains(String.fromCharCode(92))) {
      throw ArgumentError('Enter a valid Room ID.');
    }
    final registrySnap = await _firestore.collection('roomIds').doc(publicId).get();
    if (!registrySnap.exists) return null;
    final registry = registrySnap.data() ?? <String, dynamic>{};
    if (registry['retired'] == true) return null;
    final roomDocId = registry['roomDocId'] as String?;
    if (roomDocId == null || roomDocId.isEmpty) return null;

    final roomSnap = await room(roomDocId).get();
    final data = roomSnap.data();
    if (!roomSnap.exists || data == null || data['isActive'] != true ||
        data['publicRoomId'] != publicId) {
      return null;
    }
    return AudioRoomInfo(
      id: roomSnap.id,
      publicRoomId: publicId,
      title: data['title'] as String? ?? 'Chippi Audio Room',
      channelName: data['channelName'] as String? ?? '',
      hostUid: data['hostUid'] as String? ?? '',
      hostName: data['hostName'] as String? ?? 'Chippi User',
      seatCount: (data['seatCount'] as num?)?.toInt() ?? 16,
    );
  }

  Future<bool> isRoomOwner(String roomId) async {
    final snap = await room(roomId).get();
    return snap.data()?['hostUid'] == _uid;
  }

  Future<bool> isRoomAdmin(String roomId) async =>
      (await admins(roomId).doc(_uid).get()).exists;

  Future<bool> canKick(String roomId) async =>
      await isRoomOwner(roomId) || await isRoomAdmin(roomId);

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

  Future<void> appointAdmin(String roomId, {required String publicUserId}) async {
    if (!await isRoomOwner(roomId)) throw StateError('Only the Room Owner can appoint Admins.');
    final cleanPublicId = publicUserId.trim();
    if (cleanPublicId.isEmpty || cleanPublicId.contains('/')) {
      throw ArgumentError('Enter a valid public User ID.');
    }
    final idSnap = await _firestore.collection('userIds').doc(cleanPublicId).get();
    final targetUid = idSnap.data()?['uid'] as String?;
    if (!idSnap.exists || targetUid == null || targetUid.isEmpty) {
      throw StateError('That public User ID was not found.');
    }
    if (targetUid == _uid) throw StateError('Room Owner does not need Admin permission.');
    final profileSnap = await _firestore.collection('users').doc(targetUid).get();
    if (!profileSnap.exists) throw StateError('User profile was not found.');
    final targetName = (profileSnap.data()?['name'] as String?)?.trim();
    await admins(roomId).doc(targetUid).set({
      'uid': targetUid,
      'publicUserId': cleanPublicId,
      'name': targetName?.isNotEmpty == true ? targetName : 'Chippi User',
      'appointedBy': _uid,
      'appointedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeAdmin(String roomId, String userId) async {
    if (!await isRoomOwner(roomId)) throw StateError('Only the Room Owner can remove Admins.');
    await admins(roomId).doc(userId).delete();
  }

  Future<void> joinSeat(String roomId, int seatNumber) async {
    final kickRef = kicks(roomId).doc(_uid);
    final seatRef = seats(roomId).doc('$seatNumber');
    await _firestore.runTransaction((tx) async {
      // Read every document before writing so kick expiry and seat allocation
      // are evaluated atomically and cannot race with a concurrent kick.
      final kickSnap = await tx.get(kickRef);
      final seatSnap = await tx.get(seatRef);
      if (kickSnap.exists) {
        final data = kickSnap.data()!;
        final permanent = data['permanent'] == true;
        final expiry = data['expiresAt'];
        final active = permanent ||
            (expiry is Timestamp && expiry.toDate().isAfter(DateTime.now()));
        if (active) throw StateError('You are kicked from this room.');
        tx.delete(kickRef);
      }
      final data = seatSnap.data();
      if (data?['locked'] == true) throw StateError('This seat is locked.');
      if (data?['uid'] != null && data?['uid'] != _uid) {
        throw StateError('This seat is occupied.');
      }
      tx.set(seatRef, {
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

  Future<void> kickUser(String roomId, {required String targetUid, required String targetName, required String duration}) async {
    final roomSnap = await room(roomId).get();
    final hostUid = roomSnap.data()?['hostUid'] as String?;
    final owner = hostUid == _uid;
    final admin = await isRoomAdmin(roomId);
    if (!owner && !admin) throw StateError('Only appointed Room Admins can kick members.');
    if (targetUid == hostUid) throw StateError('The Room Owner cannot be kicked.');
    if (targetUid == _uid) throw StateError('You cannot kick yourself.');
    if (!owner && (await admins(roomId).doc(targetUid).get()).exists) {
      throw StateError('Admins cannot kick another Admin.');
    }
    final permanent = duration == 'Permanent';
    final length = kickDurations[duration];
    if (!permanent && length == null) throw ArgumentError('Invalid kick duration.');
    final now = DateTime.now();
    final kickRef = kicks(roomId).doc(targetUid);
    final occupied = await seats(roomId).where('uid', isEqualTo: targetUid).get();
    // Commit the kick and seat removals together. A concurrent join reads the
    // same kick document in its transaction, so Firestore forces it to retry.
    final batch = _firestore.batch();
    batch.set(kickRef, {
      'uid': targetUid,
      'name': targetName,
      'duration': duration,
      'permanent': permanent,
      'expiresAt': permanent ? null : Timestamp.fromDate(now.add(length!)),
      'createdBy': _uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    for (final doc in occupied.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  Future<void> unkickUser(String roomId, String targetUid) async {
    if (!await isRoomOwner(roomId)) throw StateError('Only the Room Owner can remove a Kick.');
    await kicks(roomId).doc(targetUid).delete();
  }

  Future<void> setSeatLocked(String roomId, int seatNumber, bool locked) async {
    final owner = await isRoomOwner(roomId);
    final admin = await isRoomAdmin(roomId);
    if (!owner && !admin) {
      throw StateError('Only the Room Owner or an appointed Room Admin can lock or unlock seats.');
    }
    final ref = seats(roomId).doc('$seatNumber');
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      final occupiedUid = data?['uid'] as String? ?? '';
      if (locked) {
        if (occupiedUid.isNotEmpty) {
          throw StateError('Only an empty seat can be locked.');
        }
        tx.set(ref, {
          'seatNumber': seatNumber,
          'uid': null,
          'name': '',
          'muted': true,
          'locked': true,
        });
      } else {
        if (data?['locked'] != true) return;
        tx.delete(ref);
      }
    });
  }

  Future<void> setSeatMuted(String roomId, int seatNumber, bool muted) async {
    final seatRef = seats(roomId).doc('$seatNumber');
    final roomRef = room(roomId);
    final myAdminRef = admins(roomId).doc(_uid);
    await _firestore.runTransaction((tx) async {
      final seatSnap = await tx.get(seatRef);
      final roomSnap = await tx.get(roomRef);
      final myAdminSnap = await tx.get(myAdminRef);
      final targetUid = seatSnap.data()?['uid'] as String? ?? '';
      if (targetUid.isEmpty) throw StateError('This seat is empty.');
      final owner = roomSnap.data()?['hostUid'] == _uid;
      if (!owner && !myAdminSnap.exists) {
        throw StateError('Only the Room Owner or appointed Admins can mute members.');
      }
      if (!owner) {
        if (targetUid == roomSnap.data()?['hostUid']) {
          throw StateError('Room Admins cannot mute the Room Owner.');
        }
        final targetAdminSnap = await tx.get(admins(roomId).doc(targetUid));
        if (targetAdminSnap.exists) {
          throw StateError('Room Admins can only mute ordinary members.');
        }
      }
      tx.update(seatRef, {'muted': muted});
    });
  }

  Future<void> removeSeatMember(String roomId, int seatNumber) async {
    if (!await canKick(roomId)) throw StateError('Only the Room Owner or appointed Admins can remove members.');
    final ref = seats(roomId).doc('$seatNumber');
    final snap = await ref.get();
    if (!await isRoomOwner(roomId) &&
        (await admins(roomId).doc(snap.data()?['uid'] as String? ?? '').get()).exists) {
      throw StateError('Admins cannot remove another Admin.');
    }
    if (snap.data()?['locked'] == true) {
      await ref.set({'seatNumber': seatNumber, 'uid': null, 'name': '', 'muted': true, 'locked': true});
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
