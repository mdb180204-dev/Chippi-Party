import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Allocates public numeric identifiers without changing Firebase Auth UIDs.
class IdentityService {
  IdentityService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final Random _random = Random.secure();

  static const int defaultDigits = 7;

  String _newNumericId(int digits) {
    final min = pow(10, digits - 1).toInt();
    final max = pow(10, digits).toInt();
    return (_random.nextInt(max - min) + min).toString();
  }

  /// Creates a profile and reserves its public 7-digit User ID atomically.
  Future<String> ensureUserId() async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please sign in first.');

    final profileRef = _db.collection('users').doc(user.uid);

    return _db.runTransaction<String>((transaction) async {
      final profileSnapshot = await transaction.get(profileRef);
      final profile = profileSnapshot.data() ?? <String, dynamic>{};
      final currentId = profile['userId'] as String?;

      if (currentId != null && RegExp(r'^\d{7}.hasMatch(currentId)) {
        final registryRef = _db.collection('userIds').doc(currentId);
        final registrySnapshot = await transaction.get(registryRef);
        if (!registrySnapshot.exists) {
          transaction.set(registryRef, {
            'uid': user.uid,
            'createdAt': FieldValue.serverTimestamp(),
          });
          return currentId;
        }
        if (registrySnapshot.data()?['uid'] == user.uid) return currentId;
        throw StateError('User ID registry conflict. Please contact support.');
      }

      final candidates = <String>[];
      final refs = <DocumentReference<Map<String, dynamic>>>[];
      for (var i = 0; i < 30; i++) {
        final candidate = _newNumericId(defaultDigits);
        if (candidates.contains(candidate)) continue;
        candidates.add(candidate);
        refs.add(_db.collection('userIds').doc(candidate));
      }

      final snapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final ref in refs) {
        snapshots.add(await transaction.get(ref));
      }

      var chosenIndex = -1;
      for (var i = 0; i < snapshots.length; i++) {
        if (!snapshots[i].exists) {
          chosenIndex = i;
          break;
        }
      }
      if (chosenIndex < 0) {
        throw StateError('Could not allocate a User ID. Please try again.');
      }

      final userId = candidates[chosenIndex];
      transaction.set(refs[chosenIndex], {
        'uid': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.set(profileRef, {
        'name': (profile['name'] ?? user.displayName ?? 'Chippi Party User').toString(),
        'country': (profile['country'] ?? 'Bangladesh').toString(),
        'gender': (profile['gender'] ?? 'Not selected').toString(),
        'userId': userId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return userId;
    });
  }
}
).hasMatch(currentId)) {
        final registryRef = _db.collection('userIds').doc(currentId);
        final registrySnapshot = await transaction.get(registryRef);
        if (!registrySnapshot.exists) {
          transaction.set(registryRef, {
            'uid': user.uid,
            'createdAt': FieldValue.serverTimestamp(),
          });
          return currentId;
        }
        if (registrySnapshot.data()?['uid'] == user.uid) return currentId;
        throw StateError('User ID registry conflict. Please contact support.');
      }

      final candidates = <String>[];
      final refs = <DocumentReference<Map<String, dynamic>>>[];
      for (var i = 0; i < 30; i++) {
        final candidate = _newNumericId(defaultDigits);
        if (candidates.contains(candidate)) continue;
        candidates.add(candidate);
        refs.add(_db.collection('userIds').doc(candidate));
      }

      final snapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final ref in refs) {
        snapshots.add(await transaction.get(ref));
      }

      var chosenIndex = -1;
      for (var i = 0; i < snapshots.length; i++) {
        if (!snapshots[i].exists) {
          chosenIndex = i;
          break;
        }
      }
      if (chosenIndex < 0) {
        throw StateError('Could not allocate a User ID. Please try again.');
      }

      final userId = candidates[chosenIndex];
      transaction.set(refs[chosenIndex], {
        'uid': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.set(profileRef, {
        'name': (profile['name'] ?? user.displayName ?? 'Chippi Party User').toString(),
        'country': (profile['country'] ?? 'Bangladesh').toString(),
        'gender': (profile['gender'] ?? 'Not selected').toString(),
        'userId': userId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return userId;
    });
  }
}
