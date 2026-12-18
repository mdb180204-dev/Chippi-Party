import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class ProfileService {
  final FirebaseFirestore db = FirebaseFirestore.instance;
  final FirebaseStorage storage = FirebaseStorage.instance;

  DocumentReference<Map<String, dynamic>> ref(String uid) =>
      db.collection('userProfiles').doc(uid);

  Future<bool> isProfileComplete(User user) async {
    final snapshot = await ref(user.uid).get();
    final data = snapshot.data();
    return snapshot.exists &&
        (data?['chippiId'] as String?)?.length == 7 &&
        (data?['name'] as String?)?.trim().isNotEmpty == true &&
        (data?['photoUrl'] as String?)?.isNotEmpty == true &&
        (data?['country'] as String?)?.isNotEmpty == true &&
        data?['dateOfBirth'] is Timestamp &&
        ['Male', 'Female'].contains(data?['gender']) &&
        (data?['description'] as String?)?.trim().isNotEmpty == true;
  }

  Future<String> uploadPhoto(User user, XFile image) async {
    final bytes = await image.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      throw Exception('ছবির সাইজ ৫ MB-এর কম হতে হবে।');
    }
    final task = storage.ref('profile_images/${user.uid}/profile.jpg');
    await task.putData(
      bytes,
      SettableMetadata(contentType: image.mimeType ?? 'image/jpeg'),
    );
    return task.getDownloadURL();
  }

  Future<String> _ensureChippiId(
    Transaction transaction,
    User user,
    DocumentSnapshot<Map<String, dynamic>> profileSnapshot,
  ) async {
    final profileRef = ref(user.uid);
    final oldId = profileSnapshot.data()?['chippiId'] as String?;
    if (oldId != null && RegExp(r'^\\d{7}$').hasMatch(oldId)) {
      final oldMapping = await transaction.get(db.collection('chippiIds').doc(oldId));
      if (oldMapping.data()?['uid'] == user.uid) return oldId;
    }

    final random = Random.secure();
    for (var attempt = 0; attempt < 30; attempt++) {
      final candidate = (1000000 + random.nextInt(9000000)).toString();
      final mappingRef = db.collection('chippiIds').doc(candidate);
      final mapping = await transaction.get(mappingRef);
      if (mapping.exists) continue;
      transaction.set(mappingRef, {
        'uid': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return candidate;
    }
    throw StateError('নতুন Chippi ID তৈরি করা যায়নি। আবার চেষ্টা করুন।');
  }

  Future<String> save({
    required User user,
    required String name,
    required String photoUrl,
    required String country,
    required DateTime dob,
    required String gender,
    required String description,
  }) async {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
      age--;
    }

    final profileRef = ref(user.uid);
    final chippiId = await db.runTransaction<String>((transaction) async {
      final profileSnapshot = await transaction.get(profileRef);
      final assignedId = await _ensureChippiId(transaction, user, profileSnapshot);
      transaction.set(profileRef, {
        'uid': user.uid,
        'chippiId': assignedId,
        'name': name.trim(),
        'photoUrl': photoUrl,
        'country': country,
        'dateOfBirth': Timestamp.fromDate(dob),
        'age': age,
        'gender': gender,
        'description': description.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return assignedId;
    });

    await user.updateDisplayName(name.trim());
    await user.updatePhotoURL(photoUrl);
    return chippiId;
  }
}
