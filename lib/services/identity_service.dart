import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Allocates public IDs through a trusted server callable.
/// Firebase Auth UID remains separate from the public User ID.
class IdentityService {
  IdentityService({
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'asia-south1');

  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;

  /// Keeps an existing public ID, or atomically allocates a new one.
  /// New accounts receive the Owner-configured length (7 digits by default).
  Future<String> ensureUserId() async {
    if (_auth.currentUser == null) {
      throw StateError('Please sign in first.');
    }

    final callable = _functions.httpsCallable('ensureUserId');
    final response = await callable.call<dynamic>({});
    final data = response.data;
    if (data is Map && data['userId'] is String &&
        (data['userId'] as String).isNotEmpty) {
      return data['userId'] as String;
    }
    throw StateError('The server did not return a valid User ID.');
  }
}
