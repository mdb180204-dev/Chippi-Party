import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AudioRoomInfo {
  final String id;
  final String title;
  final String channelName;
  final String hostUid;
  final String hostName;
  final int seatCount;

  const AudioRoomInfo({
    required this.id,
    required this.title,
    required this.channelName,
    required this.hostUid,
    required this.hostName,
    required this.seatCount,
  });

  factory AudioRoomInfo.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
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

class AudioRoomSeat {
  final int seatIndex;
  final String? occupantUid;
  final String? occupantName;
  final bool isMuted;
  final bool isLocked;

  const AudioRoomSeat({
    required this.seatIndex,
    required this.occupantUid,
    required this.occupantName,
    required this.isMuted,
    required this.isLocked,
  });

  factory AudioRoomSeat.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    return AudioRoomSeat(
      seatIndex: (data['seatIndex'] as num?)?.toInt() ?? 0,
      occupantUid: data['occupantUid'] as String?,
      occupantName: data['occupantName'] as String?,
      isMuted: data['isMuted'] as bool? ?? false,
      isLocked: data['isLocked'] as bool? ?? false,
    );
  }
}

class AudioRoomService {
  AudioRoomService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _rooms =>
      _firestore.collection('audioRooms');

  DocumentReference<Map<String, dynamic>> _seatRef(
    String roomId,
    int seatIndex,
  ) =>
      _rooms.doc(roomId).collection('seats').doc(seatIndex.toString());

  Stream<List<AudioRoomInfo>> watchActiveRooms() {
    return _rooms.where('isActive', isEqualTo: true).snapshots().map((snapshot) {
      final rooms = snapshot.docs
          .map(AudioRoomInfo.fromDocument)
          .where((room) => room.channelName.isNotEmpty)
          .toList();
      rooms.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      return rooms;
    });
  }

  Stream<List<AudioRoomSeat>> watchSeats(String roomId) {
    return _rooms
        .doc(roomId)
        .collection('seats')
        .snapshots()
        .map((snapshot) {
      final seats = snapshot.docs.map(AudioRoomSeat.fromDocument).toList();
      seats.sort((a, b) => a.seatIndex.compareTo(b.seatIndex));
      return seats;
    });
  }

  Future<void> claimSeat(String roomId, int seatIndex) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('আগে লগইন করুন।');
    final ref = _seatRef(roomId, seatIndex);
    final profile = await _firestore.collection('userProfiles').doc(user.uid).get();
    final savedName = (profile.data()?['name'] as String?)?.trim();
    await _firestore.runTransaction((transaction) async {
      final roomSnapshot = await transaction.get(_rooms.doc(roomId));
      if (!roomSnapshot.exists || roomSnapshot.data()?['isActive'] != true) {
        throw StateError('এই রুমটি আর চালু নেই।');
      }
      final seatSnapshot = await transaction.get(ref);
      final data = seatSnapshot.data();
      if (data != null && data['isLocked'] == true) {
        throw StateError('এই সিটটি লক করা আছে।');
      }
      final occupantUid = data?['occupantUid'] as String?;
      if (occupantUid != null && occupantUid.isNotEmpty && occupantUid != user.uid) {
        throw StateError('এই সিটে অন্য একজন বসেছেন।');
      }
      transaction.set(ref, {
        'seatIndex': seatIndex,
        'occupantUid': user.uid,
        'occupantName': savedName?.isNotEmpty == true ? savedName : (user.displayName ?? 'Chippi User'),
        'isMuted': false,
        'isLocked': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> leaveSeat(String roomId, int seatIndex) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('আগে লগইন করুন।');
    final ref = _seatRef(roomId, seatIndex);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) return;
      if (snapshot.data()?['occupantUid'] != user.uid) {
        throw StateError('এই সিটটি আপনার নয়।');
      }
      transaction.update(ref, {
        'occupantUid': null,
        'occupantName': null,
        'isMuted': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> setSeatLocked(
    String roomId,
    int seatIndex,
    bool locked,
  ) async {
    _requireHost(roomId);
    final ref = _seatRef(roomId, seatIndex);
    await ref.set({
      'seatIndex': seatIndex,
      'occupantUid': null,
      'occupantName': null,
      'isMuted': false,
      'isLocked': locked,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> setMySeatMuted(String roomId, int seatIndex, bool muted) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('আগে লগইন করুন।');
    await _seatRef(roomId, seatIndex).update({
      'isMuted': muted,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setSeatMuted(
    String roomId,
    int seatIndex,
    bool muted,
  ) async {
    _requireHost(roomId);
    await _seatRef(roomId, seatIndex).update({
      'isMuted': muted,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeSeatOccupant(String roomId, int seatIndex) async {
    _requireHost(roomId);
    await _seatRef(roomId, seatIndex).update({
      'occupantUid': null,
      'occupantName': null,
      'isMuted': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  void _requireHost(String roomId) {
    final user = _auth.currentUser;
    if (user == null) throw StateError('আগে লগইন করুন।');
    // Firestore rules independently enforce host-only seat administration.
  }

  Future<AudioRoomInfo> createRoom({
    required String title,
    required int seatCount,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('রুম তৈরি করতে আগে Google দিয়ে লগইন করুন।');
    }
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty || cleanTitle.length > 40) {
      throw ArgumentError('রুমের নাম ১ থেকে ৪০ অক্ষরের মধ্যে হতে হবে।');
    }
    if (![3, 5, 10, 16, 20, 30].contains(seatCount)) {
      throw ArgumentError('সিটের সংখ্যা সঠিক নয়।');
    }

    final channelName =
        'chippi_${DateTime.now().microsecondsSinceEpoch}_${user.uid.hashCode.abs()}';
    final profile = await _firestore.collection('userProfiles').doc(user.uid).get();
    final savedName = (profile.data()?['name'] as String?)?.trim();
    final String hostName = (savedName != null && savedName.isNotEmpty)
        ? savedName
        : ((user.displayName ?? '').trim().isNotEmpty
            ? user.displayName!.trim()
            : 'Chippi User');

    final document = await _rooms.add({
      'title': cleanTitle,
      'channelName': channelName,
      'hostUid': user.uid,
      'hostName': hostName,
      'seatCount': seatCount,
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return AudioRoomInfo(
      id: document.id,
      title: cleanTitle,
      channelName: channelName,
      hostUid: user.uid,
      hostName: hostName,
      seatCount: seatCount,
    );
  }

  Future<void> closeRoom(String roomId) async {
    if (roomId.isEmpty) return;
    await _rooms.doc(roomId).update({
      'isActive': false,
      'closedAt': FieldValue.serverTimestamp(),
    });
  }
}
