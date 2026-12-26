import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Allocates public identifiers without changing Firebase Auth UIDs.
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
    if (digits < 3 || digits > 12) {
      throw StateError('The configured User ID length is invalid.');
    }
    final buffer = StringBuffer(_random.nextInt(9) + 1);
    for (var i = 1; i < digits; i++) {
      buffer.write(_random.nextInt(10));
    }
    return buffer.toString();
  }

  /// Creates a profile and reserves its public ID atomically.
  /// Existing Owner-assigned IDs are preserved; new users get seven digits.
  Future<String> ensureUserId() async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please sign in first.');

    final profileRef = _db.collection('users').doc(user.uid);
    return _db.runTransaction<String>((transaction) async {
      final profileSnapshot = await transaction.get(profileRef);
      final profile = profileSnapshot.data() ?? <String, dynamic>{};
      final currentId = (profile['userId'] ?? '').toString().trim();

      if (currentId.isNotEmpty) {
        final registryRef = _db.collection('userIds').doc(currentId);
        final registrySnapshot = await transaction.get(registryRef);
        if (registrySnapshot.exists) {
          if (registrySnapshot.data()?['uid'] == user.uid && registrySnapshot.data()?['retired'] != true) return currentId;
          if (registrySnapshot.data()?['retired'] == true) {
            throw StateError('This User ID has been retired and cannot be reused. Please contact support.');
          }
          throw StateError('User ID registry conflict. Please contact support.');
        }
        transaction.set(registryRef, {
          'uid': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return currentId;
      }

      // Read Owner-controlled generation policy inside the same transaction.
      final policyRef = _db.collection('platformConfig').doc('identifierPolicy');
      final policySnapshot = await transaction.get(policyRef);
      final configuredDigits = (policySnapshot.data()?['userIdDigits'] as num?)?.toInt() ?? defaultDigits;
      if (configuredDigits < 3 || configuredDigits > 12) {
        throw StateError('The configured User ID length is invalid.');
      }

      final candidates = <String>[];
      final refs = <DocumentReference<Map<String, dynamic>>>[];
      for (var i = 0; i < 30; i++) {
        final candidate = _newNumericId(configuredDigits);
        if (candidates.contains(candidate)) continue;
        candidates.add(candidate);
        refs.add(_db.collection('userIds').doc(candidate));
      }

      // Complete every transaction read before issuing writes.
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
