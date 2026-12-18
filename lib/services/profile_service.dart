import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class ProfileService {
  final FirebaseFirestore db = FirebaseFirestore.instance;
  final FirebaseStorage storage = FirebaseStorage.instance;
  DocumentReference<Map<String,dynamic>> ref(String uid) => db.collection('userProfiles').doc(uid);

  Future<bool> isProfileComplete(User user) async {
    final s = await ref(user.uid).get();
    final d = s.data();
    return s.exists && (d?['name'] as String?)?.trim().isNotEmpty == true &&
      (d?['photoUrl'] as String?)?.isNotEmpty == true &&
      (d?['country'] as String?)?.isNotEmpty == true &&
      d?['dateOfBirth'] is Timestamp &&
      ['Male','Female'].contains(d?['gender']) &&
      (d?['description'] as String?)?.trim().isNotEmpty == true;
  }

  Future<String> uploadPhoto(User user, XFile image) async {
    final bytes = await image.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) throw Exception('ছবির সাইজ ৫ MB-এর কম হতে হবে।');
    final task = storage.ref('profile_images/${user.uid}/profile.jpg');
    await task.putData(bytes, SettableMetadata(contentType: image.mimeType ?? 'image/jpeg'));
    return task.getDownloadURL();
  }

  Future<void> save({required User user, required String name, required String photoUrl,
    required String country, required DateTime dob, required String gender, required String description}) async {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) age--;
    await ref(user.uid).set({
      'uid': user.uid, 'name': name.trim(), 'photoUrl': photoUrl, 'country': country,
      'dateOfBirth': Timestamp.fromDate(dob), 'age': age, 'gender': gender,
      'description': description.trim(), 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await user.updateDisplayName(name.trim());
    await user.updatePhotoURL(photoUrl);
  }
}