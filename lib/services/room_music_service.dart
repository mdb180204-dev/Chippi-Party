import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Firestore-backed playback commands for synchronized room YouTube players.
/// Video bytes/audio are never downloaded or relayed by this service.
class RoomMusicService {
  RoomMusicService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  DocumentReference<Map<String, dynamic>> _playback(String roomId) =>
      _firestore.collection('audioRooms').doc(roomId)
          .collection('music').doc('playback');

  Stream<RoomMusicState?> watchPlayback(String roomId) =>
      _playback(roomId).snapshots().map((snapshot) {
        if (!snapshot.exists) return null;
        return RoomMusicState.fromMap(snapshot.data()!);
      });

  Future<void> setYouTubeVideo(
    String roomId, {
    required String videoId,
    required bool play,
  }) async {
    _validateVideoId(videoId);
    await _write(roomId, {
      'source': 'youtube',
      'videoId': videoId,
      'title': '',
      'publisherUid': _auth.currentUser?.uid ?? '',
      'status': play ? 'playing' : 'paused',
      'positionMs': 0,
      'volume': 100,
    });
  }

  Future<void> setPhoneTrack(
    String roomId, {
    required String title,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty || cleanTitle.length > 100) {
      throw ArgumentError('Audio title must be between 1 and 100 characters.');
    }
    await _write(roomId, {
      'source': 'phone',
      'videoId': '',
      'title': cleanTitle,
      'publisherUid': _auth.currentUser?.uid ?? '',
      'status': 'playing',
      'positionMs': 0,
      'volume': 100,
    });
  }

  Future<void> setPlayback(
    String roomId, {
    required String status,
    required int positionMs,
  }) async {
    if (!{'playing', 'paused', 'stopped'}.contains(status)) {
      throw ArgumentError.value(status, 'status');
    }
    if (positionMs < 0 || positionMs > 86400000) {
      throw ArgumentError.value(positionMs, 'positionMs');
    }
    await _write(roomId, {
      'status': status,
      'positionMs': positionMs,
    });
  }

  Future<void> setVolume(String roomId, int volume) async {
    if (volume < 0 || volume > 100) {
      throw ArgumentError.value(volume, 'volume');
    }
    await _write(roomId, {'volume': volume});
  }

  Future<void> _write(String roomId, Map<String, dynamic> fields) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Please login first.');
    await _playback(roomId).set({
      ...fields,
      'updatedBy': uid,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static String? extractYouTubeVideoId(String input) {
    final value = input.trim();
    if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(value)) return value;
    final uri = Uri.tryParse(value);
    if (uri == null) return null;
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    String? id;
    if (host == 'youtu.be') {
      id = uri.pathSegments.isEmpty ? null : uri.pathSegments.first;
    } else if (host == 'youtube.com' || host == 'm.youtube.com' ||
        host == 'music.youtube.com') {
      if (uri.path == '/watch') {
        id = uri.queryParameters['v'];
      } else if (uri.pathSegments.length >= 2 &&
          (uri.pathSegments.first == 'embed' ||
           uri.pathSegments.first == 'shorts' ||
           uri.pathSegments.first == 'live')) {
        id = uri.pathSegments[1];
      }
    }
    return id != null && RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)
        ? id : null;
  }

  static void _validateVideoId(String videoId) {
    if (!RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId)) {
      throw ArgumentError('Enter a valid YouTube video link or ID.');
    }
  }
}

class RoomMusicState {
  const RoomMusicState({
    required this.source,
    required this.videoId,
    required this.title,
    required this.publisherUid,
    required this.status,
    required this.positionMs,
    required this.volume,
    required this.updatedBy,
    this.updatedAt,
  });

  final String source;
  final String videoId;
  final String title;
  final String publisherUid;
  final String status;
  final int positionMs;
  final int volume;
  final String updatedBy;
  final Timestamp? updatedAt;

  factory RoomMusicState.fromMap(Map<String, dynamic> data) => RoomMusicState(
        source: data['source'] as String? ?? 'youtube',
        videoId: data['videoId'] as String? ?? '',
        title: data['title'] as String? ?? '',
        publisherUid: data['publisherUid'] as String? ?? '',
        status: data['status'] as String? ?? 'stopped',
        positionMs: (data['positionMs'] as num?)?.toInt() ?? 0,
        volume: (data['volume'] as num?)?.toInt() ?? 100,
        updatedBy: data['updatedBy'] as String? ?? '',
        updatedAt: data['updatedAt'] as Timestamp?,
      );
}
