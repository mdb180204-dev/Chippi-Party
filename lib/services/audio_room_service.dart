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

  Future<AudioRoomInfo> createRoom({
    required String title,
    required int seatCount,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('রুম তৈরি করতে আগে Google দিয়ে লগইন করুন।');
    }

    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('রুমের নাম লিখুন।');
    }

    final channelName =
        'chippi_${DateTime.now().microsecondsSinceEpoch}_${user.uid.hashCode.abs()}';

    final document = await _rooms.add({
      'title': cleanTitle,
      'channelName': channelName,
      'hostUid': user.uid,
      'hostName': user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : 'Chippi User',
      'seatCount': seatCount,
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return AudioRoomInfo(
      id: document.id,
      title: cleanTitle,
      channelName: channelName,
      hostUid: user.uid,
      hostName: user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : 'Chippi User',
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
