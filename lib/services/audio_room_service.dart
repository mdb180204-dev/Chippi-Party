import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';

class AudioRoomInfo {
  final String id, publicRoomId, title, category, channelName, hostUid, hostName;
  final int seatCount;
  const AudioRoomInfo({required this.id, required this.publicRoomId, required this.title, required this.category, required this.channelName, required this.hostUid, required this.hostName, required this.seatCount});
  factory AudioRoomInfo.fromDocument(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    return AudioRoomInfo(
      id: document.id,
      publicRoomId: data['publicRoomId'] as String? ?? document.id,
      title: data['title'] as String? ?? 'Chippi Audio Room',
      category: data['category'] as String? ?? 'Chippi Room',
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
  CollectionReference<Map<String, dynamic>> members(String id) => room(id).collection('members');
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

  Future<AudioRoomInfo> createRoom({required String title, required String category, required int seatCount}) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please login first.');
    final configSnap = await _firestore.collection('platformConfig').doc('global').get();
    final settings = configSnap.data()?['settings'] as Map<String, dynamic>? ?? {};
    final roomSettings = settings['rooms'] as Map<String, dynamic>? ?? {};
    if (roomSettings['creationEnabled'] == false) {
      throw StateError('Room creation is temporarily disabled by the platform Owner.');
    }
    final configuredSeats = (roomSettings['allowedSeatCounts'] as List<dynamic>?)
        ?.whereType<num>().map((value) => value.toInt()).toSet() ?? {3, 5, 10, 16, 20, 30};
    final configuredCategories = (roomSettings['allowedCategories'] as List<dynamic>?)
        ?.whereType<String>().toSet() ?? {'Boss Room', 'Chippi Room', 'Birthday Room'};
    if (![3,5,10,16,20,30].contains(seatCount) || !configuredSeats.contains(seatCount)) {
      throw ArgumentError('This microphone seat option is not currently available.');
    }
    if (!{'Boss Room', 'Chippi Room', 'Birthday Room'}.contains(category) ||
        !configuredCategories.contains(category)) {
      throw ArgumentError('This room category is not currently available.');
    }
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
        'title': cleanTitle, 'category': category, 'publicRoomId': candidates[selected],
        'channelName': channel, 'hostUid': user.uid,
        'hostName': user.displayName?.trim().isNotEmpty == true ? user.displayName!.trim() : 'Chippi User',
        'seatCount': seatCount, 'isActive': true, 'createdAt': FieldValue.serverTimestamp(),
      });
      return candidates[selected];
    });
    return AudioRoomInfo(id: roomRef.id, publicRoomId: publicRoomId, title: cleanTitle, category: category, channelName: channel, hostUid: user.uid,
      hostName: user.displayName?.trim().isNotEmpty == true ? user.displayName!.trim() : 'Chippi User', seatCount: seatCount);
  }

  /// Registers the signed-in user as an active room entrant. Firestore rules
  /// use this presence record to authorize seat and room-message access.
  Future<void> enterRoom(String roomId) async {
    await members(roomId).doc(_uid).set({
      'uid': _uid,
      'name': _name,
      'joinedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> leaveRoom(String roomId) async {
    await members(roomId).doc(_uid).delete();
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

  Future<void> ensureCanEnterRoom(String roomId) async {
    final roomSnap = await room(roomId).get();
    if (!roomSnap.exists || roomSnap.data()?['isActive'] != true) {
      throw StateError('This room is no longer available.');
    }
    final kickSnap = await kicks(roomId).doc(_uid).get();
    if (kickSnap.exists) {
      final data = kickSnap.data()!;
      final permanent = data['permanent'] == true;
      final expiry = data['expiresAt'];
      final active = permanent ||
          (expiry is Timestamp && expiry.toDate().isAfter(DateTime.now()));
      if (active) throw StateError('You are kicked from this room.');
    }
    // Keep a room-presence record so listeners (not only microphone-seat users)
    // can be selected for @mentions. This must happen even when no kick record exists.
    await members(roomId).doc(_uid).set({
      'uid': _uid,
      'name': _name,
      'joinedAt': FieldValue.serverTimestamp(),
    });
    // Expired kick records are left intact for the Room Owner's audit history.
  }

  Future<void> ensureNotKicked(String roomId) => ensureCanEnterRoom(roomId);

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
    await ensureCanEnterRoom(roomId);
    if (seatNumber < 1 || seatNumber > 30) {
      throw ArgumentError('Invalid microphone seat.');
    }
    final ref = seats(roomId).doc('$seatNumber');
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (data?['locked'] == true) throw StateError('This seat is locked.');
      if (data?['uid'] != null && data?['uid'] != _uid) throw StateError('This seat is occupied.');
      tx.set(ref, {'seatNumber': seatNumber, 'uid': _uid, 'name': _name, 'muted': true, 'locked': false, 'joinedAt': FieldValue.serverTimestamp()});
    });
  }

  Future<void> setMySeatMuted(String roomId, int seatNumber, bool muted) async {
    final ref = seats(roomId).doc('$seatNumber');
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (snap.data()?['uid'] != _uid) {
        throw StateError('You must occupy this seat to change your microphone.');
      }
      tx.update(ref, {'muted': muted});
    });
  }

  Future<void> leaveSeat(String roomId, int seatNumber) async {
    final ref = seats(roomId).doc('$seatNumber');
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (snap.data()?['uid'] == _uid) tx.delete(ref);
    });
  }

  /// Clears every seat held by this account when it exits a room.
  /// The room itself remains active so the Room Owner can rejoin it later.
  Future<void> leaveAllMySeats(String roomId) async {
    try {
      final occupied = await seats(roomId).where('uid', isEqualTo: _uid).get();
      final batch = _firestore.batch();
      for (final doc in occupied.docs) {
        batch.delete(doc.reference);
      }
      batch.delete(members(roomId).doc(_uid));
      await batch.commit();
    } catch (_) {
      // Best-effort cleanup; Firestore rules still prevent deleting others' seats.
    }
  }

  Future<void> kickUser(String roomId, {required String targetUid, required String targetName, required String duration}) async {
    final owner = await isRoomOwner(roomId);
    final admin = await isRoomAdmin(roomId);
    if (!owner && !admin) throw StateError('Only appointed Room Admins can kick members.');
    if (targetUid == _uid) throw StateError('You cannot kick yourself.');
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
    if (!await isRoomOwner(roomId)) throw StateError('Only the Room Owner can manage seat locks.');
    final ref = seats(roomId).doc('$seatNumber');
    if (locked) {
      await ref.set({'seatNumber': seatNumber, 'uid': null, 'name': '', 'muted': true, 'locked': true});
    } else {
      await ref.delete();
    }
  }

  Future<void> setSeatMuted(String roomId, int seatNumber, bool muted) async {
    if (!await canKick(roomId)) throw StateError('Only the Room Owner or appointed Admins can mute members.');
    await seats(roomId).doc('$seatNumber').update({'muted': muted});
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

  Future<List<Map<String, String>>> mentionTargets(String roomId) async {
    final roomSnapshot = await room(roomId).get();
    final roomData = roomSnapshot.data() ?? <String, dynamic>{};
    final targets = <String, Map<String, String>>{};
    final hostUid = (roomData['hostUid'] ?? '').toString();
    if (hostUid.isNotEmpty) {
      targets[hostUid] = {'uid': hostUid, 'name': (roomData['hostName'] ?? 'Room Owner').toString()};
    }
    final memberSnapshot = await members(roomId).get();
    for (final doc in memberSnapshot.docs) {
      final data = doc.data();
      final uid = (data['uid'] ?? doc.id).toString();
      if (uid.isEmpty) continue;
      targets[uid] = {'uid': uid, 'name': (data['name'] ?? 'Chippi User').toString()};
    }
    return targets.values.toList();
  }

  Future<void> sendMessage(String roomId, String message, {String? imageBase64, List<String> mentions = const []}) async {
    final clean = message.trim();
    final image = imageBase64?.trim();
    if (clean.isEmpty && (image == null || image.isEmpty)) return;
    if (clean.length > 300) throw ArgumentError('Message is too long.');
    if (image != null && image.length > 500000) {
      throw ArgumentError('Image is too large. Choose a smaller photo.');
    }
    final cleanMentions = mentions.where((uid) => uid.isNotEmpty && uid != _uid).toSet().take(10).toList();
    final data = <String, dynamic>{
      'uid': _uid,
      'name': _name,
      'text': clean,
      'mentions': cleanMentions,
      'createdAt': FieldValue.serverTimestamp(),
    };
    if (image != null && image.isNotEmpty) data['imageBase64'] = image;
    await messages(roomId).add(data);
  }

  Future<void> closeRoom(String roomId) async {
    if (roomId.isEmpty) return;
    final doc = room(roomId);
    final snap = await doc.get();
    if (snap.data()?['hostUid'] != _uid) throw StateError('Only the Room Owner can close this room.');
    await doc.update({'isActive': false, 'closedAt': FieldValue.serverTimestamp()});
  }
}
